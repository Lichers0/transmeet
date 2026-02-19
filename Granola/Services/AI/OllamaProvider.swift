import Foundation

// MARK: - Ollama local LLM provider

final class OllamaProvider: AIProvider {
    let name = "Ollama"
    private let model: String
    private let baseURL: String

    init(model: String = "llama3.2", baseURL: String = "http://localhost:11434") {
        self.model = model
        self.baseURL = baseURL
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

    func isAvailable() async -> Bool {
        guard let url = URL(string: "\(baseURL)/api/tags") else { return false }
        guard let (_, response) = try? await URLSession.shared.data(from: url),
              let http = response as? HTTPURLResponse else { return false }
        return http.statusCode == 200
    }

    // MARK: - Send a non-streaming request to the Ollama API

    private func sendMessage(_ content: String) async throws -> String {
        var request = URLRequest(url: URL(string: "\(baseURL)/api/generate")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = ["model": model, "prompt": content, "stream": false]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return json?["response"] as? String ?? ""
    }

    // MARK: - Stream a response from the Ollama API

    private func streamMessage(_ content: String) -> AsyncStream<String> {
        AsyncStream { continuation in
            Task {
                var request = URLRequest(url: URL(string: "\(self.baseURL)/api/generate")!)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")

                let body: [String: Any] = ["model": self.model, "prompt": content, "stream": true]
                request.httpBody = try? JSONSerialization.data(withJSONObject: body)

                guard let (bytes, _) = try? await URLSession.shared.bytes(for: request) else {
                    continuation.finish()
                    return
                }

                for try await line in bytes.lines {
                    if let data = line.data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let text = json["response"] as? String {
                        continuation.yield(text)
                    }
                }
                continuation.finish()
            }
        }
    }
}
