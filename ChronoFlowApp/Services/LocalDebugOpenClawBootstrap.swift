import Foundation

#if DEBUG
enum LocalDebugOpenClawBootstrap {
    static let token: String? = nil

    static let loopbackGatewayBaseURL = "http://127.0.0.1:18789"
    static let legacyGatewayBaseURLs: Set<String> = []

    static func shouldReplaceStoredGatewayURL(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty
            || trimmed == AIProviderConfiguration.default.trimmedBaseURL
            || trimmed == loopbackGatewayBaseURL
            || legacyGatewayBaseURLs.contains(trimmed)
    }
}
#else
enum LocalDebugOpenClawBootstrap {
    static let configuration: AIProviderConfiguration? = nil
    static let token: String? = nil
}
#endif
