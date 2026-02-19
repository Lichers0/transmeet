import Foundation
import GRDB

struct ActionItem: Codable {
    var description: String
    var assignee: String?
    var deadline: String?
}

struct MeetingSummary: Codable, Identifiable {
    var id: String
    var meetingId: String
    var title: String
    var summary: String
    var keyPoints: [String]
    var actionItems: [ActionItem]
    var decisions: [String]
    var provider: String
    var createdAt: Date = Date()
}

extension MeetingSummary: FetchableRecord, PersistableRecord {
    static let databaseTableName = "summaries"
}
