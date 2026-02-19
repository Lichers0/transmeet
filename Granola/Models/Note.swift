import Foundation
import GRDB

struct Note: Codable, Identifiable {
    var id: String
    var meetingId: String
    var content: String
    var updatedAt: Date = Date()
}

extension Note: FetchableRecord, PersistableRecord {
    static let databaseTableName = "notes"
}
