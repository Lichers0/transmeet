import Foundation
import GRDB

struct Meeting: Codable, Identifiable {
    var id: String
    var title: String
    var startedAt: Date
    var endedAt: Date?
    var status: Status
    var audioPath: String?
    var createdAt: Date = Date()

    enum Status: String, Codable {
        case recording, processing, done
    }

    func canTransition(to newStatus: Status) -> Bool {
        switch (status, newStatus) {
        case (.recording, .processing): return true
        case (.processing, .done): return true
        default: return false
        }
    }
}

extension Meeting: FetchableRecord, PersistableRecord {
    static let databaseTableName = "meetings"
}
