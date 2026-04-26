import Foundation
import ChronoFlowDomain

struct GeminiAPIClient {
    enum ClientError: LocalizedError {
        case missingAPIKey
        case missingAudio
        case invalidEndpoint
        case invalidResponse
        case emptyOutput
        case httpFailure(Int, String)
        case parsingFailure(String)
        case transportFailure(String)

        var errorDescription: String? {
            switch self {
            case .missingAPIKey:
                return "还没有填写 Gemini API Key。"
            case .missingAudio:
                return "当前没有可发送给 Gemini 的录音。"
            case .invalidEndpoint:
                return "Gemini API endpoint 生成失败，请检查模型名。"
            case .invalidResponse:
                return "Gemini 返回了无法识别的响应。"
            case .emptyOutput:
                return "Gemini 没有返回可解析的文本。"
            case .httpFailure(let code, let message):
                return "Gemini 请求失败（\(code)）：\(message)"
            case .parsingFailure(let message):
                return "Gemini 已返回文本，但没能整理成有效 JSON：\(message)"
            case .transportFailure(let message):
                return message
            }
        }
    }

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    func testConnection(
        configuration: AIProviderConfiguration,
        apiKey: String
    ) async throws -> String {
        let response = try await generateContent(
            parts: [
                .text("返回这个 JSON：{\"ok\":true,\"model\":\"\(configuration.effectiveGeminiModel)\"}")
            ],
            systemInstruction: "你正在响应 Chrono Flow 的 Gemini 连接测试。只返回一个 JSON 对象，不要 markdown，不要解释。",
            schema: pingSchema(),
            maxOutputTokens: 120,
            configuration: configuration,
            apiKey: apiKey
        )

        let ping = try decodeJSONObject(GeminiPing.self, from: response.text)
        guard ping.ok else {
            throw ClientError.parsingFailure(response.text)
        }

        return "连接成功，当前模型: \(ping.model)，往返 \(formattedDuration(response.roundTripSeconds))"
    }

    func analyzeAudio(
        audioData: Data,
        mimeType: String,
        draft: CheckInDraft,
        categories: [ActivityCategory],
        configuration: AIProviderConfiguration,
        apiKey: String
    ) async throws -> RemoteAnalysisResult {
        guard audioData.isEmpty == false else {
            throw ClientError.missingAudio
        }

        let response = try await generateContent(
            parts: [
                .text(analysisInput(draft: draft, categories: categories, audioMode: true)),
                .inlineData(mimeType: mimeType, data: audioData.base64EncodedString())
            ],
            systemInstruction: analysisInstructions(categories: categories, includesAudio: true),
            schema: analysisSchema(),
            maxOutputTokens: 1_400,
            configuration: configuration,
            apiKey: apiKey
        )

        return try resolvedAnalysisResult(
            responseText: response.text,
            roundTripSeconds: response.roundTripSeconds,
            draft: draft,
            categories: categories
        )
    }

    func analyze(
        draft: CheckInDraft,
        categories: [ActivityCategory],
        configuration: AIProviderConfiguration,
        apiKey: String
    ) async throws -> RemoteAnalysisResult {
        let response = try await generateContent(
            parts: [
                .text(analysisInput(draft: draft, categories: categories, audioMode: false))
            ],
            systemInstruction: analysisInstructions(categories: categories, includesAudio: false),
            schema: analysisSchema(),
            maxOutputTokens: 1_200,
            configuration: configuration,
            apiKey: apiKey
        )

        return try resolvedAnalysisResult(
            responseText: response.text,
            roundTripSeconds: response.roundTripSeconds,
            draft: draft,
            categories: categories
        )
    }

    func suggestCategoryFromAudio(
        audioData: Data,
        mimeType: String,
        categories: [ActivityCategory],
        configuration: AIProviderConfiguration,
        apiKey: String
    ) async throws -> RemoteCategorySuggestion {
        guard audioData.isEmpty == false else {
            throw ClientError.missingAudio
        }

        let response = try await generateContent(
            parts: [
                .text(categoryInput(transcript: nil, categories: categories, audioMode: true)),
                .inlineData(mimeType: mimeType, data: audioData.base64EncodedString())
            ],
            systemInstruction: categoryInstructions(categories: categories, includesAudio: true),
            schema: categorySchema(),
            maxOutputTokens: 260,
            configuration: configuration,
            apiKey: apiKey
        )

        return try resolvedCategorySuggestion(
            responseText: response.text,
            roundTripSeconds: response.roundTripSeconds
        )
    }

    func suggestCategory(
        transcript: String,
        categories: [ActivityCategory],
        configuration: AIProviderConfiguration,
        apiKey: String
    ) async throws -> RemoteCategorySuggestion {
        let response = try await generateContent(
            parts: [
                .text(categoryInput(transcript: transcript, categories: categories, audioMode: false))
            ],
            systemInstruction: categoryInstructions(categories: categories, includesAudio: false),
            schema: categorySchema(),
            maxOutputTokens: 260,
            configuration: configuration,
            apiKey: apiKey
        )

        return try resolvedCategorySuggestion(
            responseText: response.text,
            roundTripSeconds: response.roundTripSeconds
        )
    }

    private func generateContent(
        parts: [GeminiPart],
        systemInstruction: String,
        schema: GeminiSchema,
        maxOutputTokens: Int,
        configuration: AIProviderConfiguration,
        apiKey: String
    ) async throws -> GeminiTextResponse {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedKey.isEmpty == false else {
            throw ClientError.missingAPIKey
        }

        guard let url = generateContentURL(model: configuration.effectiveGeminiModel) else {
            throw ClientError.invalidEndpoint
        }

        let payload = GeminiGenerateRequest(
            systemInstruction: GeminiContent(parts: [.text(systemInstruction)]),
            contents: [
                GeminiContent(role: "user", parts: parts)
            ],
            generationConfig: GeminiGenerationConfig(
                temperature: 0.2,
                topP: 0.8,
                maxOutputTokens: maxOutputTokens,
                responseMimeType: "application/json",
                responseJsonSchema: schema
            )
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = max(configuration.requestTimeoutSeconds, 30)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(trimmedKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try encoder.encode(payload)

        let startedAt = Date()
        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw transportError(from: error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClientError.invalidResponse
        }

        if (200..<300).contains(httpResponse.statusCode) == false {
            let body = String(data: data, encoding: .utf8) ?? "unknown error"
            throw ClientError.httpFailure(httpResponse.statusCode, body)
        }

        let envelope = try decoder.decode(GeminiGenerateResponse.self, from: data)
        guard let text = envelope.outputText?.trimmingCharacters(in: .whitespacesAndNewlines),
              text.isEmpty == false
        else {
            throw ClientError.emptyOutput
        }

        return GeminiTextResponse(
            text: text,
            roundTripSeconds: Date().timeIntervalSince(startedAt)
        )
    }

    private func generateContentURL(model: String) -> URL? {
        let normalizedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalizedModel.isEmpty == false else { return nil }
        let allowed = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: ":"))
        guard let encodedModel = normalizedModel.addingPercentEncoding(withAllowedCharacters: allowed) else {
            return nil
        }
        return URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):generateContent")
    }

    private func analysisInstructions(categories: [ActivityCategory], includesAudio: Bool) -> String {
        let categoryGuide = categories
            .map { "\($0.name)（\($0.group.rawValue)）" }
            .joined(separator: "、")

        let inputDescription = includesAudio
            ? "你会接收一段用户刚结束的语音音频，以及当前汇报时间段和已有任务分类列表。先转写音频，再基于转写内容分析。"
            : "你会接收一个用户刚结束的语音 transcript 或手动补录内容，以及已有的任务分类列表。"

        return """
        你是 Chrono Flow 的小时回报整理器。
        \(inputDescription)
        用户可能在音频或文字里同时提到多件事。你要先判断一共包含几件事，再拆成 items 数组。
        你必须只返回一个 JSON 对象，不要 markdown，不要代码块，不要解释，不要额外文本。
        JSON 必须包含这些字段：
        transcript, suggestedTitle, summary, categoryName, categoryGroup, completionScore, rewardTier, confidence, coachNote, highlights, activity, progress, items

        items 里的每一项必须包含这些字段：
        suggestedTitle, summary, categoryName, categoryGroup, completionScore, confidence, highlights, activity, progress, weight, durationMinutes

        约束：
        1. transcript 必须是你听到或接收到的用户原始内容整理稿。若原文已经是文字，就保留文字主体。
        2. categoryName 必须从以下现有分类里选一个最匹配的名字：\(categoryGuide)
        3. categoryGroup 只能是：学习、健康、个人、娱乐、杂务，并且必须与选中的 categoryName 对应。
        4. completionScore 和 items[*].completionScore 都必须是 0.05 到 1.0 之间的小数，不能返回 80 这种百分比整数。
        5. rewardTier 只能是 spark、momentum、rare 三者之一。
        6. confidence 和 items[*].confidence 必须是 0.0 到 1.0 的数字。
        7. highlights 和 items[*].highlights 返回 2 到 5 个简短标签，每个尽量控制在 10 个字以内。
        8. activity 是“用户现在在做什么”的提炼，progress 是“这一段完成了多少”的提炼。
        9. items 至少返回 1 项。若用户明显提到两件或更多事，就必须拆成多项，并保持用户叙述顺序。
        10. 当前汇报时间段只是“从上次记录到现在”的最大参考范围，不代表这段时间一定全部有记录。不要为了填满时间段而虚构活动。
        11. items[*].durationMinutes 是你根据用户内容推断的该事项分钟数；如果用户说“一小时”“半小时”“二十分钟”必须换算成分钟。如果用户说“一会儿”“休息了会儿”这类模糊时长，请结合语境给一个保守估计，通常 10 到 20 分钟。只有完全没有时长线索时才返回 null。
        12. 时间落点要贴近当前汇报结束时间：如果上次汇报到现在 3 小时，但用户只提到约 1.5 小时活动，就只让 items 的 durationMinutes 合计约 1.5 小时，前面的空白不要补。
        13. items[*].weight 是该事项在已汇报活动里的占比权重，返回 0.05 到 1.0 之间的小数即可，不要求总和等于 1。
        14. suggestedTitle / summary / activity / progress 都尽量用简洁中文。
        """
    }

    private func categoryInstructions(categories: [ActivityCategory], includesAudio: Bool) -> String {
        let categoryGuide = categories
            .map { "\($0.name)（\($0.group.rawValue)）" }
            .joined(separator: "、")
        let inputDescription = includesAudio ? "你会接收一段用户语音音频。" : "你会接收一段用户语音 transcript。"

        return """
        你是 Chrono Flow 的任务分类助手。
        \(inputDescription)
        目标是从中提炼出一个任务 / 分类名字，并判断它属于哪个分类组。
        你必须只返回一个 JSON 对象，不要 markdown，不要代码块，不要解释，不要额外文本。
        JSON 必须包含这些字段：
        name, group, keywords

        约束：
        1. group 只能是：学习、健康、个人、娱乐、杂务。
        2. name 要尽量短，通常控制在 2 到 10 个字，保留任务本身，不要带“创建一个”“帮我新增”这种指令词。
        3. keywords 返回 2 到 5 个短词，方便后续匹配。
        4. 如果用户内容明显对应已有分类，请优先返回已有分类名。已有分类：\(categoryGuide)
        5. 输出语言尽量用简洁中文。
        """
    }

    private func analysisInput(draft: CheckInDraft, categories: [ActivityCategory], audioMode: Bool) -> String {
        let categoriesText = categories.map { category in
            [
                "name: \(category.name)",
                "group: \(category.group.rawValue)",
                "keywords: \(category.keywords.joined(separator: ", "))"
            ]
            .joined(separator: " | ")
        }
        .joined(separator: "\n")

        let sourceLine = audioMode
            ? "用户录音音频已附在本请求中。请先转写，再输出最终 JSON。"
            : "请基于下面的 activity / progress / transcript 输出最终 JSON。"

        return """
        \(sourceLine)

        当前汇报时间段：
        - 开始：\(draft.startedAt.formatted(date: .omitted, time: .shortened))
        - 结束：\(draft.endedAt.formatted(date: .omitted, time: .shortened))

        用户已有信息：
        - activity: \(draft.activity.isEmpty ? "(empty)" : draft.activity)
        - progress: \(draft.progress.isEmpty ? "(empty)" : draft.progress)
        - transcript: \(draft.transcript.isEmpty ? "(empty)" : draft.transcript)
        可选分类：
        \(categoriesText)

        现在请输出最终 JSON。
        """
    }

    private func categoryInput(transcript: String?, categories: [ActivityCategory], audioMode: Bool) -> String {
        let categoriesText = categories.map { category in
            [
                "name: \(category.name)",
                "group: \(category.group.rawValue)",
                "keywords: \(category.keywords.joined(separator: ", "))"
            ]
            .joined(separator: " | ")
        }
        .joined(separator: "\n")

        let source = audioMode
            ? "用户语音音频已附在本请求中。"
            : "用户语音 transcript：\n\(transcript ?? "")"

        return """
        \(source)

        当前已有分类：
        \(categoriesText)

        现在请输出最终 JSON。
        """
    }

    private func resolvedAnalysisResult(
        responseText: String,
        roundTripSeconds: Double,
        draft: CheckInDraft,
        categories: [ActivityCategory]
    ) throws -> RemoteAnalysisResult {
        let payload = try decodeJSONObject(GeminiAnalysisPayload.self, from: responseText)
        let segments = resolvedSegments(from: payload, categories: categories, draft: draft)
        let aggregateCategory = resolvedAggregateCategory(from: payload, categories: categories, segments: segments)
        let completionScore = normalizedScore(payload.completionScore)
            ?? averagedCompletion(from: segments)
            ?? 0.5
        let confidence = normalizedConfidence(payload.confidence)
            ?? segments.map(\.confidence).max()
            ?? 0.6
        let rewardTier = RewardTier(rawValue: payload.rewardTier.lowercased()) ?? .momentum
        let aggregateHighlights = Array(
            payload.highlights
                .filter { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }
                .prefix(5)
        )
        let highlights: [String] = aggregateHighlights.isEmpty
            ? Array((NSOrderedSet(array: segments.flatMap(\.highlights)).array as? [String] ?? []).prefix(5))
            : aggregateHighlights
        let suggestedTitle = payload.suggestedTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = payload.summary?.trimmingCharacters(in: .whitespacesAndNewlines)

        let analysis = AIAnalysis(
            suggestedTitle: suggestedTitle?.isEmpty == false ? suggestedTitle! : segments.first?.suggestedTitle ?? "本次汇报",
            summary: summary?.isEmpty == false ? summary! : segments.map(\.summary).joined(separator: " "),
            category: aggregateCategory,
            completionScore: completionScore,
            rewardTier: rewardTier,
            confidence: confidence,
            coachNote: payload.coachNote.trimmingCharacters(in: .whitespacesAndNewlines),
            highlights: highlights.isEmpty ? [aggregateCategory.group.rawValue] : Array(highlights)
        )

        let extractedTranscript = payload.transcript?.trimmingCharacters(in: .whitespacesAndNewlines)
        let extractedActivity = fallbackText(payload.activity, fallback: draft.activity.isEmpty ? extractedTranscript ?? draft.transcript : draft.activity)
        let extractedProgress = fallbackText(payload.progress, fallback: draft.progress)

        return RemoteAnalysisResult(
            analysis: analysis,
            segments: segments.isEmpty ? [fallbackSegment(from: analysis, draft: draft)] : segments,
            extractedActivity: extractedActivity,
            extractedProgress: extractedProgress,
            roundTripSeconds: roundTripSeconds,
            transcript: extractedTranscript?.isEmpty == false ? extractedTranscript : nil
        )
    }

    private func resolvedCategorySuggestion(
        responseText: String,
        roundTripSeconds: Double
    ) throws -> RemoteCategorySuggestion {
        let payload = try decodeJSONObject(GeminiCategoryPayload.self, from: responseText)
        let name = payload.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let group = resolvedGroup(from: payload.group)
        let keywords = Array(
            Set(
                payload.keywords
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { $0.isEmpty == false }
                    + [name.lowercased()]
            )
        )
        .sorted()

        guard name.isEmpty == false else {
            throw ClientError.parsingFailure(responseText)
        }

        return RemoteCategorySuggestion(
            name: name,
            group: group,
            keywords: keywords,
            roundTripSeconds: roundTripSeconds
        )
    }

    private func resolveCategory(
        from payload: GeminiAnalysisPayload,
        categories: [ActivityCategory]
    ) -> ActivityCategory {
        let name = (payload.categoryName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let exact = categories.first(where: { $0.name.lowercased() == name }) {
            return exact
        }

        if let contains = categories.first(where: { name.contains($0.name.lowercased()) || $0.name.lowercased().contains(name) }) {
            return contains
        }

        if let group = ActivityGroup(rawValue: (payload.categoryGroup ?? "").trimmingCharacters(in: .whitespacesAndNewlines)),
           let grouped = categories.first(where: { $0.group == group }) {
            return grouped
        }

        return categories.first ?? SeedContent.categories[0]
    }

    private func resolvedGroup(from rawValue: String) -> ActivityGroup {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if let exact = ActivityGroup(rawValue: trimmed) {
            return exact
        }

        let lowered = trimmed.lowercased()
        if lowered.contains("study") || lowered.contains("learn") || lowered.contains("work") || trimmed.contains("学习") || trimmed.contains("工作") {
            return .work
        }
        if lowered.contains("health") || trimmed.contains("健康") {
            return .health
        }
        if lowered.contains("personal") || trimmed.contains("个人") {
            return .personal
        }
        if lowered.contains("entertainment") || lowered.contains("recreation") || trimmed.contains("娱乐") {
            return .entertainment
        }
        if lowered.contains("admin") || trimmed.contains("杂务") {
            return .admin
        }

        return .work
    }

    private func fallbackText(_ value: String, fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }

    private func resolvedSegments(
        from payload: GeminiAnalysisPayload,
        categories: [ActivityCategory],
        draft: CheckInDraft
    ) -> [CheckInSegmentAnalysis] {
        let sourceItems = (payload.items ?? []).isEmpty
            ? [
                GeminiAnalysisItemPayload(
                    suggestedTitle: payload.suggestedTitle,
                    summary: payload.summary,
                    categoryName: payload.categoryName,
                    categoryGroup: payload.categoryGroup,
                    completionScore: payload.completionScore,
                    confidence: payload.confidence,
                    highlights: payload.highlights,
                    activity: payload.activity,
                    progress: payload.progress,
                    weight: 1,
                    durationMinutes: payload.durationMinutes
                )
            ]
            : (payload.items ?? [])

        let transcript = payload.transcript?.trimmingCharacters(in: .whitespacesAndNewlines)
        return sourceItems.compactMap { item in
            let category = resolveCategory(
                from: GeminiAnalysisPayload(
                    transcript: transcript,
                    suggestedTitle: item.suggestedTitle,
                    summary: item.summary,
                    categoryName: item.categoryName,
                    categoryGroup: item.categoryGroup,
                    completionScore: item.completionScore,
                    rewardTier: payload.rewardTier,
                    confidence: item.confidence,
                    coachNote: payload.coachNote,
                    highlights: item.highlights,
                    activity: item.activity,
                    progress: item.progress,
                    durationMinutes: item.durationMinutes,
                    items: nil
                ),
                categories: categories
            )
            let title = (item.suggestedTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let summary = (item.summary ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let activityFallback = draft.activity.isEmpty ? transcript ?? draft.transcript : draft.activity
            let activity = fallbackText(item.activity, fallback: activityFallback)
            let progress = fallbackText(item.progress, fallback: draft.progress)
            let completion = normalizedScore(item.completionScore) ?? 0.5
            let confidence = normalizedConfidence(item.confidence) ?? 0.6
            let highlights = Array(
                item.highlights
                    .filter { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }
                    .prefix(5)
            )

            return CheckInSegmentAnalysis(
                suggestedTitle: title.isEmpty ? category.name : title,
                summary: summary.isEmpty ? activity : summary,
                category: category,
                completionScore: completion,
                confidence: confidence,
                highlights: highlights.isEmpty ? [category.group.rawValue] : highlights,
                activity: activity,
                progress: progress,
                weight: min(max(item.weight ?? 1, 0.05), 1.0),
                durationMinutes: normalizedDurationMinutes(item.durationMinutes)
            )
        }
    }

    private func resolvedAggregateCategory(
        from payload: GeminiAnalysisPayload,
        categories: [ActivityCategory],
        segments: [CheckInSegmentAnalysis]
    ) -> ActivityCategory {
        if let categoryName = payload.categoryName?.trimmingCharacters(in: .whitespacesAndNewlines),
           categoryName.isEmpty == false {
            return resolveCategory(from: payload, categories: categories)
        }

        if let dominant = segments.max(by: { $0.weight < $1.weight }) {
            return dominant.category
        }

        return categories.first ?? SeedContent.categories[0]
    }

    private func averagedCompletion(from segments: [CheckInSegmentAnalysis]) -> Double? {
        guard segments.isEmpty == false else { return nil }
        let totalWeight = segments.map(\.weight).reduce(0, +)
        guard totalWeight > 0 else { return nil }
        let weightedSum = segments.reduce(0.0) { partial, segment in
            partial + (segment.completionScore * segment.weight)
        }
        return min(max(weightedSum / totalWeight, 0.05), 1.0)
    }

    private func normalizedScore(_ rawValue: Double?) -> Double? {
        guard let rawValue else { return nil }
        let normalized = rawValue > 1 ? rawValue / 100.0 : rawValue
        return min(max(normalized, 0.05), 1.0)
    }

    private func normalizedConfidence(_ rawValue: Double?) -> Double? {
        guard let rawValue else { return nil }
        let normalized = rawValue > 1 ? rawValue / 100.0 : rawValue
        return min(max(normalized, 0.1), 1.0)
    }

    private func normalizedDurationMinutes(_ rawValue: Int?) -> Int? {
        guard let rawValue, rawValue > 0 else { return nil }
        return min(rawValue, 24 * 60)
    }

    private func fallbackSegment(from analysis: AIAnalysis, draft: CheckInDraft) -> CheckInSegmentAnalysis {
        CheckInSegmentAnalysis(
            suggestedTitle: analysis.suggestedTitle,
            summary: analysis.summary,
            category: analysis.category,
            completionScore: analysis.completionScore,
            confidence: analysis.confidence,
            highlights: analysis.highlights,
            activity: draft.activity.isEmpty ? draft.transcript : draft.activity,
            progress: draft.progress,
            weight: 1,
            durationMinutes: nil
        )
    }

    private func pingSchema() -> GeminiSchema {
        .object(
            properties: [
                "ok": .boolean(),
                "model": .string()
            ],
            required: ["ok", "model"]
        )
    }

    private func analysisSchema() -> GeminiSchema {
        let item = GeminiSchema.object(
            properties: [
                "suggestedTitle": .string("简短标题"),
                "summary": .string("这一项活动的一句话总结"),
                "categoryName": .string("必须匹配现有分类名"),
                "categoryGroup": .string(enumValues: ActivityGroup.allCases.map(\.rawValue)),
                "completionScore": .number(minimum: 0.05, maximum: 1.0),
                "confidence": .number(minimum: 0.0, maximum: 1.0),
                "highlights": .array(items: .string(), minItems: 2, maxItems: 5),
                "activity": .string("用户现在在做什么"),
                "progress": .string("这一段完成了多少"),
                "weight": .number(minimum: 0.05, maximum: 1.0),
                "durationMinutes": .integer(minimum: 1, maximum: 1_440, nullable: true)
            ],
            required: [
                "suggestedTitle",
                "summary",
                "categoryName",
                "categoryGroup",
                "completionScore",
                "confidence",
                "highlights",
                "activity",
                "progress",
                "weight",
                "durationMinutes"
            ]
        )

        return .object(
            properties: [
                "transcript": .string("用户原始语音或文字的整理稿"),
                "suggestedTitle": .string("整段汇报的简短标题"),
                "summary": .string("整段汇报的一句话总结"),
                "categoryName": .string("必须匹配现有分类名"),
                "categoryGroup": .string(enumValues: ActivityGroup.allCases.map(\.rawValue)),
                "completionScore": .number(minimum: 0.05, maximum: 1.0),
                "rewardTier": .string(enumValues: RewardTier.allCases.map(\.rawValue)),
                "confidence": .number(minimum: 0.0, maximum: 1.0),
                "coachNote": .string("给用户的简短下一步建议"),
                "highlights": .array(items: .string(), minItems: 2, maxItems: 5),
                "activity": .string("用户现在在做什么"),
                "progress": .string("这一段完成了多少"),
                "durationMinutes": .integer(minimum: 1, maximum: 1_440, nullable: true),
                "items": .array(items: item, minItems: 1, maxItems: 8)
            ],
            required: [
                "transcript",
                "suggestedTitle",
                "summary",
                "categoryName",
                "categoryGroup",
                "completionScore",
                "rewardTier",
                "confidence",
                "coachNote",
                "highlights",
                "activity",
                "progress",
                "items"
            ]
        )
    }

    private func categorySchema() -> GeminiSchema {
        .object(
            properties: [
                "name": .string("任务或分类名字"),
                "group": .string(enumValues: ActivityGroup.allCases.map(\.rawValue)),
                "keywords": .array(items: .string(), minItems: 2, maxItems: 5)
            ],
            required: ["name", "group", "keywords"]
        )
    }

    private func decodeJSONObject<T: Decodable>(_ type: T.Type, from text: String) throws -> T {
        if let directData = text.data(using: .utf8), let value = try? decoder.decode(type, from: directData) {
            return value
        }

        let stripped = text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let strippedData = stripped.data(using: .utf8), let value = try? decoder.decode(type, from: strippedData) {
            return value
        }

        guard
            let start = stripped.firstIndex(of: "{"),
            let end = stripped.lastIndex(of: "}")
        else {
            throw ClientError.parsingFailure(text)
        }

        let json = String(stripped[start...end])
        guard let data = json.data(using: .utf8) else {
            throw ClientError.parsingFailure(text)
        }

        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw ClientError.parsingFailure(json)
        }
    }

    private func transportError(from error: Error) -> ClientError {
        guard let urlError = error as? URLError else {
            return .transportFailure(error.localizedDescription)
        }

        switch urlError.code {
        case .notConnectedToInternet, .networkConnectionLost:
            return .transportFailure("网络连接中断了。请确认当前设备可以访问 Gemini API。")
        case .timedOut:
            return .transportFailure("Gemini 请求超时了。当前音频可能偏长，或网络到 Gemini 的延迟过高。")
        case .cannotFindHost, .dnsLookupFailed:
            return .transportFailure("找不到 Gemini API 主机。请检查网络、DNS 或代理设置。")
        default:
            return .transportFailure(urlError.localizedDescription)
        }
    }

    private func formattedDuration(_ value: Double) -> String {
        if value < 1 {
            return String(format: "%.0f ms", value * 1000)
        }
        return String(format: "%.1f 秒", value)
    }
}

private struct GeminiGenerateRequest: Encodable {
    let systemInstruction: GeminiContent
    let contents: [GeminiContent]
    let generationConfig: GeminiGenerationConfig
}

private struct GeminiContent: Encodable {
    var role: String?
    let parts: [GeminiPart]

    init(role: String? = nil, parts: [GeminiPart]) {
        self.role = role
        self.parts = parts
    }
}

private struct GeminiPart: Encodable {
    let text: String?
    let inlineData: GeminiInlineData?

    static func text(_ value: String) -> GeminiPart {
        GeminiPart(text: value, inlineData: nil)
    }

    static func inlineData(mimeType: String, data: String) -> GeminiPart {
        GeminiPart(text: nil, inlineData: GeminiInlineData(mimeType: mimeType, data: data))
    }
}

private struct GeminiInlineData: Encodable {
    let mimeType: String
    let data: String
}

private struct GeminiGenerationConfig: Encodable {
    let temperature: Double
    let topP: Double
    let maxOutputTokens: Int
    let responseMimeType: String
    let responseJsonSchema: GeminiSchema
}

private final class GeminiSchema: Encodable {
    private let type: [String]
    private let description: String?
    private let properties: [String: GeminiSchema]?
    private let required: [String]?
    private let items: GeminiSchema?
    private let enumValues: [String]?
    private let minimum: Double?
    private let maximum: Double?
    private let minItems: Int?
    private let maxItems: Int?
    private let additionalProperties: Bool?

    private init(
        type: [String],
        description: String? = nil,
        properties: [String: GeminiSchema]? = nil,
        required: [String]? = nil,
        items: GeminiSchema? = nil,
        enumValues: [String]? = nil,
        minimum: Double? = nil,
        maximum: Double? = nil,
        minItems: Int? = nil,
        maxItems: Int? = nil,
        additionalProperties: Bool? = nil
    ) {
        self.type = type
        self.description = description
        self.properties = properties
        self.required = required
        self.items = items
        self.enumValues = enumValues
        self.minimum = minimum
        self.maximum = maximum
        self.minItems = minItems
        self.maxItems = maxItems
        self.additionalProperties = additionalProperties
    }

    static func object(properties: [String: GeminiSchema], required: [String]) -> GeminiSchema {
        GeminiSchema(
            type: ["object"],
            properties: properties,
            required: required,
            additionalProperties: false
        )
    }

    static func string(_ description: String? = nil, enumValues: [String]? = nil) -> GeminiSchema {
        GeminiSchema(type: ["string"], description: description, enumValues: enumValues)
    }

    static func number(minimum: Double? = nil, maximum: Double? = nil) -> GeminiSchema {
        GeminiSchema(type: ["number"], minimum: minimum, maximum: maximum)
    }

    static func integer(minimum: Int? = nil, maximum: Int? = nil, nullable: Bool = false) -> GeminiSchema {
        GeminiSchema(
            type: nullable ? ["integer", "null"] : ["integer"],
            minimum: minimum.map(Double.init),
            maximum: maximum.map(Double.init)
        )
    }

    static func boolean() -> GeminiSchema {
        GeminiSchema(type: ["boolean"])
    }

    static func array(
        items: GeminiSchema,
        minItems: Int? = nil,
        maxItems: Int? = nil
    ) -> GeminiSchema {
        GeminiSchema(
            type: ["array"],
            items: items,
            minItems: minItems,
            maxItems: maxItems
        )
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case description
        case properties
        case required
        case items
        case enumValues = "enum"
        case minimum
        case maximum
        case minItems
        case maxItems
        case additionalProperties
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        if type.count == 1 {
            try container.encode(type[0], forKey: .type)
        } else {
            try container.encode(type, forKey: .type)
        }
        try container.encodeIfPresent(description, forKey: .description)
        try container.encodeIfPresent(properties, forKey: .properties)
        try container.encodeIfPresent(required, forKey: .required)
        try container.encodeIfPresent(items, forKey: .items)
        try container.encodeIfPresent(enumValues, forKey: .enumValues)
        try container.encodeIfPresent(minimum, forKey: .minimum)
        try container.encodeIfPresent(maximum, forKey: .maximum)
        try container.encodeIfPresent(minItems, forKey: .minItems)
        try container.encodeIfPresent(maxItems, forKey: .maxItems)
        try container.encodeIfPresent(additionalProperties, forKey: .additionalProperties)
    }
}

private struct GeminiTextResponse {
    let text: String
    let roundTripSeconds: Double
}

private struct GeminiGenerateResponse: Decodable {
    let candidates: [GeminiCandidate]?

    var outputText: String? {
        candidates?
            .flatMap { $0.content?.parts ?? [] }
            .compactMap(\.text)
            .joined()
    }
}

private struct GeminiCandidate: Decodable {
    let content: GeminiResponseContent?
}

private struct GeminiResponseContent: Decodable {
    let parts: [GeminiResponsePart]
}

private struct GeminiResponsePart: Decodable {
    let text: String?
}

private struct GeminiPing: Codable {
    let ok: Bool
    let model: String
}

private struct GeminiAnalysisPayload: Codable {
    let transcript: String?
    let suggestedTitle: String?
    let summary: String?
    let categoryName: String?
    let categoryGroup: String?
    let completionScore: Double
    let rewardTier: String
    let confidence: Double
    let coachNote: String
    let highlights: [String]
    let activity: String
    let progress: String
    let durationMinutes: Int?
    let items: [GeminiAnalysisItemPayload]?
}

private struct GeminiAnalysisItemPayload: Codable {
    let suggestedTitle: String?
    let summary: String?
    let categoryName: String?
    let categoryGroup: String?
    let completionScore: Double
    let confidence: Double
    let highlights: [String]
    let activity: String
    let progress: String
    let weight: Double?
    let durationMinutes: Int?
}

private struct GeminiCategoryPayload: Codable {
    let name: String
    let group: String
    let keywords: [String]
}
