import XCTest
@testable import Granola

final class FileStorageTests: XCTestCase {

    var storage: FileStorage!

    override func setUp() {
        storage = FileStorage(baseURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("GranolaTests-\(UUID().uuidString)"))
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: storage.baseURL)
    }

    func testAudioDirectoryCreation() throws {
        let path = try storage.audioFilePath(meetingId: "test-123")
        XCTAssertTrue(path.path.contains("audio"))
        XCTAssertTrue(path.path.contains("test-123"))
    }

    func testBaseDirectoryCreatedOnDemand() throws {
        let _ = try storage.audioFilePath(meetingId: "test")
        XCTAssertTrue(FileManager.default.fileExists(atPath: storage.baseURL.path))
    }
}
