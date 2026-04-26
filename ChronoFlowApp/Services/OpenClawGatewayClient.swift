import Foundation
import ChronoFlowDomain

struct OpenClawGatewayClient {
    enum ClientError: LocalizedError {
        case missingGatewayURL
        case missingToken
        case invalidGatewayURL
        case invalidResponse
        case emptyOutput
        case httpFailure(Int, String)
        case parsingFailure(String)
        case transportFailure(String)

        var errorDescription: String? {
            switch self {
            case .missingGatewayURL:
                return "还没有填写 OpenClaw Gateway URL。"
            case .missingToken:
                return "还没有填写 Gateway token。"
            case .invalidGatewayURL:
                return "Gateway URL 格式不正确。"
            case .invalidResponse:
                return "OpenClaw 返回了无法识别的响应。"
            case .emptyOutput:
                return "OpenClaw 没有返回可解析的文本。"
            case .httpFailure(let code, let message):
                return "OpenClaw 请求失败（\(code)）：\(message)"
            case .parsingFailure(let message):
                return "OpenClaw 已返回文本，但没能整理成有效 JSON：\(message)"
            case .transportFailure(let message):
                return message
            }
        }
    }

    private let decoder = JSONDecoder()

    func testConnection(
        configuration: AIProviderConfiguration,
        token: String
    ) async throws -> String {
        let response = try await performRequest(
            request: OpenClawRequest(
                model: modelIdentifier(for: configuration),
                instructions: "你正在响应 Chrono Flow 的 OpenClaw 连接测试。只返回一个 JSON 对象，不要 markdown，不要解释。",
                input: "返回这个 JSON：{\"ok\":true,\"agent\":\"\(configuration.effectiveAgentID)\"}",
                maxOutputTokens: 120
            ),
            configuration: configuration,
            token: token
        )

        let ping = try decodeJSONObject(OpenClawPing.self, from: response.text)
        guard ping.ok else {
            throw ClientError.parsingFailure(response.text)
        }

        return "连接成功，当前 agent: \(ping.agent)，往返 \(formattedDuration(response.roundTripSeconds))"
    }

    func analyze(
        draft: CheckInDraft,
        categories: [ActivityCategory],
        configuration: AIProviderConfiguration,
        token: String
    ) async throws -> RemoteAnalysisResult {
        let response = try await performRequest(
            request: OpenClawRequest(
                model: modelIdentifier(for: configuration),
                instructions: analysisInstructions(categories: categories),
                input: analysisInput(draft: draft, categories: categories),
                maxOutputTokens: 900
            ),
            configuration: configuration,
            token: token
        )

        let payload = try decodeJSONObject(OpenClawAnalysisPayload.self, from: response.text)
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

        let extractedActivity = fallbackText(payload.activity, fallback: draft.activity.isEmpty ? draft.transcript : draft.activity)
        let extractedProgress = fallbackText(payload.progress, fallback: draft.progress)

        return RemoteAnalysisResult(
            analysis: analysis,
            segments: segments.isEmpty ? [fallbackSegment(from: analysis, draft: draft)] : segments,
            extractedActivity: extractedActivity,
            extractedProgress: extractedProgress,
            roundTripSeconds: response.roundTripSeconds
        )
    }

    func suggestCategory(
        transcript: String,
        categories: [ActivityCategory],
        configuration: AIProviderConfiguration,
        token: String
    ) async throws -> RemoteCategorySuggestion {
        let response = try await performRequest(
            request: OpenClawRequest(
                model: modelIdentifier(for: configuration),
                instructions: categoryInstructions(categories: categories),
                input: categoryInput(transcript: transcript, categories: categories),
                maxOutputTokens: 240
            ),
            configuration: configuration,
            token: token
        )

        let payload = try decodeJSONObject(OpenClawCategoryPayload.self, from: response.text)
        let name = payload.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let group = resolvedGroup(from: payload.group)
        let keywords = Array(
            Set(
                payload.keywords
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { $0.isEmpty == false }
                    + [name.lowercased(), transcript.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()]
            )
        )
        .sorted()

        guard name.isEmpty == false else {
            throw ClientError.parsingFailure(response.text)
        }

        return RemoteCategorySuggestion(
            name: name,
            group: group,
            keywords: keywords,
            roundTripSeconds: response.roundTripSeconds
        )
    }

    private func performRequest(
        request: OpenClawRequest,
        configuration: AIProviderConfiguration,
        token: String
    ) async throws -> OpenClawTextResponse {
        guard configuration.trimmedBaseURL.isEmpty == false else {
            throw ClientError.missingGatewayURL
        }

        guard token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
            throw ClientError.missingToken
        }

        guard let url = responsesURL(from: configuration.trimmedBaseURL) else {
            throw ClientError.invalidGatewayURL
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = configuration.requestTimeoutSeconds
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(token.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")
        urlRequest.httpBody = try JSONEncoder().encode(request)

        let startedAt = Date()
        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await URLSession.shared.data(for: urlRequest)
        } catch {
            throw transportError(from: error, url: url)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClientError.invalidResponse
        }

        if (200..<300).contains(httpResponse.statusCode) == false {
            let body = String(data: data, encoding: .utf8) ?? "unknown error"
            throw ClientError.httpFailure(httpResponse.statusCode, body)
        }

        let envelope = try decoder.decode(OpenClawResponseEnvelope.self, from: data)
        guard let text = envelope.outputText?.trimmingCharacters(in: .whitespacesAndNewlines), text.isEmpty == false else {
            throw ClientError.emptyOutput
        }

        return OpenClawTextResponse(
            text: text,
            roundTripSeconds: Date().timeIntervalSince(startedAt)
        )
    }

    private func modelIdentifier(for configuration: AIProviderConfiguration) -> String {
        "openclaw:\(configuration.effectiveAgentID)"
    }

    private func transportError(from error: Error, url: URL) -> ClientError {
        guard let urlError = error as? URLError else {
            return .transportFailure(error.localizedDescription)
        }

        let host = url.host?.lowercased() ?? ""
        let isTailnetHost = host.hasSuffix(".ts.net")

        switch urlError.code {
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateNotYetValid, .clientCertificateRejected, .clientCertificateRequired:
            if isTailnetHost {
                return .transportFailure("TLS 握手失败。这个 `.ts.net` 地址当前更像是 Mac 上的 Tailscale HTTPS 暴露问题，不是 OpenClaw 逻辑本身。若你这台 Mac 仍在使用 userspace Tailscale，真机上可能会出现这个错误。更稳的方案是改用完整的 Tailscale for macOS，或换成 Cloudflare Tunnel / HTTPS 反向代理。")
            }
            return .transportFailure("TLS 握手失败。请检查当前 HTTPS 证书是否有效，或先在 Safari 中打开这个 Gateway URL 看看是否也报证书错误。")
        case .cannotFindHost, .dnsLookupFailed:
            if isTailnetHost {
                return .transportFailure("当前设备还没有正确解析这个 `.ts.net` 地址。请确认 iPhone 已登录同一个 tailnet，并且 Tailscale 当前处于连接状态。")
            }
            return .transportFailure("当前设备找不到这个主机。请检查 Gateway URL 是否填对。")
        case .notConnectedToInternet, .networkConnectionLost:
            return .transportFailure("网络连接中断了。请确认 iPhone 当前网络可用，并且能访问你的 OpenClaw Gateway。")
        case .timedOut:
            return .transportFailure("连接超时了。OpenClaw 主机可能离线、网关没响应，或者当前网络到它的延迟过高。")
        default:
            return .transportFailure(urlError.localizedDescription)
        }
    }

    private func responsesURL(from rawValue: String) -> URL? {
        var normalized = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.hasPrefix("ws://") {
            normalized = "http://" + normalized.dropFirst(5)
        } else if normalized.hasPrefix("wss://") {
            normalized = "https://" + normalized.dropFirst(6)
        } else if normalized.contains("://") == false {
            let shouldUseHTTP = normalized.contains("127.0.0.1")
                || normalized.contains("localhost")
                || normalized.contains(".local")
                || normalized.contains(":")
            normalized = (shouldUseHTTP ? "http://" : "https://") + normalized
        }

        guard var components = URLComponents(string: normalized) else {
            return nil
        }

        let trimmedPath = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if trimmedPath == "v1/responses" {
            components.path = "/v1/responses"
        } else if trimmedPath.hasSuffix("v1/responses") == false {
            components.path = trimmedPath.isEmpty ? "/v1/responses" : "/\(trimmedPath)/v1/responses"
        }

        return components.url
    }

    private func analysisInstructions(categories: [ActivityCategory]) -> String {
        let categoryGuide = categories
            .map { "\($0.name)（\($0.group.rawValue)）" }
            .joined(separator: "、")

        return """
        你是 Chrono Flow 的小时回报整理器。
        你会接收一个用户刚结束的语音 transcript，以及已有的任务分类列表。
        transcript 里可能同时提到多件事。你要先判断一共包含几件事，再拆成 items 数组。
        你必须只返回一个 JSON 对象，不要 markdown，不要代码块，不要解释，不要额外文本。
        JSON 必须包含这些字段：
        suggestedTitle, summary, categoryName, categoryGroup, completionScore, rewardTier, confidence, coachNote, highlights, activity, progress, items

        items 里的每一项必须包含这些字段：
        suggestedTitle, summary, categoryName, categoryGroup, completionScore, confidence, highlights, activity, progress, weight, durationMinutes

        约束：
        1. categoryName 必须从以下现有分类里选一个最匹配的名字：\(categoryGuide)
        2. categoryGroup 只能是：学习、健康、个人、娱乐、杂务，并且必须与选中的 categoryName 对应。
        3. completionScore 和 items[*].completionScore 都必须是 0.05 到 1.0 之间的小数，不能返回 80 这种百分比整数。
        4. rewardTier 只能是 spark、momentum、rare 三者之一。
        5. confidence 和 items[*].confidence 必须是 0.0 到 1.0 的数字。
        6. highlights 和 items[*].highlights 返回 2 到 5 个简短标签，每个尽量控制在 10 个字以内。
        7. activity 是“用户现在在做什么”的提炼，progress 是“这一段完成了多少”的提炼。
        8. items 至少返回 1 项。若 transcript 明显提到两件或更多事，就必须拆成多项，并保持用户叙述顺序。
        9. 当前汇报时间段只是“从上次记录到现在”的最大参考范围，不代表这段时间一定全部有记录。不要为了填满时间段而虚构活动。
        10. items[*].durationMinutes 是你根据 transcript 推断的该事项分钟数；如果用户说“一小时”“半小时”“二十分钟”必须换算成分钟。如果用户说“一会儿”“休息了会儿”这类模糊时长，请结合语境给一个保守估计，通常 10 到 20 分钟。只有完全没有时长线索时才返回 null。
        11. 时间落点要贴近当前汇报结束时间：如果上次汇报到现在 3 小时，但 transcript 只提到约 1.5 小时活动，就只让 items 的 durationMinutes 合计约 1.5 小时，前面的空白不要补。
        12. items[*].weight 是该事项在已汇报活动里的占比权重，返回 0.05 到 1.0 之间的小数即可，不要求总和等于 1。
        13. suggestedTitle / summary / activity / progress 都尽量用简洁中文。
        """
    }

    private func categoryInstructions(categories: [ActivityCategory]) -> String {
        let categoryGuide = categories
            .map { "\($0.name)（\($0.group.rawValue)）" }
            .joined(separator: "、")

        return """
        你是 Chrono Flow 的任务分类助手。
        你会接收一段用户语音 transcript，目标是从中提炼出一个任务 / 分类名字，并判断它属于哪个分类组。
        你必须只返回一个 JSON 对象，不要 markdown，不要代码块，不要解释，不要额外文本。
        JSON 必须包含这些字段：
        name, group, keywords

        约束：
        1. group 只能是：学习、健康、个人、娱乐、杂务。
        2. name 要尽量短，通常控制在 2 到 10 个字，保留任务本身，不要带“创建一个”“帮我新增”这种指令词。
        3. keywords 返回 2 到 5 个短词，方便后续匹配。
        4. 如果 transcript 明显对应已有分类，请优先返回已有分类名。已有分类：\(categoryGuide)
        5. 输出语言尽量用简洁中文。
        """
    }

    private func analysisInput(draft: CheckInDraft, categories: [ActivityCategory]) -> String {
        let categoriesText = categories.map { category in
            [
                "name: \(category.name)",
                "group: \(category.group.rawValue)",
                "keywords: \(category.keywords.joined(separator: ", "))"
            ]
            .joined(separator: " | ")
        }
        .joined(separator: "\n")

        return """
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

    private func categoryInput(transcript: String, categories: [ActivityCategory]) -> String {
        let categoriesText = categories.map { category in
            [
                "name: \(category.name)",
                "group: \(category.group.rawValue)",
                "keywords: \(category.keywords.joined(separator: ", "))"
            ]
            .joined(separator: " | ")
        }
        .joined(separator: "\n")

        return """
        用户语音 transcript：
        \(transcript)

        当前已有分类：
        \(categoriesText)

        现在请输出最终 JSON。
        """
    }

    private func resolveCategory(
        from payload: OpenClawAnalysisPayload,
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
        from payload: OpenClawAnalysisPayload,
        categories: [ActivityCategory],
        draft: CheckInDraft
    ) -> [CheckInSegmentAnalysis] {
        let sourceItems = (payload.items ?? []).isEmpty
            ? [
                OpenClawAnalysisItemPayload(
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

        return sourceItems.compactMap { item in
            let category = resolveCategory(
                from: OpenClawAnalysisPayload(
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
            let activity = fallbackText(item.activity, fallback: draft.activity.isEmpty ? draft.transcript : draft.activity)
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
        from payload: OpenClawAnalysisPayload,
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

    private func formattedDuration(_ value: Double) -> String {
        if value < 1 {
            return String(format: "%.0f ms", value * 1000)
        }
        return String(format: "%.1f 秒", value)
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
}

private struct OpenClawRequest: Encodable {
    let model: String
    let instructions: String
    let input: String
    let maxOutputTokens: Int

    enum CodingKeys: String, CodingKey {
        case model
        case instructions
        case input
        case maxOutputTokens = "max_output_tokens"
    }
}

private struct OpenClawTextResponse {
    let text: String
    let roundTripSeconds: Double
}

private struct OpenClawResponseEnvelope: Decodable {
    let output: [OpenClawOutputItem]

    var outputText: String? {
        output
            .flatMap(\.content)
            .first(where: { $0.type == "output_text" })?
            .text
    }
}

private struct OpenClawOutputItem: Decodable {
    let content: [OpenClawContentItem]
}

private struct OpenClawContentItem: Decodable {
    let type: String
    let text: String?
}

private struct OpenClawPing: Codable {
    let ok: Bool
    let agent: String
}

private struct OpenClawAnalysisPayload: Codable {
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
    let items: [OpenClawAnalysisItemPayload]?
}

private struct OpenClawAnalysisItemPayload: Codable {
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

private struct OpenClawCategoryPayload: Codable {
    let name: String
    let group: String
    let keywords: [String]
}
