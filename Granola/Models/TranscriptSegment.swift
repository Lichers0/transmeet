import Foundation
import GRDB

struct TranscriptSegment: Codable, Identifiable {
    var id: String
    var meetingId: String
    var text: String
    var startTime: Double
    var endTime: Double
    var speaker: String?
    var channel: Int
    var confidence: Double
    var isFinal: Bool
}

extension TranscriptSegment: FetchableRecord, PersistableRecord {
    static let databaseTableName = "transcriptSegments"
}
