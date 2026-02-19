import Foundation

// MARK: - Anthropic Claude API provider

final class ClaudeProvider: AIProvider {
    let name = "Claude"
    private let apiKey: String
    private let model: String

    init(apiKey: String, model: String = "claude-sonnet-4-6") {
        self.apiKey = apiKey
        self.model = model
    }

    func summarize(transcript: String, notes: String) async throws -> ParsedSummary {
        let prompt = PromptTemplates.summarize(transcript: transcript, notes: notes)
        let response = try await sendMessage(prompt)
        return try PromptTemplates.parseSummaryResponse(response)
    }

    func chat(message: String, context: MeetingContext) async throws -> AsyncStream<String> {
        let prompt = PromptTemplates.chat(question: message, context: context)
        return streamMessage(prompt)
    }

    func isAvailable() async -> Bool { !apiKey.isEmpty }

    // MARK: - Send a non-streaming message to the Claude API

    private func sendMessage(_ content: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 4096,
            "messages": [["role": "user", "content": content]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let contentArray = json?["content"] as? [[String: Any]]
        return contentArray?.first?["text"] as? String ?? ""
    }

    // MARK: - Stream a message from the Claude API using SSE

    private func streamMessage(_ content: String) -> AsyncStream<String> {
        AsyncStream { continuation in
            Task {
                var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
                request.httpMethod = "POST"
                request.setValue(self.apiKey, forHTTPHeaderField: "x-api-key")
                request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")

                let body: [String: Any] = [
                    "model": self.model,
                    "max_tokens": 4096,
                    "stream": true,
                    "messages": [["role": "user", "content": content]]
                ]
                request.httpBody = try? JSONSerialization.data(withJSONObject: body)

                guard let (bytes, _) = try? await URLSession.shared.bytes(for: request) else {
                    continuation.finish()
                    return
                }

                for try await line in bytes.lines {
                    if line.hasPrefix("data: "),
                       let data = line.dropFirst(6).data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       json["type"] as? String == "content_block_delta",
                       let delta = json["delta"] as? [String: Any],
                       let text = delta["text"] as? String {
                        continuation.yield(text)
                    }
                }
                continuation.finish()
            }
        }
    }
}
