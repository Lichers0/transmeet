import Foundation

// MARK: - Prompt construction and response parsing utilities

enum PromptTemplates {

    // MARK: - Build a summarization prompt from transcript and notes

    static func summarize(transcript: String, notes: String) -> String {
        """
        You are a meeting assistant. Analyze the meeting transcript and user's notes below.
        The user's notes represent what they found important -- prioritize these.

        ## Transcript
        \(transcript)

        ## User's Notes
        \(notes)

        ## Instructions
        Produce a JSON object with this exact structure:
        {
            "title": "short meeting title",
            "summary": "3-5 sentence summary",
            "keyPoints": ["point 1", "point 2"],
            "actionItems": [{"description": "task", "assignee": "person or null", "deadline": "date or null"}],
            "decisions": ["decision 1"]
        }

        Respond ONLY with the JSON object, no other text.
        """
    }

    // MARK: - Build a chat prompt with meeting context

    static func chat(question: String, context: MeetingContext) -> String {
        """
        You are a meeting assistant. Answer questions about the meeting below.

        ## Meeting Summary
        \(context.summary)

        ## Full Transcript
        \(context.transcript)

        ## User's Notes
        \(context.notes)

        ## Question
        \(question)

        Answer concisely based on the meeting content.
        """
    }

    // MARK: - Parse an AI response into a ParsedSummary

    static func parseSummaryResponse(_ text: String) throws -> ParsedSummary {
        // Extract JSON from potential markdown code block
        let jsonString: String
        if let start = text.range(of: "```json"),
           let end = text.range(of: "```", range: start.upperBound..<text.endIndex) {
            jsonString = String(text[start.upperBound..<end.lowerBound])
                .trimmingCharacters(in: .whitespacesAndNewlines)
        } else if let start = text.range(of: "{"),
                  let end = text.range(of: "}", options: .backwards) {
            jsonString = String(text[start.lowerBound...end.lowerBound])
        } else {
            jsonString = text
        }

        guard let data = jsonString.data(using: .utf8) else {
            throw NSError(
                domain: "PromptTemplates",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to encode JSON string"]
            )
        }

        struct RawSummary: Codable {
            let title: String
            let summary: String
            let keyPoints: [String]
            let actionItems: [RawActionItem]
            let decisions: [String]
        }

        struct RawActionItem: Codable {
            let description: String
            let assignee: String?
            let deadline: String?
        }

        let raw = try JSONDecoder().decode(RawSummary.self, from: data)
        return ParsedSummary(
            title: raw.title,
            summary: raw.summary,
            keyPoints: raw.keyPoints,
            actionItems: raw.actionItems.map {
                ActionItem(description: $0.description, assignee: $0.assignee, deadline: $0.deadline)
            },
            decisions: raw.decisions
        )
    }
}
