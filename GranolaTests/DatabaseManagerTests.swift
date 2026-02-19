import XCTest
import GRDB
@testable import Granola

final class DatabaseManagerTests: XCTestCase {

    var db: DatabaseManager!

    override func setUp() async throws {
        db = try DatabaseManager(inMemory: true)
    }

    func testCreateAndFetchMeeting() async throws {
        let meeting = Meeting(
            id: UUID().uuidString, title: "Test Meeting",
            startedAt: Date(), endedAt: nil, status: .recording, audioPath: nil
        )
        try await db.saveMeeting(meeting)
        let fetched = try await db.fetchMeeting(id: meeting.id)
        XCTAssertNotNil(fetched)
        XCTAssertEqual(fetched?.title, "Test Meeting")
    }

    func testSaveAndFetchTranscriptSegments() async throws {
        let meetingId = UUID().uuidString
        let meeting = Meeting(id: meetingId, title: "Test", startedAt: Date(),
                              endedAt: nil, status: .recording, audioPath: nil)
        try await db.saveMeeting(meeting)

        let segments = (0..<5).map { i in
            TranscriptSegment(
                id: UUID().uuidString, meetingId: meetingId,
                text: "Segment \(i)", startTime: Double(i),
                endTime: Double(i + 1), speaker: "Speaker 1",
                channel: 0, confidence: 0.9, isFinal: true
            )
        }
        for seg in segments {
            try await db.saveTranscriptSegment(seg)
        }
        let fetched = try await db.fetchTranscriptSegments(meetingId: meetingId)
        XCTAssertEqual(fetched.count, 5)
        XCTAssertEqual(fetched.first?.text, "Segment 0")
    }

    func testUpdateMeetingStatus() async throws {
        var meeting = Meeting(id: UUID().uuidString, title: "Test", startedAt: Date(),
                              endedAt: nil, status: .recording, audioPath: nil)
        try await db.saveMeeting(meeting)
        meeting.status = .processing
        try await db.saveMeeting(meeting)
        let fetched = try await db.fetchMeeting(id: meeting.id)
        XCTAssertEqual(fetched?.status, .processing)
    }

    func testFetchRecentMeetings() async throws {
        for i in 0..<3 {
            let meeting = Meeting(
                id: UUID().uuidString, title: "Meeting \(i)",
                startedAt: Date().addingTimeInterval(Double(i) * -3600),
                endedAt: nil, status: .done, audioPath: nil
            )
            try await db.saveMeeting(meeting)
        }
        let recent = try await db.fetchRecentMeetings(limit: 2)
        XCTAssertEqual(recent.count, 2)
    }

    func testSaveAndFetchChatMessages() async throws {
        let meetingId = UUID().uuidString
        let meeting = Meeting(id: meetingId, title: "Test", startedAt: Date(),
                              endedAt: nil, status: .done, audioPath: nil)
        try await db.saveMeeting(meeting)
        let msg = ChatMessage(id: UUID().uuidString, meetingId: meetingId,
                              role: .user, content: "What was the budget?")
        try await db.saveChatMessage(msg)
        let messages = try await db.fetchChatMessages(meetingId: meetingId)
        XCTAssertEqual(messages.count, 1)
        XCTAssertEqual(messages[0].role, .user)
    }
}
