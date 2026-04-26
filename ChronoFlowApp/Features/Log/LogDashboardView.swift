import SwiftUI
import ChronoFlowDomain

struct LogDashboardView: View {
    @EnvironmentObject private var store: ChronoFlowStore

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    topBar
                    heroSection
                    captureCard
                    contextSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 120)
            }
            .background(FlowTheme.background.ignoresSafeArea())

            if store.activeFlow == .voiceCheckIn {
                Color.black.opacity(0.18)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())

                VStack {
                    Spacer(minLength: 0)
                    VoiceCheckInSheet()
                        .environmentObject(store)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 14)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .navigationBarHidden(true)
        .animation(.spring(response: 0.34, dampingFraction: 0.88), value: store.activeFlow)
        .sheet(item: nonVoiceFlowBinding) { flow in
            switch flow {
            case .manualEntry:
                ManualEntrySheet()
                    .environmentObject(store)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            case .analysis:
                AnalysisSheet()
                    .environmentObject(store)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            case .reward:
                RewardSheet()
                    .environmentObject(store)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            case .voiceCheckIn:
                EmptyView()
            }
        }
    }

    private var nonVoiceFlowBinding: Binding<ChronoFlowStore.CaptureFlow?> {
        Binding(
            get: {
                guard let flow = store.activeFlow, flow != .voiceCheckIn else {
                    return nil
                }
                return flow
            },
            set: { newValue in
                if newValue == nil, store.activeFlow != .voiceCheckIn {
                    store.activeFlow = nil
                }
            }
        )
    }

    private var topBar: some View {
        HStack {
            HStack(spacing: 10) {
                Image(systemName: "calendar.badge.clock")
                    .foregroundStyle(FlowTheme.primary)
                Text("Chrono Flow")
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundStyle(FlowTheme.primary)
            }

            Spacer()

            Circle()
                .fill(FlowTheme.surfaceHighest)
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: "brain.head.profile")
                        .foregroundStyle(FlowTheme.text)
                )
        }
    }

    private var heroSection: some View {
        VStack(spacing: 14) {
            ProgressRing(
                progress: store.currentHourProgress(),
                label: store.currentHourLabel(),
                title: "当前小时"
            )
            .frame(width: 184, height: 184)
            .frame(maxWidth: .infinity)

            Text("按一下，直接说")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(FlowTheme.text)
                .frame(maxWidth: .infinity)

            Text("默认走语音回报，尽量把启动摩擦降到最低。文字补录只放在加号里。")
                .font(.body)
                .foregroundStyle(FlowTheme.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

            HStack(spacing: 10) {
                TagChip(text: store.workWindowSummary())
                TagChip(text: store.nextPromptSummary(), foreground: FlowTheme.secondary, background: FlowTheme.surfaceLow)
            }
            .font(.caption)
            .frame(maxWidth: .infinity)
        }
    }

    private var captureCard: some View {
        FlowCard {
            VStack(spacing: 22) {
                Button {
                    store.startVoiceCheckIn()
                } label: {
                    VStack(spacing: 10) {
                        Circle()
                            .fill(FlowTheme.gradient)
                            .frame(width: 104, height: 104)
                            .overlay(
                                Image(systemName: "mic.fill")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundStyle(.white)
                            )

                        Text("立即语音汇报")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(FlowTheme.primary)

                        Text("点按后直接开始录音")
                            .font(.footnote)
                            .foregroundStyle(FlowTheme.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 12) {
                    Text("快捷入口")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(FlowTheme.secondaryText)
                        .tracking(1.1)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 10)], spacing: 10) {
                        ForEach(store.quickCategories()) { category in
                            Button {
                                store.startVoiceCheckIn()
                            } label: {
                                VStack(spacing: 8) {
                                    Image(systemName: category.symbol)
                                        .foregroundStyle(category.palette.color)
                                    Text(category.name)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(category.palette.color)
                                        .multilineTextAlignment(.center)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 14)
                                .frame(maxWidth: .infinity, minHeight: 76)
                                .background(category.palette.background)
                                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            store.startManualEntry()
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: "plus")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(FlowTheme.primary)
                                Text("其他事件")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(FlowTheme.primary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 14)
                            .frame(maxWidth: .infinity, minHeight: 76)
                            .background(FlowTheme.surfaceHigh)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var contextSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionLabel(
                eyebrow: "Previous Context",
                title: "最近记录",
                action: "查看复盘",
                actionHandler: { store.selectedTab = .review }
            )

            ForEach(Array(store.events.prefix(4))) { event in
                FlowCard {
                    HStack(alignment: .top, spacing: 14) {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(event.category.palette.background)
                            .frame(width: 52, height: 52)
                            .overlay(
                                Image(systemName: event.category.symbol)
                                    .foregroundStyle(event.category.palette.color)
                            )

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("\(event.startedAt.flowTimeString()) - \(event.endedAt.flowTimeString())")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(FlowTheme.secondaryText)
                                Spacer()
                                TagChip(
                                    text: event.category.group.rawValue,
                                    foreground: event.category.group.tintColor,
                                    background: event.category.group.tintColor.opacity(0.12)
                                )
                            }

                            Text(event.title)
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)

                            Text(event.summary)
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)

                            if let reward = event.rewardClaim?.option {
                                Text("已领取奖励：\(reward.title)")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(reward.tier.accentColor)
                            }

                        }
                    }
                }
            }
        }
    }
}

private struct VoiceCheckInSheet: View {
    @EnvironmentObject private var store: ChronoFlowStore
    @StateObject private var speech = VoiceCaptureService()
    @State private var isSubmitting = false
    @State private var submitError: String?
    private let transcription = AITranscriptionClient()

    var body: some View {
        FloatingCapturePanel {
            Button {
                Task {
                    guard isSubmitting == false else { return }
                    submitError = nil
                    await speech.toggleRecording()
                }
            } label: {
                Circle()
                    .fill(
                        speech.isRecording
                        ? LinearGradient(colors: [FlowTheme.secondary, FlowTheme.secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
                        : FlowTheme.gradient
                    )
                    .frame(width: 116, height: 116)
                    .overlay(
                        Image(systemName: microphoneSymbol)
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                    )
                    .shadow(color: FlowTheme.primary.opacity(0.18), radius: 20, y: 12)
            }
            .buttonStyle(.plain)
            .disabled(isSubmitting)
        } content: {
            VStack(spacing: 14) {
                Text("\(store.activeDraft.startedAt.flowTimeString()) - \(store.activeDraft.endedAt.flowTimeString())")
                    .font(.caption.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(FlowTheme.secondaryText)
                    .frame(maxWidth: .infinity)

                Text(recordingStatusLine)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(FlowTheme.text)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                Text(durationLine)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(FlowTheme.secondaryText)

                if isSubmitting {
                    HStack(spacing: 10) {
                        ProgressView()
                            .tint(FlowTheme.primary)
                        Text("AI 正在转写并整理这段录音...")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(FlowTheme.secondaryText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let error = speech.errorMessage ?? submitError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red.opacity(0.8))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Spacer(minLength: 0)

                HStack(spacing: 12) {
                    Button {
                        speech.discardCapture()
                        store.cancelCaptureFlow()
                    } label: {
                        Label("取消", systemImage: "xmark")
                    }
                    .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.secondaryText))
                    .disabled(isSubmitting)

                    Button {
                        Task {
                            submitError = nil
                            await speech.restartRecording()
                        }
                    } label: {
                        Label("重录", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.primary))
                    .disabled(isSubmitting)

                    Button {
                        submitError = nil
                        isSubmitting = true

                        Task {
                            do {
                                let audioURL = try speech.finalizeCapture()
                                if store.aiConfiguration.usesGemini {
                                    await store.analyzeVoiceCheckIn(audioURL: audioURL)
                                } else {
                                    let transcriptionResult = try await transcription.transcribeAudio(
                                        fileURL: audioURL,
                                        configuration: store.aiConfiguration,
                                        token: store.gatewayTokenDraft
                                    )
                                    store.analyzeVoiceCheckIn(transcript: transcriptionResult.text)
                                }
                                speech.releaseTemporaryFile()
                            } catch {
                                submitError = error.localizedDescription
                            }
                            isSubmitting = false
                        }
                    } label: {
                        Label("确认", systemImage: "checkmark")
                    }
                    .buttonStyle(PrimaryCapsuleButtonStyle())
                    .disabled(speech.hasRecording == false || isSubmitting)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .onDisappear {
            speech.discardCapture()
        }
    }

    private var microphoneSymbol: String {
        if speech.isRecording {
            return "pause.fill"
        }
        return speech.hasRecording ? "mic.badge.plus" : "mic.fill"
    }

    private var recordingStatusLine: String {
        if speech.isRecording {
            return "正在录音，再按一下暂停"
        }
        if speech.hasRecording {
            return "已暂停，再按一下继续，或直接点确认"
        }
        return "点一下开始录音"
    }

    private var durationLine: String {
        let totalSeconds = Int(speech.durationSeconds.rounded())
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

private struct ManualEntrySheet: View {
    @EnvironmentObject private var store: ChronoFlowStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("其他事件 / 手动补录")
                    .font(.caption.weight(.bold))
                    .tracking(1.1)
                    .foregroundStyle(FlowTheme.secondaryText)

                Text("只在你不想说话时使用")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(FlowTheme.text)

                PromptEditorCard(
                    title: "你现在在做什么？",
                    text: store.draftBinding(for: \.activity),
                    placeholder: "例如：在写 iOS 记录页、整理任务、和同事同步..."
                )

                PromptEditorCard(
                    title: "刚才这一小时完成了多少？",
                    text: store.draftBinding(for: \.progress),
                    placeholder: "例如：完成主流程 70%，还差奖励逻辑和边界状态..."
                )

                VStack(alignment: .leading, spacing: 10) {
                    Text("常用分类")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(FlowTheme.secondaryText)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 10) {
                        ForEach(store.allCategories()) { category in
                            Button(category.name) {
                                store.activeDraft.activity = category.name
                            }
                            .buttonStyle(.borderless)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(category.palette.color)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background(category.palette.background)
                            .clipShape(Capsule())
                        }
                    }
                }

                HStack(spacing: 12) {
                    Button("取消") {
                        store.cancelCaptureFlow()
                    }
                    .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.secondaryText))

                    Button("让 AI 整理本小时") {
                        store.analyzeManualEntry()
                    }
                    .buttonStyle(PrimaryCapsuleButtonStyle())
                    .disabled(
                        store.activeDraft.activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                        store.activeDraft.progress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }
            }
            .padding(20)
        }
        .background(FlowTheme.background.ignoresSafeArea())
    }
}

private struct PromptEditorCard: View {
    let title: String
    @Binding var text: String
    let placeholder: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(FlowTheme.text)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(FlowTheme.surface)
                    .frame(minHeight: 142)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(FlowTheme.outline, lineWidth: 1)
                    )

                if text.isEmpty {
                    Text(placeholder)
                        .font(.body)
                        .foregroundStyle(FlowTheme.secondaryText.opacity(0.65))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 18)
                }

                TextEditor(text: $text)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(minHeight: 142)
                    .foregroundStyle(FlowTheme.text)
                    .background(Color.clear)
            }
        }
    }
}

private struct AnalysisSheet: View {
    @EnvironmentObject private var store: ChronoFlowStore

    var body: some View {
        let analysis = store.currentAnalysis

        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("AI 分类完成")
                    .font(.caption.weight(.bold))
                    .tracking(1.1)
                    .foregroundStyle(FlowTheme.secondaryText)

                if let analysis {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(analysis.suggestedTitle)
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .foregroundStyle(FlowTheme.text)

                        HStack {
                            TagChip(
                                text: store.analysisSource.chipTitle,
                                foreground: sourceForeground,
                                background: sourceForeground.opacity(0.12)
                            )
                            TagChip(
                                text: analysis.category.group.rawValue,
                                foreground: analysis.category.group.tintColor,
                                background: analysis.category.group.tintColor.opacity(0.12)
                            )
                            TagChip(
                                text: "完成度 \(Int(analysis.completionScore * 100))%",
                                foreground: FlowTheme.primary,
                                background: FlowTheme.surfaceHigh
                            )
                            TagChip(
                                text: analysis.rewardTier.displayName,
                                foreground: analysis.rewardTier.accentColor,
                                background: analysis.rewardTier.accentColor.opacity(0.12)
                            )
                        }
                    }

                    if let note = store.aiRuntimeNote {
                        FlowCard(background: sourceForeground.opacity(0.08)) {
                            Text(note)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(sourceForeground)
                        }
                        .shadow(color: .clear, radius: 0)
                    }

                    FlowCard(background: FlowTheme.surfaceLow) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("AI 摘要")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)
                            Text(analysis.summary)
                                .font(.body)
                                .foregroundStyle(FlowTheme.secondaryText)
                            Text(analysis.coachNote)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(FlowTheme.primary)
                        }
                    }

                    if store.analysisSegments.isEmpty == false {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(store.analysisSegments.count > 1 ? "识别到 \(store.analysisSegments.count) 件事" : "识别结果")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)

                            ForEach(store.analysisSegments) { segment in
                                FlowCard(background: FlowTheme.surfaceLow) {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            Text(segment.suggestedTitle)
                                                .font(.headline.weight(.bold))
                                                .foregroundStyle(FlowTheme.text)
                                            Spacer()
                                            TagChip(
                                                text: segment.category.name,
                                                foreground: segment.category.palette.color,
                                                background: segment.category.palette.background
                                            )
                                        }

                                        Text(segment.summary)
                                            .font(.subheadline)
                                            .foregroundStyle(FlowTheme.secondaryText)

                                        HStack(spacing: 8) {
                                            TagChip(
                                                text: "完成度 \(Int(segment.completionScore * 100))%",
                                                foreground: FlowTheme.primary,
                                                background: FlowTheme.primary.opacity(0.12)
                                            )
                                            if segment.progress.isEmpty == false {
                                                TagChip(
                                                    text: segment.progress,
                                                    foreground: FlowTheme.secondaryText,
                                                    background: FlowTheme.surfaceHigh
                                                )
                                            }
                                        }
                                    }
                                }
                                .shadow(color: .clear, radius: 0)
                            }
                        }
                    }

                    if store.analysisSegments.count <= 1 {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("调整分类")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 10) {
                                ForEach(store.allCategories()) { category in
                                    Button {
                                        store.updateSuggestedCategory(category)
                                    } label: {
                                        Text(category.name)
                                            .font(.footnote.weight(.semibold))
                                            .foregroundStyle(analysis.category.id == category.id ? .white : category.palette.color)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 10)
                                            .frame(maxWidth: .infinity)
                                            .background(
                                                analysis.category.id == category.id ? category.palette.color : category.palette.background
                                            )
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("提炼出的标签")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(FlowTheme.secondaryText)
                        FlexibleChipLayout(items: analysis.highlights) { highlight in
                            TagChip(text: highlight, foreground: FlowTheme.text, background: FlowTheme.surfaceHigh)
                        }
                    }

                    HStack(spacing: 12) {
                        Button("返回修改") {
                            store.reopenDraftInput()
                        }
                        .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.secondaryText))

                        Button {
                            store.confirmAnalysis()
                        } label: {
                            Label("确认", systemImage: "checkmark")
                        }
                        .buttonStyle(PrimaryCapsuleButtonStyle())
                    }
                } else if store.isAnalyzingRemote {
                    FlowCard(background: FlowTheme.surfaceLow) {
                        VStack(spacing: 16) {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(FlowTheme.primary)

                            Text("正在让 AI 整理这段语音...")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(FlowTheme.text)
                                .multilineTextAlignment(.center)

                            Text("AI 转写完成后，会继续生成分析卡片和奖励档位。")
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else if let error = store.analysisErrorMessage {
                    FlowCard(background: Color.red.opacity(0.08)) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("远程 AI 暂时没连上")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.red.opacity(0.9))

                            Text(error)
                                .font(.subheadline)
                                .foregroundStyle(FlowTheme.secondaryText)

                            if let note = store.aiRuntimeNote {
                                Text(note)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(FlowTheme.secondary)
                            }
                        }
                    }
                    .shadow(color: .clear, radius: 0)

                    HStack(spacing: 12) {
                        Button("返回修改") {
                            store.reopenDraftInput()
                        }
                        .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.secondaryText))

                        Button("改用本地整理") {
                            store.forceLocalAnalysis()
                        }
                        .buttonStyle(PrimaryCapsuleButtonStyle())
                    }
                }
            }
            .padding(20)
        }
        .background(FlowTheme.background.ignoresSafeArea())
    }

    private var sourceForeground: Color {
        switch store.analysisSource {
        case .openClaw: FlowTheme.primary
        case .gemini: FlowTheme.primary
        case .localMock: FlowTheme.secondary
        case .localFallback: FlowTheme.tertiary
        }
    }
}

private struct RewardSheet: View {
    @EnvironmentObject private var store: ChronoFlowStore

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("Unlocked")
                    .font(.caption.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(FlowTheme.secondaryText)

                Text("即时奖励")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(FlowTheme.text)

                Text("AI 已根据这小时的完成质量，为你生成一组随机奖励。现在选一个，强化这条主动回报习惯。")
                    .font(.body)
                    .foregroundStyle(FlowTheme.secondaryText)
                    .multilineTextAlignment(.center)

                ForEach(store.rewardOptions) { option in
                    Button {
                        store.claimReward(option)
                    } label: {
                        FlowCard(background: FlowTheme.surfaceLow) {
                            VStack(spacing: 14) {
                                Circle()
                                    .fill(option.tier.accentColor.opacity(0.12))
                                    .frame(width: 62, height: 62)
                                    .overlay(
                                        Image(systemName: option.symbol)
                                            .font(.title2.weight(.bold))
                                            .foregroundStyle(option.tier.accentColor)
                                    )

                                Text(option.title)
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(FlowTheme.text)

                                Text(option.subtitle)
                                    .font(.caption.weight(.bold))
                                    .tracking(1.2)
                                    .foregroundStyle(option.tier.accentColor)

                                Text(option.description)
                                    .font(.footnote)
                                    .foregroundStyle(FlowTheme.secondaryText)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.plain)
                }

                Button("稍后再选") {
                    store.claimReward(nil)
                }
                .buttonStyle(SecondaryCapsuleButtonStyle(tint: FlowTheme.secondaryText))
            }
            .padding(20)
        }
        .background(FlowTheme.background.ignoresSafeArea())
    }
}

struct FlexibleChipLayout<Content: View>: View {
    let items: [String]
    let content: (String) -> Content

    init(items: [String], @ViewBuilder content: @escaping (String) -> Content) {
        self.items = items
        self.content = content
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 10)], alignment: .leading, spacing: 10) {
            ForEach(items, id: \.self) { item in
                content(item)
            }
        }
    }
}
