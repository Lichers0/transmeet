import Foundation
import GRDB

struct ChatMessage: Codable, Identifiable {
    var id: String
    var meetingId: String
    var role: Role
    var content: String
    var createdAt: Date = Date()

    enum Role: String, Codable {
        case user, assistant
    }
}

extension ChatMessage: FetchableRecord, PersistableRecord {
    static let databaseTableName = "chatMessages"
}
