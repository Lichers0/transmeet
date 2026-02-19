import XCTest
import GRDB
@testable import Granola

final class ModelsTests: XCTestCase {

    func testMeetingCodable() throws {
        let meeting = Meeting(
            id: "test-id",
            title: "Standup",
            startedAt: Date(),
            endedAt: nil,
            status: .recording,
            audioPath: nil
        )
        let data = try JSONEncoder().encode(meeting)
        let decoded = try JSONDecoder().decode(Meeting.self, from: data)
        XCTAssertEqual(decoded.id, meeting.id)
        XCTAssertEqual(decoded.title, meeting.title)
        XCTAssertEqual(decoded.status, .recording)
    }

    func testMeetingStatusTransitions() {
        var meeting = Meeting(
            id: "test-id",
            title: "Test",
            startedAt: Date(),
            endedAt: nil,
            status: .recording,
            audioPath: nil
        )
        XCTAssertTrue(meeting.canTransition(to: .processing))
        XCTAssertFalse(meeting.canTransition(to: .recording))

        meeting.status = .processing
        XCTAssertTrue(meeting.canTransition(to: .done))
        XCTAssertFalse(meeting.canTransition(to: .recording))
    }

    func testTranscriptSegmentGRDB() throws {
        let dbQueue = try DatabaseQueue()
        try dbQueue.write { db in
            try db.create(table: "transcriptSegments") { t in
                t.primaryKey("id", .text)
                t.column("meetingId", .text).notNull()
                t.column("text", .text).notNull()
                t.column("startTime", .double).notNull()
                t.column("endTime", .double).notNull()
                t.column("speaker", .text)
                t.column("channel", .integer).notNull()
                t.column("confidence", .double).notNull()
                t.column("isFinal", .boolean).notNull()
            }
        }

        let segment = TranscriptSegment(
            id: "seg-1",
            meetingId: "meeting-1",
            text: "Hello world",
            startTime: 0.0,
            endTime: 1.5,
            speaker: "Speaker 1",
            channel: 0,
            confidence: 0.95,
            isFinal: true
        )

        try dbQueue.write { db in
            try segment.insert(db)
        }

        let fetched = try dbQueue.read { db in
            try TranscriptSegment.fetchOne(db, key: "seg-1")
        }
        XCTAssertEqual(fetched?.text, "Hello world")
        XCTAssertEqual(fetched?.speaker, "Speaker 1")
    }

    func testSummaryActionItemsParsing() throws {
        let items = [
            ActionItem(description: "Review PR", assignee: "John", deadline: "Friday"),
            ActionItem(description: "Update docs", assignee: nil, deadline: nil)
        ]
        let data = try JSONEncoder().encode(items)
        let decoded = try JSONDecoder().decode([ActionItem].self, from: data)
        XCTAssertEqual(decoded.count, 2)
        XCTAssertEqual(decoded[0].assignee, "John")
        XCTAssertNil(decoded[1].assignee)
    }
}
