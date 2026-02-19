import Foundation

// Parsed result from Deepgram streaming transcription API
struct DeepgramResult {
    let transcript: String
    let startTime: Double
    let endTime: Double
    let channel: Int
    let speaker: String?
    let confidence: Double
    let isFinal: Bool
}

// WebSocket client for Deepgram real-time speech-to-text API
final class DeepgramClient {
    private var webSocket: URLSessionWebSocketTask?
    private let apiKey: String
    private var onResult: ((DeepgramResult) -> Void)?
    private var onError: ((Error) -> Void)?
    private var onConnectionChange: ((Bool) -> Void)?
    private var reconnectAttempts = 0
    private let maxReconnectAttempts = 10

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func connect(
        sampleRate: Int = 16000,
        channels: Int = 2,
        onResult: @escaping (DeepgramResult) -> Void,
        onError: @escaping (Error) -> Void,
        onConnectionChange: @escaping (Bool) -> Void
    ) {
        self.onResult = onResult
        self.onError = onError
        self.onConnectionChange = onConnectionChange

        let params = [
            "model=nova-2",
            "sample_rate=\(sampleRate)",
            "channels=\(channels)",
            "multichannel=true",
            "diarize=true",
            "punctuate=true",
            "interim_results=true",
            "encoding=linear16",
            "language=multi"
        ].joined(separator: "&")

        var request = URLRequest(
            url: URL(string: "wss://api.deepgram.com/v1/listen?\(params)")!
        )
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")

        let session = URLSession(configuration: .default)
        webSocket = session.webSocketTask(with: request)
        webSocket?.resume()
        reconnectAttempts = 0
        onConnectionChange(true)
        receiveMessages()
    }

    // Send raw audio data to Deepgram for transcription
    func sendAudio(_ data: Data) {
        webSocket?.send(.data(data)) { [weak self] error in
            if let error {
                self?.onError?(error)
            }
        }
    }

    // Gracefully close the WebSocket connection
    func disconnect() {
        webSocket?.send(.data(Data())) { _ in }
        webSocket?.cancel(with: .normalClosure, reason: nil)
        webSocket = nil
        onConnectionChange?(false)
    }

    // Continuously receive WebSocket messages
    private func receiveMessages() {
        webSocket?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    if let data = text.data(using: .utf8),
                       let parsed = try? Self.parseResponse(data) {
                        self.onResult?(parsed)
                    }
                case .data(let data):
                    if let parsed = try? Self.parseResponse(data) {
                        self.onResult?(parsed)
                    }
                @unknown default:
                    break
                }
                self.receiveMessages()
            case .failure(let error):
                self.onError?(error)
                self.onConnectionChange?(false)
                self.attemptReconnect()
            }
        }
    }

    // Reconnect with exponential backoff
    private func attemptReconnect() {
        guard reconnectAttempts < maxReconnectAttempts else { return }
        reconnectAttempts += 1
        let delay = min(pow(2.0, Double(reconnectAttempts)), 30.0)
        DispatchQueue.global().asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, let onResult = self.onResult,
                  let onError = self.onError,
                  let onChange = self.onConnectionChange else { return }
            self.connect(onResult: onResult, onError: onError, onConnectionChange: onChange)
        }
    }

    // MARK: - Response Parsing (static for testability)

    /// Parse a Deepgram WebSocket JSON response into a DeepgramResult.
    /// Returns nil for non-Results messages or empty transcripts.
    static func parseResponse(_ data: Data) throws -> DeepgramResult? {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String,
              type == "Results" else {
            return nil
        }

        guard let channel = json["channel"] as? [String: Any],
              let alternatives = channel["alternatives"] as? [[String: Any]],
              let first = alternatives.first,
              let transcript = first["transcript"] as? String,
              !transcript.isEmpty else {
            return nil
        }

        let channelIndex = json["channel_index"] as? [Int]
        let channelNum = channelIndex?.first ?? 0
        let confidence = first["confidence"] as? Double ?? 0.0
        let startTime = json["start"] as? Double ?? 0.0
        let duration = json["duration"] as? Double ?? 0.0
        let isFinal = json["is_final"] as? Bool ?? false

        // Determine dominant speaker from word-level diarization
        var speaker: String?
        if let words = first["words"] as? [[String: Any]] {
            let speakers = words.compactMap { $0["speaker"] as? Int }
            if let dominant = speakers.max(by: { a, b in
                speakers.filter { s in s == a }.count < speakers.filter { s in s == b }.count
            }) {
                speaker = "Speaker \(dominant)"
            }
        }

        return DeepgramResult(
            transcript: transcript,
            startTime: startTime,
            endTime: startTime + duration,
            channel: channelNum,
            speaker: speaker,
            confidence: confidence,
            isFinal: isFinal
        )
    }
}
