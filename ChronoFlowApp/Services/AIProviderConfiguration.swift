import Foundation
import ChronoFlowDomain

enum AIProvider: String, Codable, CaseIterable, Identifiable, Sendable {
    case openClawGateway
    case geminiAPI
    case localMock

    var id: String { rawValue }

    var title: String {
        switch self {
        case .openClawGateway: "OpenClaw"
        case .geminiAPI: "Gemini"
        case .localMock: "本地"
        }
    }

    var subtitle: String {
        switch self {
        case .openClawGateway: "结束录音后，把 transcript 发给你的 OpenClaw agent。"
        case .geminiAPI: "把录音直接发给 Gemini，由它返回 transcript 和结构化 JSON。"
        case .localMock: "分类、完成度和奖励判断在设备侧回退。"
        }
    }
}

struct AIProviderConfiguration: Codable, Hashable, Sendable {
    var provider: AIProvider
    var gatewayBaseURL: String
    var agentID: String
    var geminiModel: String
    var requestTimeoutSeconds: Double
    var fallbackToLocalOnFailure: Bool

    static let `default` = AIProviderConfiguration(
        provider: .localMock,
        gatewayBaseURL: "http://127.0.0.1:18789",
        agentID: "chronoflow",
        geminiModel: "gemini-2.5-flash-lite",
        requestTimeoutSeconds: 25,
        fallbackToLocalOnFailure: true
    )

    private enum CodingKeys: String, CodingKey {
        case provider
        case gatewayBaseURL
        case agentID
        case geminiModel
        case requestTimeoutSeconds
        case fallbackToLocalOnFailure
    }

    init(
        provider: AIProvider,
        gatewayBaseURL: String,
        agentID: String,
        geminiModel: String,
        requestTimeoutSeconds: Double,
        fallbackToLocalOnFailure: Bool
    ) {
        self.provider = provider
        self.gatewayBaseURL = gatewayBaseURL
        self.agentID = agentID
        self.geminiModel = geminiModel
        self.requestTimeoutSeconds = requestTimeoutSeconds
        self.fallbackToLocalOnFailure = fallbackToLocalOnFailure
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        provider = try container.decodeIfPresent(AIProvider.self, forKey: .provider) ?? Self.default.provider
        gatewayBaseURL = try container.decodeIfPresent(String.self, forKey: .gatewayBaseURL) ?? Self.default.gatewayBaseURL
        agentID = try container.decodeIfPresent(String.self, forKey: .agentID) ?? Self.default.agentID
        geminiModel = try container.decodeIfPresent(String.self, forKey: .geminiModel) ?? Self.default.geminiModel
        requestTimeoutSeconds = try container.decodeIfPresent(Double.self, forKey: .requestTimeoutSeconds) ?? Self.default.requestTimeoutSeconds
        fallbackToLocalOnFailure = try container.decodeIfPresent(Bool.self, forKey: .fallbackToLocalOnFailure) ?? Self.default.fallbackToLocalOnFailure
    }

    var trimmedBaseURL: String {
        gatewayBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedAgentID: String {
        agentID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var effectiveAgentID: String {
        trimmedAgentID.isEmpty ? recommendedAgentID : trimmedAgentID
    }

    var trimmedGeminiModel: String {
        geminiModel.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var effectiveGeminiModel: String {
        trimmedGeminiModel.isEmpty ? recommendedGeminiModel : trimmedGeminiModel
    }

    var recommendedGeminiModel: String {
        "gemini-2.5-flash-lite"
    }

    var recommendedAgentID: String {
        "chronoflow"
    }

    var usesOpenClaw: Bool {
        provider == .openClawGateway
    }

    var usesGemini: Bool {
        provider == .geminiAPI
    }

    var usesRemoteAI: Bool {
        usesOpenClaw || usesGemini
    }

    var gatewayReachabilityHint: GatewayReachabilityHint {
        let trimmed = trimmedBaseURL
        guard trimmed.isEmpty == false else {
            return .empty
        }

        var normalized = trimmed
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

        guard let components = URLComponents(string: normalized),
              let host = components.host?.lowercased()
        else {
            return .invalid
        }

        if host == "localhost" || host == "::1" || host == "127.0.0.1" {
            return .loopback
        }

        if host.hasSuffix(".local") || isPrivateIPv4(host) || host.contains(":") {
            return .overlayNetwork
        }

        if host.contains(".") == false {
            return .overlayNetwork
        }

        return .publicNetwork
    }

    var normalizedResponsesEndpoint: String? {
        var normalized = trimmedBaseURL
        guard normalized.isEmpty == false else {
            return nil
        }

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

        return components.url?.absoluteString
    }

    private func isPrivateIPv4(_ host: String) -> Bool {
        let parts = host.split(separator: ".").compactMap { Int($0) }
        guard parts.count == 4 else { return false }

        if parts[0] == 10 || parts[0] == 127 || parts[0] == 192 && parts[1] == 168 {
            return true
        }

        if parts[0] == 172 && (16...31).contains(parts[1]) {
            return true
        }

        if parts[0] == 100 && (64...127).contains(parts[1]) {
            return true
        }

        return false
    }
}

enum AnalysisSource: Sendable {
    case openClaw
    case gemini
    case localMock
    case localFallback

    var chipTitle: String {
        switch self {
        case .openClaw: "OpenClaw"
        case .gemini: "Gemini"
        case .localMock: "本地 AI"
        case .localFallback: "本地回退"
        }
    }

    var description: String {
        switch self {
        case .openClaw: "由你的 OpenClaw agent 整理"
        case .gemini: "由 Gemini API 整理"
        case .localMock: "由本地 mock 引擎整理"
        case .localFallback: "远程 AI 失败后已切回本地整理"
        }
    }
}

enum GatewayReachabilityHint: Sendable {
    case empty
    case invalid
    case loopback
    case overlayNetwork
    case publicNetwork

    var label: String {
        switch self {
        case .empty: "待填写"
        case .invalid: "格式异常"
        case .loopback: "仅本机"
        case .overlayNetwork: "局域网 / VPN"
        case .publicNetwork: "远程可达"
        }
    }

    var message: String {
        switch self {
        case .empty:
            return "还没有填写 Gateway URL。"
        case .invalid:
            return "当前地址格式看起来不完整，请检查协议、主机和端口。"
        case .loopback:
            return "这个地址只适合同一台 Mac 上的本地调试或模拟器。真机和异地网络都不能直接访问它。"
        case .overlayNetwork:
            return "这个地址更像局域网、Tailscale 或其他 VPN 地址。只要手机也能进同一个网络，就可以连通。"
        case .publicNetwork:
            return "这个地址看起来适合跨网络访问。只要你的 OpenClaw 已经正确暴露并带鉴权，手机就能直接连接。"
        }
    }
}

enum AIConnectionState: Equatable, Sendable {
    case idle
    case testing
    case success(String)
    case failure(String)

    var statusLine: String {
        switch self {
        case .idle:
            return "还没有测试连接。"
        case .testing:
            return "正在测试 AI 连接..."
        case .success(let value):
            return value
        case .failure(let value):
            return value
        }
    }
}

struct RemoteAnalysisResult: Sendable {
    var analysis: AIAnalysis
    var segments: [CheckInSegmentAnalysis]
    var extractedActivity: String
    var extractedProgress: String
    var roundTripSeconds: Double
    var transcript: String? = nil
}

struct RemoteCategorySuggestion: Sendable {
    var name: String
    var group: ActivityGroup
    var keywords: [String]
    var roundTripSeconds: Double
}
