import Foundation

struct RemoteTranscriptionResult: Sendable {
    var text: String
    var roundTripSeconds: Double
    var engine: String?
}

struct AITranscriptionClient {
    enum ClientError: LocalizedError {
        case missingGatewayURL
        case missingToken
        case invalidGatewayURL
        case missingAudio
        case invalidResponse
        case emptyTranscript
        case httpFailure(Int, String)
        case transportFailure(String)

        var errorDescription: String? {
            switch self {
            case .missingGatewayURL:
                return "还没有填写 AI 主机地址。"
            case .missingToken:
                return "还没有填写 Gateway token。"
            case .invalidGatewayURL:
                return "AI 主机地址格式不正确。"
            case .missingAudio:
                return "当前没有可发送的录音。"
            case .invalidResponse:
                return "AI 转写服务返回了无法识别的响应。"
            case .emptyTranscript:
                return "AI 没有识别出有效内容。"
            case .httpFailure(let code, let message):
                return "AI 转写请求失败（\(code)）：\(message)"
            case .transportFailure(let message):
                return message
            }
        }
    }

    private let decoder = JSONDecoder()

    func transcribeAudio(
        fileURL: URL,
        configuration: AIProviderConfiguration,
        token: String
    ) async throws -> RemoteTranscriptionResult {
        guard configuration.trimmedBaseURL.isEmpty == false else {
            throw ClientError.missingGatewayURL
        }

        guard token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
            throw ClientError.missingToken
        }

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw ClientError.missingAudio
        }

        guard let url = transcriptionURL(from: configuration.trimmedBaseURL) else {
            throw ClientError.invalidGatewayURL
        }

        let fileData = try Data(contentsOf: fileURL)
        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = max(configuration.requestTimeoutSeconds, 60)
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")
        request.httpBody = multipartBody(
            boundary: boundary,
            fileData: fileData,
            filename: fileURL.lastPathComponent
        )

        let startedAt = Date()
        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await URLSession.shared.data(for: request)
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

        let payload = try decoder.decode(TranscriptionPayload.self, from: data)
        let text = payload.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.isEmpty == false else {
            throw ClientError.emptyTranscript
        }

        return RemoteTranscriptionResult(
            text: text,
            roundTripSeconds: Date().timeIntervalSince(startedAt),
            engine: payload.engine
        )
    }

    private func multipartBody(boundary: String, fileData: Data, filename: String) -> Data {
        var body = Data()

        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"language\"\r\n\r\n".data(using: .utf8)!)
        body.append("auto\r\n".data(using: .utf8)!)

        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/mp4\r\n\r\n".data(using: .utf8)!)
        body.append(fileData)
        body.append("\r\n".data(using: .utf8)!)

        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        return body
    }

    private func transcriptionURL(from rawValue: String) -> URL? {
        var normalized = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.hasPrefix("ws://") {
            normalized = "http://" + normalized.dropFirst(5)
        } else if normalized.hasPrefix("wss://") {
            normalized = "https://" + normalized.dropFirst(6)
        } else if normalized.contains("://") == false {
            normalized = "http://" + normalized
        }

        guard var components = URLComponents(string: normalized) else {
            return nil
        }

        let derivedPort = (components.port ?? 18_789) + 1
        components.port = derivedPort
        components.path = "/transcribe"
        components.query = nil
        components.fragment = nil
        return components.url
    }

    private func transportError(from error: Error, url: URL) -> ClientError {
        guard let urlError = error as? URLError else {
            return .transportFailure(error.localizedDescription)
        }

        switch urlError.code {
        case .cannotFindHost, .dnsLookupFailed:
            return .transportFailure("找不到 AI 转写主机。请确认运行 OpenClaw 的 Mac 仍然在线，并且转写服务也已启动。")
        case .notConnectedToInternet, .networkConnectionLost:
            return .transportFailure("网络连接中断了。请确认 iPhone 当前网络可用，并且能访问这台 AI 主机。")
        case .timedOut:
            return .transportFailure("AI 转写超时了。通常是主机侧转写模型还没准备好，或当前音频太长。")
        case .cannotConnectToHost:
            let host = url.host ?? "AI 主机"
            return .transportFailure("连不上 \(host) 的 AI 转写服务。请确认主机侧的转写服务已经启动。")
        default:
            return .transportFailure(urlError.localizedDescription)
        }
    }
}

private struct TranscriptionPayload: Decodable {
    let text: String
    let engine: String?
}
