import Foundation

struct ChatMessage {
    let role: String
    let text: String
    let imageBase64PNG: String?

    init(role: String, text: String, imageBase64PNG: String? = nil) {
        self.role = role
        self.text = text
        self.imageBase64PNG = imageBase64PNG
    }
}

final class LLMClient {
    static let shared = LLMClient()
    private init() {}

    func streamCompletion(
        endpoint: ModelEndpointConfig,
        apiKey: String,
        messages: [ChatMessage],
        temperature: Double = 0.25,
        maxTokens: Int = 1800,
        onFirstToken: ((Int) -> Void)? = nil,
        onDelta: @escaping (String) -> Void
    ) async throws -> String {
        let cleanedKey = normalizeApiKey(apiKey, baseURL: endpoint.baseURL)
        guard !endpoint.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NSError(domain: "LLMClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "未配置模型 Base URL"])
        }
        if !endpoint.baseURL.contains("127.0.0.1") && !endpoint.baseURL.contains("localhost") && cleanedKey.isEmpty {
            throw NSError(domain: "LLMClient", code: -2, userInfo: [NSLocalizedDescriptionKey: "请先在设置中配置该模型的 API Key（将加密保存在系统钥匙串）"])
        }

        let url = try buildChatURL(baseURL: endpoint.baseURL)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 90
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !cleanedKey.isEmpty {
            req.setValue("Bearer \(cleanedKey)", forHTTPHeaderField: "Authorization")
        }

        let serializedMessages: [[String: Any]] = messages.map { msg in
            if let imgB64 = msg.imageBase64PNG {
                return [
                    "role": msg.role,
                    "content": [
                        ["type": "text", "text": msg.text],
                        ["type": "image_url", "image_url": ["url": "data:image/png;base64,\(imgB64)"]]
                    ]
                ]
            } else {
                return ["role": msg.role, "content": msg.text]
            }
        }

        var body: [String: Any] = [
            "model": endpoint.model,
            "messages": serializedMessages,
            "stream": true,
            "max_tokens": maxTokens
        ]
        if !endpoint.model.lowercased().contains("reasoner") && !endpoint.model.lowercased().hasPrefix("o1") && !endpoint.model.lowercased().hasPrefix("o3") {
            body["temperature"] = temperature
        }

        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let startedAt = Date()
        let (bytes, response) = try await URLSession.shared.bytes(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "LLMClient", code: -3, userInfo: [NSLocalizedDescriptionKey: "无效的 HTTP 响应"])
        }

        guard (200..<300).contains(http.statusCode) else {
            var errBody = ""
            for try await line in bytes.lines {
                errBody += line
                if errBody.count > 600 { break }
            }
            throw NSError(domain: "LLMClient", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: "模型接口返回 HTTP \(http.statusCode)：\(errBody.prefix(260))"
            ])
        }

        var full = ""
        var gotFirst = false

        for try await rawLine in bytes.lines {
            try Task.checkCancellation()
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard line.hasPrefix("data:") else { continue }
            let payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            if payload == "[DONE]" { break }
            guard let data = payload.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = json["choices"] as? [[String: Any]],
                  let delta = choices.first?["delta"] as? [String: Any],
                  let piece = delta["content"] as? String,
                  !piece.isEmpty else {
                continue
            }

            if !gotFirst {
                gotFirst = true
                let ms = Int(Date().timeIntervalSince(startedAt) * 1000)
                onFirstToken?(ms)
            }
            full += piece
            onDelta(piece)
        }

        return full.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func testConnectivity(endpoint: ModelEndpointConfig, apiKey: String) async -> (ok: Bool, message: String) {
        do {
            var ttftMs = 0
            let reply = try await streamCompletion(
                endpoint: endpoint,
                apiKey: apiKey,
                messages: [ChatMessage(role: "user", text: "只回复两个字：连通")],
                temperature: 0,
                maxTokens: 16,
                onFirstToken: { ttftMs = $0 },
                onDelta: { _ in }
            )
            return (true, "连通成功 · 首字延迟 \(ttftMs)ms（返回：\(reply.prefix(16))）")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    private func buildChatURL(baseURL: String) throws -> URL {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        let finalStr = trimmed.hasSuffix("/chat/completions") ? trimmed : "\(trimmed)/chat/completions"
        guard let url = URL(string: finalStr) else {
            throw NSError(domain: "LLMClient", code: -4, userInfo: [NSLocalizedDescriptionKey: "Base URL 格式错误：\(baseURL)"])
        }
        return url
    }

    private func normalizeApiKey(_ key: String, baseURL: String) -> String {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && !trimmed.hasPrefix("sk-") && baseURL.contains("api.deepseek.com") {
            return "sk-\(trimmed)"
        }
        return trimmed
    }
}
