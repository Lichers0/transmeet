import Foundation
import GRDB

final class DatabaseManager: Sendable {
    private let dbPool: any DatabaseWriter

    init(inMemory: Bool = false) throws {
        if inMemory {
            let dbQueue = try DatabaseQueue()
            var migrator = DatabaseMigrator()
            AppMigrations.register(&migrator)
            try migrator.migrate(dbQueue)
            self.dbPool = dbQueue
        } else {
            let url = FileStorage.defaultBaseURL.appendingPathComponent("db.sqlite")
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let pool = try DatabasePool(path: url.path)
            var migrator = DatabaseMigrator()
            AppMigrations.register(&migrator)
            try migrator.migrate(pool)
            self.dbPool = pool
        }
    }

    // MARK: - Meetings

    func saveMeeting(_ meeting: Meeting) async throws {
        try await dbPool.write { db in
            try meeting.save(db)
        }
    }

    func fetchMeeting(id: String) async throws -> Meeting? {
        try await dbPool.read { db in
            try Meeting.fetchOne(db, key: id)
        }
    }

    func fetchRecentMeetings(limit: Int = 10) async throws -> [Meeting] {
        try await dbPool.read { db in
            try Meeting.order(Column("startedAt").desc).limit(limit).fetchAll(db)
        }
    }

    // MARK: - Transcript Segments

    func saveTranscriptSegment(_ segment: TranscriptSegment) async throws {
        try await dbPool.write { db in
            try segment.save(db)
        }
    }

    func fetchTranscriptSegments(meetingId: String) async throws -> [TranscriptSegment] {
        try await dbPool.read { db in
            try TranscriptSegment
                .filter(Column("meetingId") == meetingId)
                .order(Column("startTime").asc)
                .fetchAll(db)
        }
    }

    // MARK: - Notes

    func saveNote(_ note: Note) async throws {
        try await dbPool.write { db in
            try note.save(db)
        }
    }

    func fetchNote(meetingId: String) async throws -> Note? {
        try await dbPool.read { db in
            try Note.filter(Column("meetingId") == meetingId).fetchOne(db)
        }
    }

    // MARK: - Summaries

    func saveSummary(_ summary: MeetingSummary) async throws {
        try await dbPool.write { db in
            try summary.save(db)
        }
    }

    func fetchSummary(meetingId: String) async throws -> MeetingSummary? {
        try await dbPool.read { db in
            try MeetingSummary.filter(Column("meetingId") == meetingId).fetchOne(db)
        }
    }

    // MARK: - Chat

    func saveChatMessage(_ message: ChatMessage) async throws {
        try await dbPool.write { db in
            try message.save(db)
        }
    }

    func fetchChatMessages(meetingId: String) async throws -> [ChatMessage] {
        try await dbPool.read { db in
            try ChatMessage
                .filter(Column("meetingId") == meetingId)
                .order(Column("createdAt").asc)
                .fetchAll(db)
        }
    }
}
