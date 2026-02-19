import Foundation

// MARK: - OpenAI API provider

final class OpenAIProvider: AIProvider {
    let name = "OpenAI"
    private let apiKey: String
    private let model: String

    init(apiKey: String, model: String = "gpt-4o-mini") {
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

    // MARK: - Send a non-streaming request to the OpenAI API

    private func sendMessage(_ content: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "messages": [["role": "user", "content": content]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = json?["choices"] as? [[String: Any]]
        let message = choices?.first?["message"] as? [String: Any]
        return message?["content"] as? String ?? ""
    }

    // MARK: - Stream a response from the OpenAI API using SSE

    private func streamMessage(_ content: String) -> AsyncStream<String> {
        AsyncStream { continuation in
            Task {
                var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
                request.httpMethod = "POST"
                request.setValue("Bearer \(self.apiKey)", forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")

                let body: [String: Any] = [
                    "model": self.model,
                    "stream": true,
                    "messages": [["role": "user", "content": content]]
                ]
                request.httpBody = try? JSONSerialization.data(withJSONObject: body)

                guard let (bytes, _) = try? await URLSession.shared.bytes(for: request) else {
                    continuation.finish()
                    return
                }

                for try await line in bytes.lines {
                    if line.hasPrefix("data: "), line != "data: [DONE]",
                       let data = line.dropFirst(6).data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let choices = json["choices"] as? [[String: Any]],
                       let delta = choices.first?["delta"] as? [String: Any],
                       let text = delta["content"] as? String {
                        continuation.yield(text)
                    }
                }
                continuation.finish()
            }
        }
    }
}
