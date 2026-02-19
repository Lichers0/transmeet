import Foundation

// MARK: - Meeting context for AI chat interactions

struct MeetingContext {
    let transcript: String
    let notes: String
    let summary: String
}

// MARK: - Parsed summary returned by AI providers

struct ParsedSummary {
    let title: String
    let summary: String
    let keyPoints: [String]
    let actionItems: [ActionItem]
    let decisions: [String]
}

// MARK: - AI Provider protocol

protocol AIProvider {
    var name: String { get }
    func summarize(transcript: String, notes: String) async throws -> ParsedSummary
    func chat(message: String, context: MeetingContext) async throws -> AsyncStream<String>
    func isAvailable() async -> Bool
}
