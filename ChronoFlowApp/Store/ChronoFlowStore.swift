import SwiftUI
import ChronoFlowDomain

@MainActor
final class ChronoFlowStore: ObservableObject {
    enum AppTab: Hashable {
        case log
        case review
        case reports
        case settings
    }

    enum DraftInputMode {
        case voice
        case manual
    }

    enum CaptureFlow: String, Identifiable {
        case voiceCheckIn
        case manualEntry
        case analysis
        case reward

        var id: String { rawValue }
    }

    @Published var selectedTab: AppTab = .log
    @Published private(set) var settings: ReminderSettings
    @Published private(set) var categories: [ActivityCategory]
    @Published private(set) var events: [FocusEvent]
    @Published var activeDraft: CheckInDraft
    @Published var activeFlow: CaptureFlow?
    @Published var currentAnalysis: AIAnalysis?
    @Published var analysisSegments: [CheckInSegmentAnalysis] = []
    @Published var rewardOptions: [RewardOption] = []
    @Published var dailyReport: GeneratedReport
    @Published var weeklyReport: GeneratedReport
    @Published var monthlyReport: GeneratedReport
    @Published var upcomingCheckIns: [Date]
    @Published private(set) var draftInputMode: DraftInputMode = .voice
    @Published private(set) var aiConfiguration: AIProviderConfiguration
    @Published var gatewayTokenDraft: String
    @Published var geminiAPIKeyDraft: String
    @Published var aiConnectionState: AIConnectionState = .idle
    @Published var aiRuntimeNote: String?
    @Published var analysisErrorMessage: String?
    @Published var isAnalyzingRemote = false
    @Published private(set) var analysisSource: AnalysisSource = .localMock

    private let aiEngine = MockAIEngine()
    private let checkInWindowPlanner = CheckInWindowPlanner()
    private let checkInSegmentIntervalAllocator = CheckInSegmentIntervalAllocator()
    private let reportGenerator = ReportGenerator()
    private let reminderPlanner = ReminderPlanner()
    private let persistence = PersistenceService()
    private let notificationScheduler = NotificationScheduler()
    private let keychain = KeychainSecretStore()
    private let openClawGateway = OpenClawGatewayClient()
    private let geminiClient = GeminiAPIClient()
    private var activeAnalysisRequestID = UUID()
    private var pendingRewardCaptureGroupID: UUID?

    init() {
        let persistence = PersistenceService()
        let keychain = KeychainSecretStore()
        let loadedSnapshot = persistence.load() ?? PersistenceSnapshot.seed(referenceDate: .now)
        let snapshot = Self.bootstrapAIConfigurationIfNeeded(
            loadedSnapshot,
            persistence: persistence,
            keychain: keychain
        )
        let normalizedCategories = Self.normalizedCategories(snapshot.categories)
        let sortedEvents = snapshot.events.sorted { $0.startedAt > $1.startedAt }
        let generator = ReportGenerator()
        let planner = ReminderPlanner()
        let windowPlanner = CheckInWindowPlanner()
        let now = Date()
        let initialDraft = windowPlanner.draft(
            referenceDate: now,
            settings: snapshot.settings,
            events: sortedEvents
        )

        self.settings = snapshot.settings
        self.categories = normalizedCategories
        self.events = sortedEvents
        self.activeDraft = initialDraft
        self.activeFlow = nil
        self.currentAnalysis = nil
        self.rewardOptions = []
        self.dailyReport = generator.generate(period: .daily, referenceDate: now, events: sortedEvents)
        self.weeklyReport = generator.generate(period: .weekly, referenceDate: now, events: sortedEvents)
        self.monthlyReport = generator.generate(period: .monthly, referenceDate: now, events: sortedEvents)
        self.upcomingCheckIns = planner.upcomingCheckIns(from: now, settings: snapshot.settings, count: 8)
        self.aiConfiguration = snapshot.aiConfiguration
        self.gatewayTokenDraft = keychain.load(.openClawGatewayToken)
        self.geminiAPIKeyDraft = keychain.load(.geminiAPIKey)
    }

    func bootstrap() async {
        await notificationScheduler.bootstrap(with: settings)
        refreshReports()
        refreshUpcomingCheckIns()
    }

    private static func normalizedCategories(_ categories: [ActivityCategory]) -> [ActivityCategory] {
        var normalized = categories.map { category in
            var category = category

            switch category.name {
            case "深度工作":
                category.name = "专注学习"
                category.group = .work
                category.symbol = "book.closed.fill"
                category.palette = .primary
                category.keywords = Array(Set(category.keywords + ["学习", "课程", "研究", "study", "learn"])).sorted()
            case "会议协作":
                category.name = "讨论协作"
                category.group = .work
                category.palette = .primary
                category.keywords = Array(Set(category.keywords + ["讨论", "复盘"])).sorted()
            case "阅读学习":
                category.group = .work
                category.palette = .primary
            default:
                break
            }

            return category
        }

        for seed in SeedContent.categories where normalized.contains(where: { $0.name == seed.name }) == false {
            normalized.append(seed)
        }

        return normalized.sorted { lhs, rhs in
            if lhs.group == rhs.group {
                return lhs.name < rhs.name
            }
            return lhs.group.rawValue < rhs.group.rawValue
        }
    }

    func refreshReports(referenceDate: Date = .now) {
        dailyReport = reportGenerator.generate(period: .daily, referenceDate: referenceDate, events: events)
        weeklyReport = reportGenerator.generate(period: .weekly, referenceDate: referenceDate, events: events)
        monthlyReport = reportGenerator.generate(period: .monthly, referenceDate: referenceDate, events: events)
    }

    func report(for period: ReportPeriod) -> GeneratedReport {
        switch period {
        case .daily: dailyReport
        case .weekly: weeklyReport
        case .monthly: monthlyReport
        }
    }

    func settingBinding<Value>(for keyPath: WritableKeyPath<ReminderSettings, Value>) -> Binding<Value> {
        Binding(
            get: { self.settings[keyPath: keyPath] },
            set: { newValue in
                self.settings[keyPath: keyPath] = newValue
                self.persistAndRefresh()
            }
        )
    }

    func draftBinding<Value>(for keyPath: WritableKeyPath<CheckInDraft, Value>) -> Binding<Value> {
        Binding(
            get: { self.activeDraft[keyPath: keyPath] },
            set: { newValue in
                self.activeDraft[keyPath: keyPath] = newValue
            }
        )
    }

    func aiConfigurationBinding<Value>(for keyPath: WritableKeyPath<AIProviderConfiguration, Value>) -> Binding<Value> {
        Binding(
            get: { self.aiConfiguration[keyPath: keyPath] },
            set: { newValue in
                self.aiConfiguration[keyPath: keyPath] = newValue
                self.aiConnectionState = .idle
                self.persistAndRefresh()
            }
        )
    }

    func gatewayTokenBinding() -> Binding<String> {
        Binding(
            get: { self.gatewayTokenDraft },
            set: { newValue in
                self.gatewayTokenDraft = newValue
                self.keychain.save(newValue, for: .openClawGatewayToken)
                self.aiConnectionState = .idle
            }
        )
    }

    func geminiAPIKeyBinding() -> Binding<String> {
        Binding(
            get: { self.geminiAPIKeyDraft },
            set: { newValue in
                self.geminiAPIKeyDraft = newValue
                self.keychain.save(newValue, for: .geminiAPIKey)
                self.aiConnectionState = .idle
            }
        )
    }

    func updateWorkStart(_ date: Date) {
        settings.workStart = TimeOfDay(date: date)
        persistAndRefresh()
    }

    func updateWorkEnd(_ date: Date) {
        settings.workEnd = TimeOfDay(date: date)
        persistAndRefresh()
    }

    func toggleWorkingDay(_ day: WorkingDay) {
        if settings.workingDays.contains(day) {
            settings.workingDays.removeAll { $0 == day }
        } else {
            settings.workingDays.append(day)
            settings.workingDays.sort { $0.rawValue < $1.rawValue }
        }
        persistAndRefresh()
    }

    func isWorkingDayEnabled(_ day: WorkingDay) -> Bool {
        settings.workingDays.contains(day)
    }

    func startVoiceCheckIn(referenceDate: Date = .now) {
        activeDraft = makeDraft(referenceDate: referenceDate)
        currentAnalysis = nil
        analysisSegments = []
        rewardOptions = []
        draftInputMode = .voice
        aiRuntimeNote = nil
        analysisErrorMessage = nil
        isAnalyzingRemote = false
        activeFlow = .voiceCheckIn
    }

    func startManualEntry(referenceDate: Date = .now) {
        activeDraft = makeDraft(referenceDate: referenceDate)
        currentAnalysis = nil
        analysisSegments = []
        rewardOptions = []
        draftInputMode = .manual
        aiRuntimeNote = nil
        analysisErrorMessage = nil
        isAnalyzingRemote = false
        activeFlow = .manualEntry
    }

    func analyzeVoiceCheckIn(transcript: String) {
        activeDraft.transcript = transcript
        if activeDraft.activity.isEmpty {
            activeDraft.activity = transcript
        }
        runAnalysis()
    }

    func analyzeVoiceCheckIn(audioURL: URL) async {
        let audioData: Data
        do {
            audioData = try Data(contentsOf: audioURL)
        } catch {
            currentAnalysis = nil
            analysisSegments = []
            rewardOptions = []
            analysisErrorMessage = "读取录音失败：\(error.localizedDescription)"
            aiRuntimeNote = nil
            isAnalyzingRemote = false
            analysisSource = .gemini
            activeFlow = .analysis
            return
        }

        currentAnalysis = nil
        analysisSegments = []
        rewardOptions = []
        analysisErrorMessage = nil
        aiRuntimeNote = nil
        activeFlow = .analysis

        let requestID = UUID()
        activeAnalysisRequestID = requestID

        let draft = activeDraft
        let currentCategories = categories
        let configuration = aiConfiguration
        let apiKey = geminiAPIKeyDraft
        isAnalyzingRemote = true
        analysisSource = .gemini

        do {
            let remoteResult = try await geminiClient.analyzeAudio(
                audioData: audioData,
                mimeType: "audio/mp4",
                draft: draft,
                categories: currentCategories,
                configuration: configuration,
                apiKey: apiKey
            )

            guard activeAnalysisRequestID == requestID else { return }
            applyRemoteAnalysis(
                remoteResult,
                source: .gemini,
                note: "已由 Gemini 模型 “\(configuration.effectiveGeminiModel)” 直接整理录音，用时 \(formattedDuration(remoteResult.roundTripSeconds))."
            )
        } catch {
            guard activeAnalysisRequestID == requestID else { return }
            isAnalyzingRemote = false
            currentAnalysis = nil
            analysisSegments = []
            analysisErrorMessage = error.localizedDescription
            aiRuntimeNote = "Gemini 音频请求失败。因为这条路径还没有 transcript，无法自动本地回退。"
            analysisSource = .gemini
        }
    }

    func analyzeManualEntry() {
        runAnalysis()
    }

    func forceLocalAnalysis() {
        activeAnalysisRequestID = UUID()
        isAnalyzingRemote = false
        analysisErrorMessage = nil
        applyLocalAnalysis(note: "已手动切回本地整理。", source: .localFallback)
    }

    func updateSuggestedCategory(_ category: ActivityCategory) {
        guard var analysis = currentAnalysis else { return }
        analysis.category = category
        currentAnalysis = analysis
        if analysisSegments.count == 1 {
            analysisSegments[0].category = category
        }
    }

    func confirmAnalysis() {
        guard let analysis = currentAnalysis else { return }
        let segments = segmentsForConfirmation(fallback: analysis)
        let captureGroupID = UUID()
        let capturedAt = Date()
        let newEvents = buildEvents(
            from: segments,
            draft: activeDraft,
            captureGroupID: captureGroupID,
            capturedAt: capturedAt
        )

        events.insert(contentsOf: newEvents.sorted { $0.startedAt > $1.startedAt }, at: 0)
        pendingRewardCaptureGroupID = captureGroupID
        rewardOptions = aiEngine.rewardOptions(for: analysis)
        persistAndRefresh()
        activeFlow = .reward
    }

    func claimReward(_ reward: RewardOption?) {
        if let reward {
            let grantedAt = Date()
            if let captureGroupID = pendingRewardCaptureGroupID {
                for index in events.indices where events[index].captureGroupID == captureGroupID {
                    events[index].rewardClaim = RewardClaim(option: reward, grantedAt: grantedAt)
                }
            } else if events.indices.contains(0) {
                events[0].rewardClaim = RewardClaim(option: reward, grantedAt: grantedAt)
            }
        }
        persistAndRefresh()
        cancelCaptureFlow()
        selectedTab = .review
    }

    func cancelCaptureFlow() {
        activeAnalysisRequestID = UUID()
        activeFlow = nil
        currentAnalysis = nil
        analysisSegments = []
        rewardOptions = []
        aiRuntimeNote = nil
        analysisErrorMessage = nil
        isAnalyzingRemote = false
        pendingRewardCaptureGroupID = nil
        activeDraft = makeDraft(referenceDate: .now)
    }

    func reopenDraftInput() {
        activeFlow = draftInputMode == .voice ? .voiceCheckIn : .manualEntry
    }

    func addCustomCategory(name: String, group: ActivityGroup, palette: ActivityPalette) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return }
        _ = upsertCategory(
            name: trimmed,
            group: group,
            palette: palette,
            keywords: [trimmed.lowercased()]
        )
    }

    @discardableResult
    func addCategoryFromVoiceTranscript(_ transcript: String) -> ActivityCategory? {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        let group = inferredGroup(from: trimmed)
        let name = inferredCategoryName(from: trimmed, group: group)
        let palette = defaultPalette(for: group)
        return upsertCategory(
            name: name,
            group: group,
            palette: palette,
            keywords: [name.lowercased(), trimmed.lowercased()]
        )
    }

    @discardableResult
    func addCategoryFromPreferredAI(_ transcript: String) async throws -> ActivityCategory? {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else { return nil }

        if aiConfiguration.usesGemini {
            do {
                let remoteSuggestion = try await geminiClient.suggestCategory(
                    transcript: trimmed,
                    categories: categories,
                    configuration: aiConfiguration,
                    apiKey: geminiAPIKeyDraft
                )

                return upsertCategory(
                    name: remoteSuggestion.name,
                    group: remoteSuggestion.group,
                    palette: defaultPalette(for: remoteSuggestion.group),
                    keywords: remoteSuggestion.keywords
                )
            } catch {
                if aiConfiguration.fallbackToLocalOnFailure {
                    return addCategoryFromVoiceTranscript(trimmed)
                }
                throw error
            }
        }

        if aiConfiguration.usesOpenClaw {
            do {
                let remoteSuggestion = try await openClawGateway.suggestCategory(
                    transcript: trimmed,
                    categories: categories,
                    configuration: aiConfiguration,
                    token: gatewayTokenDraft
                )

                return upsertCategory(
                    name: remoteSuggestion.name,
                    group: remoteSuggestion.group,
                    palette: defaultPalette(for: remoteSuggestion.group),
                    keywords: remoteSuggestion.keywords
                )
            } catch {
                if aiConfiguration.fallbackToLocalOnFailure {
                    return addCategoryFromVoiceTranscript(trimmed)
                }
                throw error
            }
        }

        return addCategoryFromVoiceTranscript(trimmed)
    }

    @discardableResult
    func addCategoryFromPreferredAI(audioURL: URL) async throws -> ActivityCategory? {
        guard aiConfiguration.usesGemini else {
            throw GeminiAPIClient.ClientError.invalidEndpoint
        }

        let audioData = try Data(contentsOf: audioURL)
        let remoteSuggestion = try await geminiClient.suggestCategoryFromAudio(
            audioData: audioData,
            mimeType: "audio/mp4",
            categories: categories,
            configuration: aiConfiguration,
            apiKey: geminiAPIKeyDraft
        )

        return upsertCategory(
            name: remoteSuggestion.name,
            group: remoteSuggestion.group,
            palette: defaultPalette(for: remoteSuggestion.group),
            keywords: remoteSuggestion.keywords
        )
    }

    func quickCategories(limit: Int = 5) -> [ActivityCategory] {
        Array(categories.prefix(limit))
    }

    func allCategories() -> [ActivityCategory] {
        categories
    }

    func deleteCategory(_ category: ActivityCategory) {
        guard categories.contains(where: { $0.id == category.id }) else { return }
        categories.removeAll { $0.id == category.id }
        persistAndRefresh()
    }

    func currentHourProgress(referenceDate: Date = .now, calendar: Calendar = .current) -> Double {
        let minutes = Double(calendar.component(.minute, from: referenceDate))
        return minutes / 60.0
    }

    func currentHourLabel(referenceDate: Date = .now) -> String {
        referenceDate.formatted(date: .omitted, time: .shortened)
    }

    func workWindowSummary() -> String {
        "\(settings.workStart.formatted) - \(settings.workEnd.formatted)"
    }

    func nextPromptSummary() -> String {
        guard let next = upcomingCheckIns.first else {
            return "当前没有待触发的主动提醒"
        }
        return "下次主动询问：\(next.formatted(date: .omitted, time: .shortened))"
    }

    func testAIConnection() async {
        aiConnectionState = .testing

        do {
            let message: String
            if aiConfiguration.usesGemini {
                message = try await geminiClient.testConnection(
                    configuration: aiConfiguration,
                    apiKey: geminiAPIKeyDraft
                )
            } else if aiConfiguration.usesOpenClaw {
                message = try await openClawGateway.testConnection(
                    configuration: aiConfiguration,
                    token: gatewayTokenDraft
                )
            } else {
                message = "当前使用本地整理，不需要远程连接。"
            }
            aiConnectionState = .success(message)
        } catch {
            aiConnectionState = .failure(error.localizedDescription)
        }
    }

    func testOpenClawConnection() async {
        await testAIConnection()
    }

    private func refreshUpcomingCheckIns() {
        upcomingCheckIns = reminderPlanner.upcomingCheckIns(from: .now, settings: settings, count: 8)
    }

    private static func bootstrapAIConfigurationIfNeeded(
        _ snapshot: PersistenceSnapshot,
        persistence: PersistenceService,
        keychain: KeychainSecretStore
    ) -> PersistenceSnapshot {
        #if DEBUG
        let bootstrapGatewayURL: String
        #if targetEnvironment(simulator)
        bootstrapGatewayURL = LocalDebugOpenClawBootstrap.loopbackGatewayBaseURL
        #else
        bootstrapGatewayURL = LocalDebugOpenClawBootstrap.tailnetGatewayBaseURL
        #endif

        let bootstrap = AIProviderConfiguration(
            provider: .openClawGateway,
            gatewayBaseURL: bootstrapGatewayURL,
            agentID: "chronoflow",
            geminiModel: AIProviderConfiguration.default.recommendedGeminiModel,
            requestTimeoutSeconds: 25,
            fallbackToLocalOnFailure: true
        )

        var updatedSnapshot = snapshot
        let current = snapshot.aiConfiguration
        let currentBaseURL = current.trimmedBaseURL
        let shouldApplyConfiguration =
            current.provider == .localMock
            || current.gatewayReachabilityHint == .loopback
            || LocalDebugOpenClawBootstrap.shouldReplaceStoredGatewayURL(currentBaseURL)

        if shouldApplyConfiguration {
            updatedSnapshot.aiConfiguration = bootstrap
        }

        let storedToken = keychain.load(.openClawGatewayToken).trimmingCharacters(in: .whitespacesAndNewlines)
        if storedToken.isEmpty, let token = LocalDebugOpenClawBootstrap.token {
            keychain.save(token, for: .openClawGatewayToken)
        }

        if updatedSnapshot.aiConfiguration != snapshot.aiConfiguration {
            persistence.save(updatedSnapshot)
        }

        return updatedSnapshot
        #else
        return snapshot
        #endif
    }

    private func runAnalysis() {
        currentAnalysis = nil
        analysisSegments = []
        rewardOptions = []
        analysisErrorMessage = nil
        aiRuntimeNote = nil
        activeFlow = .analysis

        let requestID = UUID()
        activeAnalysisRequestID = requestID

        let draft = activeDraft
        let currentCategories = categories
        let configuration = aiConfiguration
        let token = gatewayTokenDraft
        let apiKey = geminiAPIKeyDraft
        let shouldUseRemote = configuration.usesRemoteAI
        isAnalyzingRemote = shouldUseRemote

        Task { [weak self] in
            guard let self else { return }

            if configuration.usesOpenClaw {
                do {
                    let remoteResult = try await self.openClawGateway.analyze(
                        draft: draft,
                        categories: currentCategories,
                        configuration: configuration,
                        token: token
                    )

                    guard self.activeAnalysisRequestID == requestID else { return }
                    self.applyRemoteAnalysis(
                        remoteResult,
                        source: .openClaw,
                        note: "已由 OpenClaw agent “\(configuration.effectiveAgentID)” 整理，用时 \(self.formattedDuration(remoteResult.roundTripSeconds))."
                    )
                    return
                } catch {
                    guard self.activeAnalysisRequestID == requestID else { return }
                    self.isAnalyzingRemote = false

                    if configuration.fallbackToLocalOnFailure {
                        self.applyLocalAnalysis(
                            note: "OpenClaw 暂时不可用，已自动回退到本地整理。\(error.localizedDescription)",
                            source: .localFallback
                        )
                    } else {
                        self.analysisSource = .openClaw
                        self.currentAnalysis = nil
                        self.analysisSegments = []
                        self.analysisErrorMessage = error.localizedDescription
                        self.aiRuntimeNote = "OpenClaw 请求失败。你可以返回重试，或切换到本地整理。"
                    }
                    return
                }
            }

            if configuration.usesGemini {
                do {
                    let remoteResult = try await self.geminiClient.analyze(
                        draft: draft,
                        categories: currentCategories,
                        configuration: configuration,
                        apiKey: apiKey
                    )

                    guard self.activeAnalysisRequestID == requestID else { return }
                    self.applyRemoteAnalysis(
                        remoteResult,
                        source: .gemini,
                        note: "已由 Gemini 模型 “\(configuration.effectiveGeminiModel)” 整理，用时 \(self.formattedDuration(remoteResult.roundTripSeconds))."
                    )
                    return
                } catch {
                    guard self.activeAnalysisRequestID == requestID else { return }
                    self.isAnalyzingRemote = false

                    if configuration.fallbackToLocalOnFailure {
                        self.applyLocalAnalysis(
                            note: "Gemini 暂时不可用，已自动回退到本地整理。\(error.localizedDescription)",
                            source: .localFallback
                        )
                    } else {
                        self.analysisSource = .gemini
                        self.currentAnalysis = nil
                        self.analysisSegments = []
                        self.analysisErrorMessage = error.localizedDescription
                        self.aiRuntimeNote = "Gemini 请求失败。你可以返回重试，或切换到本地整理。"
                    }
                    return
                }
            }

            guard self.activeAnalysisRequestID == requestID else { return }
            self.isAnalyzingRemote = false
            self.applyLocalAnalysis(note: "当前使用本地整理。", source: .localMock)
        }
    }

    private func persistAndRefresh() {
        persistence.save(
            PersistenceSnapshot(
                settings: settings,
                categories: categories,
                events: events,
                aiConfiguration: aiConfiguration
            )
        )
        refreshReports()
        refreshUpcomingCheckIns()
        Task {
            await notificationScheduler.rescheduleNotifications(settings: settings)
        }
    }

    private func inferredGroup(from transcript: String) -> ActivityGroup {
        let lowercased = transcript.lowercased()

        if ["健身", "运动", "散步", "冥想", "跑步", "sleep", "walk", "workout"].contains(where: lowercased.contains) {
            return .health
        }

        if ["阅读", "学习", "课程", "读书", "研究", "study", "learn", "read"].contains(where: lowercased.contains) {
            return .work
        }

        if ["娱乐", "游戏", "视频", "电影", "追剧", "音乐", "放松", "game", "movie", "music", "youtube"].contains(where: lowercased.contains) {
            return .entertainment
        }

        if ["报销", "行政", "邮件", "杂务", "家务", "付款", "安排", "admin", "email"].contains(where: lowercased.contains) {
            return .admin
        }

        return .work
    }

    private func inferredCategoryName(from transcript: String, group: ActivityGroup) -> String {
        let punctuation = CharacterSet(charactersIn: "，,。.!！？")
        let firstClause = transcript.components(separatedBy: punctuation).first ?? transcript

        let prefixes = [
            "帮我添加一个新的", "帮我新增一个新的", "帮我新建一个新的", "帮我创建一个新的",
            "添加一个新的", "新增一个新的", "新建一个新的", "创建一个新的",
            "帮我添加一个", "帮我新增一个", "帮我新建一个", "帮我创建一个",
            "添加一个", "新增一个", "新建一个", "创建一个",
            "帮我添加", "帮我新增", "帮我新建", "帮我创建",
            "添加", "新增", "新建", "创建", "帮我", "请"
        ]

        let suffixes = [
            "任务", "分类", "项目",
            "归到学习", "归到工作", "归到健康", "归到个人", "归到娱乐", "归到杂务",
            "放到学习", "放到工作", "放到健康", "放到个人", "放到娱乐", "放到杂务",
            "放在学习里", "放在工作里", "放在健康里", "放在个人里", "放在娱乐里", "放在杂务里",
            "算作学习", "算作工作", "算作健康", "算作个人", "算作娱乐", "算作杂务"
        ]

        var candidate = firstClause.trimmingCharacters(in: .whitespacesAndNewlines)

        for prefix in prefixes where candidate.hasPrefix(prefix) {
            candidate.removeFirst(prefix.count)
            break
        }

        for suffix in suffixes where candidate.hasSuffix(suffix) {
            candidate.removeLast(suffix.count)
            break
        }

        candidate = candidate
            .replacingOccurrences(of: "一个新的", with: "")
            .replacingOccurrences(of: "一个", with: "")
            .replacingOccurrences(of: "新的", with: "")
            .replacingOccurrences(of: "叫做", with: "")
            .replacingOccurrences(of: "名为", with: "")
            .replacingOccurrences(of: "任务", with: "")
            .replacingOccurrences(of: "分类", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if candidate.isEmpty {
            return "\(group.rawValue)事项"
        }

        return candidate
    }

    private func defaultPalette(for group: ActivityGroup) -> ActivityPalette {
        switch group {
        case .work: .primary
        case .health: .secondary
        case .personal: .tertiary
        case .entertainment: .tertiary
        case .admin: .neutral
        }
    }

    private func upsertCategory(
        name: String,
        group: ActivityGroup,
        palette: ActivityPalette,
        keywords: [String]
    ) -> ActivityCategory {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let safeName = trimmedName.isEmpty ? "\(group.rawValue)事项" : trimmedName
        let normalizedKeywords = Array(
            Set(
                keywords
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { $0.isEmpty == false }
                    + [safeName.lowercased()]
            )
        )
        .sorted()

        if let index = categories.firstIndex(where: { $0.name.caseInsensitiveCompare(safeName) == .orderedSame }) {
            categories[index].keywords = Array(Set(categories[index].keywords + normalizedKeywords)).sorted()
            persistAndRefresh()
            return categories[index]
        }

        let category = ActivityCategory(
            name: safeName,
            group: group,
            symbol: group.symbol,
            palette: palette,
            keywords: normalizedKeywords
        )

        categories.append(category)
        categories.sort { lhs, rhs in
            if lhs.group == rhs.group {
                return lhs.name < rhs.name
            }
            return lhs.group.rawValue < rhs.group.rawValue
        }
        persistAndRefresh()
        return category
    }

    private func applyRemoteAnalysis(
        _ remoteResult: RemoteAnalysisResult,
        source: AnalysisSource,
        note: String
    ) {
        if let transcript = remoteResult.transcript?.trimmingCharacters(in: .whitespacesAndNewlines),
           transcript.isEmpty == false {
            activeDraft.transcript = transcript
        }
        activeDraft.activity = remoteResult.extractedActivity
        activeDraft.progress = remoteResult.extractedProgress
        currentAnalysis = remoteResult.analysis
        analysisSegments = remoteResult.segments
        analysisSource = source
        aiRuntimeNote = note
        analysisErrorMessage = nil
        isAnalyzingRemote = false
    }

    private func applyLocalAnalysis(note: String, source: AnalysisSource) {
        let analysis = aiEngine.analyze(draft: activeDraft, categories: categories)
        currentAnalysis = analysis
        analysisSegments = [makeFallbackSegment(from: analysis, draft: activeDraft)]
        analysisSource = source
        aiRuntimeNote = note
        analysisErrorMessage = nil
    }

    private func makeDraft(referenceDate: Date) -> CheckInDraft {
        checkInWindowPlanner.draft(
            referenceDate: referenceDate,
            settings: settings,
            events: events
        )
    }

    private func segmentsForConfirmation(fallback analysis: AIAnalysis) -> [CheckInSegmentAnalysis] {
        if analysisSegments.isEmpty == false {
            return analysisSegments
        }
        return [makeFallbackSegment(from: analysis, draft: activeDraft)]
    }

    private func makeFallbackSegment(from analysis: AIAnalysis, draft: CheckInDraft) -> CheckInSegmentAnalysis {
        CheckInSegmentAnalysis(
            suggestedTitle: analysis.suggestedTitle,
            summary: analysis.summary,
            category: analysis.category,
            completionScore: analysis.completionScore,
            confidence: analysis.confidence,
            highlights: analysis.highlights,
            activity: draft.activity.isEmpty ? draft.transcript : draft.activity,
            progress: draft.progress,
            weight: 1
        )
    }

    private func buildEvents(
        from segments: [CheckInSegmentAnalysis],
        draft: CheckInDraft,
        captureGroupID: UUID,
        capturedAt: Date
    ) -> [FocusEvent] {
        let effectiveSegments = segments.filter { $0.weight > 0 }
        let intervals = allocatedIntervals(for: effectiveSegments, within: draft)

        return zip(effectiveSegments, intervals)
        .map { segment, interval in
            FocusEvent(
                captureGroupID: captureGroupID,
                startedAt: interval.start,
                endedAt: interval.end,
                capturedAt: capturedAt,
                rawActivity: segment.activity,
                rawProgress: segment.progress,
                transcript: draft.transcript,
                title: segment.suggestedTitle,
                summary: segment.summary,
                category: segment.category,
                completionScore: segment.completionScore,
                highlights: segment.highlights
            )
        }
    }

    private func allocatedIntervals(
        for segments: [CheckInSegmentAnalysis],
        within draft: CheckInDraft
    ) -> [DateInterval] {
        checkInSegmentIntervalAllocator.intervals(for: segments, within: draft)
    }

    private func formattedDuration(_ value: Double) -> String {
        if value < 1 {
            return String(format: "%.0f ms", value * 1000)
        }
        return String(format: "%.1f 秒", value)
    }
}
