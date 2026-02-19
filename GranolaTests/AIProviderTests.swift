import XCTest
@testable import Granola

final class AIProviderTests: XCTestCase {

    func testSummarizePromptConstruction() {
        let transcript = "Speaker 0: Hello\nSpeaker 1: Hi there"
        let notes = "- discussed project timeline"
        let prompt = PromptTemplates.summarize(transcript: transcript, notes: notes)
        XCTAssertTrue(prompt.contains(transcript))
        XCTAssertTrue(prompt.contains(notes))
        XCTAssertTrue(prompt.contains("JSON"))
    }

    func testChatPromptConstruction() {
        let context = MeetingContext(
            transcript: "Speaker 0: Budget is 50k",
            notes: "budget discussion",
            summary: "Discussed budget"
        )
        let prompt = PromptTemplates.chat(question: "What was the budget?", context: context)
        XCTAssertTrue(prompt.contains("50k"))
        XCTAssertTrue(prompt.contains("What was the budget?"))
    }

    func testParseSummaryJSON() throws {
        let json = """
        {
            "title": "Project Standup",
            "summary": "Discussed Q3 timeline and budget.",
            "keyPoints": ["Timeline is tight", "Budget approved"],
            "actionItems": [
                {"description": "Review PR", "assignee": "John", "deadline": "Friday"}
            ],
            "decisions": ["Go with option A"]
        }
        """
        let parsed = try PromptTemplates.parseSummaryResponse(json)
        XCTAssertEqual(parsed.title, "Project Standup")
        XCTAssertEqual(parsed.keyPoints.count, 2)
        XCTAssertEqual(parsed.actionItems.count, 1)
        XCTAssertEqual(parsed.actionItems[0].assignee, "John")
        XCTAssertEqual(parsed.decisions.count, 1)
    }

    func testParseSummaryFromMarkdownWrappedJSON() throws {
        let response = """
        Here is the summary:
        ```json
        {
            "title": "Test",
            "summary": "A test meeting.",
            "keyPoints": ["Point 1"],
            "actionItems": [],
            "decisions": []
        }
        ```
        """
        let parsed = try PromptTemplates.parseSummaryResponse(response)
        XCTAssertEqual(parsed.title, "Test")
    }
}
