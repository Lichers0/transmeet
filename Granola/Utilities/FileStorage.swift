import Foundation

struct FileStorage {
    let baseURL: URL

    static let defaultBaseURL: URL = {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Granola")
    }()

    init(baseURL: URL? = nil) {
        self.baseURL = baseURL ?? Self.defaultBaseURL
    }

    func audioFilePath(meetingId: String, suffix: String = ".caf") throws -> URL {
        let dir = baseURL.appendingPathComponent("audio")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("\(meetingId)\(suffix)")
    }
}
