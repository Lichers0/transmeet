# Granola MVP Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a native macOS menu bar app that records meeting audio (mic + system), transcribes in real-time via Deepgram, lets users take notes, and generates AI summaries.

**Architecture:** Three-layer architecture (UI/Service/Data). SwiftUI app with menu bar presence. Audio captured via AVAudioEngine (mic) and ScreenCaptureKit (system), mixed into dual-channel stereo, streamed to Deepgram WebSocket. AI summaries via pluggable providers (Claude/OpenAI/Ollama). All data stored locally in SQLite (GRDB.swift).

**Tech Stack:** Swift 5.9+, SwiftUI, macOS 13+, GRDB.swift, ScreenCaptureKit, AVFoundation, URLSessionWebSocketTask

---

## Project Structure

```
Granola/
├── project.yml
├── Granola/
│   ├── App/
│   │   ├── GranolaApp.swift
│   │   └── AppState.swift
│   ├── Models/
│   │   ├── Meeting.swift
│   │   ├── TranscriptSegment.swift
│   │   ├── Note.swift
│   │   ├── Summary.swift
│   │   └── ChatMessage.swift
│   ├── Database/
│   │   ├── DatabaseManager.swift
│   │   └── Migrations.swift
│   ├── Services/
│   │   ├── Audio/
│   │   │   ├── MicrophoneCapture.swift
│   │   │   ├── SystemAudioCapture.swift
│   │   │   └── AudioMixer.swift
│   │   ├── Transcription/
│   │   │   └── DeepgramClient.swift
│   │   ├── AI/
│   │   │   ├── AIProvider.swift
│   │   │   ├── ClaudeProvider.swift
│   │   │   ├── OpenAIProvider.swift
│   │   │   ├── OllamaProvider.swift
│   │   │   └── PromptTemplates.swift
│   │   └── MeetingManager.swift
│   ├── Views/
│   │   ├── MenuBarView.swift
│   │   ├── MeetingWindow.swift
│   │   ├── TranscriptView.swift
│   │   ├── NotesEditor.swift
│   │   ├── ReviewWindow.swift
│   │   ├── SummaryView.swift
│   │   ├── ChatView.swift
│   │   └── SettingsView.swift
│   ├── Utilities/
│   │   └── FileStorage.swift
│   └── Resources/
│       ├── Info.plist
│       └── Granola.entitlements
└── GranolaTests/
    ├── ModelsTests.swift
    ├── DatabaseManagerTests.swift
    ├── DeepgramClientTests.swift
    ├── AIProviderTests.swift
    └── FileStorageTests.swift
```

---

## Task 1: Project Setup

**Files:**
- Create: `project.yml`
- Create: `Granola/App/GranolaApp.swift`
- Create: `Granola/Resources/Info.plist`
- Create: `Granola/Resources/Granola.entitlements`

**Step 1: Install XcodeGen**

```bash
brew install xcodegen
```

**Step 2: Create project.yml**

```yaml
name: Granola
options:
  bundleIdPrefix: com.granola
  deploymentTarget:
    macOS: "13.0"
  xcodeVersion: "15.0"
  generateEmptyDirectories: true

packages:
  GRDB:
    url: https://github.com/groue/GRDB.swift
    from: "7.0.0"

targets:
  Granola:
    type: application
    platform: macOS
    sources: [Granola]
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.granola.app
        MARKETING_VERSION: "0.1.0"
        CURRENT_PROJECT_VERSION: 1
        INFOPLIST_FILE: Granola/Resources/Info.plist
        CODE_SIGN_ENTITLEMENTS: Granola/Resources/Granola.entitlements
        SWIFT_VERSION: "5.9"
    dependencies:
      - package: GRDB
    entitlements:
      path: Granola/Resources/Granola.entitlements
      properties:
        com.apple.security.app-sandbox: false
        com.apple.security.audio.capture: true
        com.apple.security.screen-capture: true
        com.apple.security.network.client: true

  GranolaTests:
    type: bundle.unit-test
    platform: macOS
    sources: [GranolaTests]
    dependencies:
      - target: Granola
    settings:
      base:
        SWIFT_VERSION: "5.9"
```

**Step 3: Create Info.plist**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Granola</string>
    <key>CFBundleDisplayName</key>
    <string>Granola</string>
    <key>CFBundleIdentifier</key>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
    <key>CFBundleVersion</key>
    <string>$(CURRENT_PROJECT_VERSION)</string>
    <key>CFBundleShortVersionString</key>
    <string>$(MARKETING_VERSION)</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSMicrophoneUsageDescription</key>
    <string>Granola needs microphone access to record meeting audio.</string>
    <key>NSScreenCaptureUsageDescription</key>
    <string>Granola needs screen capture access to record system audio during meetings.</string>
</dict>
</plist>
```

Note: `LSUIElement = true` makes the app a menu-bar-only app (no Dock icon).

**Step 4: Create entitlements**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <false/>
    <key>com.apple.security.audio.capture</key>
    <true/>
    <key>com.apple.security.screen-capture</key>
    <true/>
    <key>com.apple.security.network.client</key>
    <true/>
</dict>
</plist>
```

Note: Sandbox disabled for MVP -- ScreenCaptureKit + AVAudioEngine are easier without it. Can add sandbox later.

**Step 5: Create GranolaApp.swift**

```swift
import SwiftUI

@main
struct GranolaApp: App {
    var body: some Scene {
        MenuBarExtra("Granola", systemImage: "waveform") {
            Text("Granola MVP")
            Divider()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
    }
}
```

**Step 6: Generate project and build**

```bash
cd Granola && xcodegen generate
xcodebuild -project Granola.xcodeproj -scheme Granola -configuration Debug build
```

Expected: BUILD SUCCEEDED

**Step 7: Commit**

```bash
git init
echo ".DS_Store\n*.xcodeproj/xcuserdata/\n*.xcodeproj/project.xcworkspace/xcuserdata/\nDerivedData/\nbuild/\n.build/" > .gitignore
git add -A && git commit -m "chore: initial project setup with XcodeGen and GRDB"
```

---

## Task 2: Data Models

**Files:**
- Create: `Granola/Models/Meeting.swift`
- Create: `Granola/Models/TranscriptSegment.swift`
- Create: `Granola/Models/Note.swift`
- Create: `Granola/Models/Summary.swift`
- Create: `Granola/Models/ChatMessage.swift`
- Create: `GranolaTests/ModelsTests.swift`

**Step 1: Write tests for models**

```swift
// GranolaTests/ModelsTests.swift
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
```

**Step 2: Run tests to verify they fail**

```bash
xcodebuild test -project Granola.xcodeproj -scheme GranolaTests -configuration Debug
```

Expected: FAIL -- models don't exist yet.

**Step 3: Implement models**

```swift
// Granola/Models/Meeting.swift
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
```

```swift
// Granola/Models/TranscriptSegment.swift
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
```

```swift
// Granola/Models/Note.swift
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
```

```swift
// Granola/Models/Summary.swift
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

    // GRDB stores JSON arrays as TEXT
    enum Columns {
        static let keyPoints = Column(CodingKeys.keyPoints)
        static let actionItems = Column(CodingKeys.actionItems)
        static let decisions = Column(CodingKeys.decisions)
    }
}

extension MeetingSummary: FetchableRecord, PersistableRecord {
    static let databaseTableName = "summaries"
}
```

```swift
// Granola/Models/ChatMessage.swift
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
```

**Step 4: Run tests to verify they pass**

```bash
xcodebuild test -project Granola.xcodeproj -scheme GranolaTests -configuration Debug
```

Expected: PASS

**Step 5: Commit**

```bash
git add Granola/Models/ GranolaTests/ModelsTests.swift
git commit -m "feat: add data models with GRDB persistence"
```

---

## Task 3: Database Layer

**Files:**
- Create: `Granola/Database/Migrations.swift`
- Create: `Granola/Database/DatabaseManager.swift`
- Create: `Granola/Utilities/FileStorage.swift`
- Create: `GranolaTests/DatabaseManagerTests.swift`
- Create: `GranolaTests/FileStorageTests.swift`

**Step 1: Write tests**

```swift
// GranolaTests/DatabaseManagerTests.swift
import XCTest
import GRDB
@testable import Granola

final class DatabaseManagerTests: XCTestCase {

    var db: DatabaseManager!

    override func setUp() async throws {
        // In-memory database for tests
        db = try DatabaseManager(inMemory: true)
    }

    func testCreateAndFetchMeeting() async throws {
        let meeting = Meeting(
            id: UUID().uuidString,
            title: "Test Meeting",
            startedAt: Date(),
            endedAt: nil,
            status: .recording,
            audioPath: nil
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
```

```swift
// GranolaTests/FileStorageTests.swift
import XCTest
@testable import Granola

final class FileStorageTests: XCTestCase {

    var storage: FileStorage!

    override func setUp() {
        // Use temp directory for tests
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
```

**Step 2: Run tests -- expect failure**

```bash
xcodebuild test -project Granola.xcodeproj -scheme GranolaTests -configuration Debug
```

**Step 3: Implement DatabaseManager**

```swift
// Granola/Database/Migrations.swift
import GRDB

struct AppMigrations {
    static func register(_ migrator: inout DatabaseMigrator) {
        migrator.registerMigration("v1") { db in
            try db.create(table: "meetings") { t in
                t.primaryKey("id", .text)
                t.column("title", .text).notNull()
                t.column("startedAt", .datetime).notNull()
                t.column("endedAt", .datetime)
                t.column("status", .text).notNull().defaults(to: "recording")
                t.column("audioPath", .text)
                t.column("createdAt", .datetime).notNull()
            }

            try db.create(table: "transcriptSegments") { t in
                t.primaryKey("id", .text)
                t.column("meetingId", .text).notNull()
                    .references("meetings", onDelete: .cascade)
                t.column("text", .text).notNull()
                t.column("startTime", .double).notNull()
                t.column("endTime", .double).notNull()
                t.column("speaker", .text)
                t.column("channel", .integer).notNull()
                t.column("confidence", .double).notNull()
                t.column("isFinal", .boolean).notNull()
            }

            try db.create(table: "notes") { t in
                t.primaryKey("id", .text)
                t.column("meetingId", .text).notNull()
                    .references("meetings", onDelete: .cascade)
                t.column("content", .text).notNull().defaults(to: "")
                t.column("updatedAt", .datetime).notNull()
            }

            try db.create(table: "summaries") { t in
                t.primaryKey("id", .text)
                t.column("meetingId", .text).notNull()
                    .references("meetings", onDelete: .cascade)
                t.column("title", .text).notNull()
                t.column("summary", .text).notNull()
                t.column("keyPoints", .text).notNull()  // JSON
                t.column("actionItems", .text).notNull() // JSON
                t.column("decisions", .text).notNull()   // JSON
                t.column("provider", .text).notNull()
                t.column("createdAt", .datetime).notNull()
            }

            try db.create(table: "chatMessages") { t in
                t.primaryKey("id", .text)
                t.column("meetingId", .text).notNull()
                    .references("meetings", onDelete: .cascade)
                t.column("role", .text).notNull()
                t.column("content", .text).notNull()
                t.column("createdAt", .datetime).notNull()
            }
        }
    }
}
```

```swift
// Granola/Database/DatabaseManager.swift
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
            let url = FileStorage.defaultBaseURL
                .appendingPathComponent("db.sqlite")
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
            try Meeting
                .order(Column("startedAt").desc)
                .limit(limit)
                .fetchAll(db)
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
```

```swift
// Granola/Utilities/FileStorage.swift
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
```

**Step 4: Run tests**

```bash
xcodebuild test -project Granola.xcodeproj -scheme GranolaTests -configuration Debug
```

Expected: PASS

**Step 5: Commit**

```bash
git add Granola/Database/ Granola/Utilities/ GranolaTests/DatabaseManagerTests.swift GranolaTests/FileStorageTests.swift
git commit -m "feat: add database layer with migrations and file storage"
```

---

## Task 4: Audio Capture -- Microphone

**Files:**
- Create: `Granola/Services/Audio/MicrophoneCapture.swift`

**Step 1: Implement MicrophoneCapture**

```swift
// Granola/Services/Audio/MicrophoneCapture.swift
import AVFoundation
import Foundation

final class MicrophoneCapture {
    private let engine = AVAudioEngine()
    private var audioFile: AVAudioFile?
    private var bufferCallback: ((AVAudioPCMBuffer) -> Void)?

    var isRunning: Bool { engine.isRunning }

    /// Start capturing microphone audio.
    /// - Parameters:
    ///   - fileURL: Path to write audio file (CAF format)
    ///   - onBuffer: Called with each audio buffer for streaming
    func start(writingTo fileURL: URL?, onBuffer: @escaping (AVAudioPCMBuffer) -> Void) throws {
        bufferCallback = onBuffer

        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)

        // Write to file if path provided
        if let fileURL {
            audioFile = try AVAudioFile(
                forWriting: fileURL,
                settings: inputFormat.settings,
                commonFormat: inputFormat.commonFormat,
                interleaved: inputFormat.isInterleaved
            )
        }

        inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }
            try? self.audioFile?.write(from: buffer)
            self.bufferCallback?(buffer)
        }

        try engine.start()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        audioFile = nil
        bufferCallback = nil
    }
}
```

**Step 2: Manual test** -- Build the app, verify no compile errors. Microphone capture requires hardware, can't be unit-tested meaningfully.

```bash
xcodebuild -project Granola.xcodeproj -scheme Granola -configuration Debug build
```

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Granola/Services/Audio/MicrophoneCapture.swift
git commit -m "feat: add microphone capture via AVAudioEngine"
```

---

## Task 5: Audio Capture -- System Audio

**Files:**
- Create: `Granola/Services/Audio/SystemAudioCapture.swift`

**Step 1: Implement SystemAudioCapture**

```swift
// Granola/Services/Audio/SystemAudioCapture.swift
import ScreenCaptureKit
import AVFoundation
import Foundation

final class SystemAudioCapture: NSObject, SCStreamOutput {
    private var stream: SCStream?
    private var audioFile: AVAudioFile?
    private var bufferCallback: ((CMSampleBuffer) -> Void)?

    /// Start capturing system audio.
    /// - Parameters:
    ///   - excludeAppBundleID: Optional bundle ID to exclude (e.g., own app)
    ///   - onBuffer: Called with each audio sample buffer
    func start(
        writingTo fileURL: URL?,
        onBuffer: @escaping (CMSampleBuffer) -> Void
    ) async throws {
        bufferCallback = onBuffer

        let content = try await SCShareableContent.excludingDesktopWindows(
            false, onScreenWindowsOnly: false
        )

        let filter = SCContentFilter(
            desktopIndependentWindow: content.windows.first!
        )

        // We use display-level capture to get all system audio
        if let display = content.displays.first {
            let excludeFilter = SCContentFilter(
                display: display,
                excludingApplications: [],
                exceptingWindows: []
            )

            let config = SCStreamConfiguration()
            config.capturesAudio = true
            config.excludesCurrentProcessAudio = true
            config.sampleRate = 48000
            config.channelCount = 1

            // Don't capture video -- audio only
            config.width = 2
            config.height = 2
            config.minimumFrameInterval = CMTime(value: 1, timescale: 1)

            let stream = SCStream(
                filter: excludeFilter,
                configuration: config,
                delegate: nil
            )

            try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: .global())
            try await stream.startCapture()
            self.stream = stream
        }
    }

    func stop() async {
        try? await stream?.stopCapture()
        stream = nil
        bufferCallback = nil
    }

    // MARK: - SCStreamOutput

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        guard type == .audio else { return }
        bufferCallback?(sampleBuffer)
    }
}
```

**Step 2: Build to verify compilation**

```bash
xcodebuild -project Granola.xcodeproj -scheme Granola -configuration Debug build
```

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Granola/Services/Audio/SystemAudioCapture.swift
git commit -m "feat: add system audio capture via ScreenCaptureKit"
```

---

## Task 6: Audio Mixer (Dual-Channel)

**Files:**
- Create: `Granola/Services/Audio/AudioMixer.swift`

**Step 1: Implement AudioMixer**

This takes microphone PCM buffers and system audio CMSampleBuffers, combines them into a dual-channel (stereo) buffer for Deepgram, and writes the original to disk.

```swift
// Granola/Services/Audio/AudioMixer.swift
import AVFoundation
import CoreMedia
import Foundation

final class AudioMixer {
    // Output format: 16kHz stereo (ch0=mic, ch1=system) for Deepgram
    static let outputSampleRate: Double = 16000
    static let outputFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: outputSampleRate,
        channels: 2,
        interleaved: true
    )!

    private var micConverter: AVAudioConverter?
    private var sysConverter: AVAudioConverter?
    private var onMixedBuffer: ((Data) -> Void)?

    // Accumulate resampled buffers
    private var micBuffer16k = Data()
    private var sysBuffer16k = Data()
    private let lock = NSLock()

    func start(onMixedBuffer: @escaping (Data) -> Void) {
        self.onMixedBuffer = onMixedBuffer
    }

    /// Receive microphone PCM buffer, resample to 16kHz mono, accumulate.
    func receiveMicBuffer(_ buffer: AVAudioPCMBuffer) {
        guard let data = resample(buffer: buffer, to: Self.outputSampleRate) else { return }
        lock.lock()
        micBuffer16k.append(data)
        flushIfReady()
        lock.unlock()
    }

    /// Receive system audio CMSampleBuffer, convert and resample.
    func receiveSystemBuffer(_ sampleBuffer: CMSampleBuffer) {
        guard let pcmBuffer = sampleBuffer.toPCMBuffer() else { return }
        guard let data = resample(buffer: pcmBuffer, to: Self.outputSampleRate) else { return }
        lock.lock()
        sysBuffer16k.append(data)
        flushIfReady()
        lock.unlock()
    }

    /// When we have enough data from both channels, interleave and emit.
    private func flushIfReady() {
        let chunkSize = 3200 // 100ms at 16kHz, 16-bit = 3200 bytes
        while micBuffer16k.count >= chunkSize && sysBuffer16k.count >= chunkSize {
            let micChunk = micBuffer16k.prefix(chunkSize)
            let sysChunk = sysBuffer16k.prefix(chunkSize)
            micBuffer16k.removeFirst(chunkSize)
            sysBuffer16k.removeFirst(chunkSize)

            // Interleave: L(mic) R(sys) L(mic) R(sys) ...
            var interleaved = Data(capacity: chunkSize * 2)
            micChunk.withUnsafeBytes { micPtr in
                sysChunk.withUnsafeBytes { sysPtr in
                    let mic16 = micPtr.bindMemory(to: Int16.self)
                    let sys16 = sysPtr.bindMemory(to: Int16.self)
                    for i in 0..<mic16.count {
                        var m = mic16[i]
                        var s = sys16[i]
                        interleaved.append(Data(bytes: &m, count: 2))
                        interleaved.append(Data(bytes: &s, count: 2))
                    }
                }
            }
            onMixedBuffer?(interleaved)
        }
    }

    private func resample(buffer: AVAudioPCMBuffer, to targetRate: Double) -> Data? {
        guard let inputFormat = buffer.format as AVAudioFormat?,
              inputFormat.sampleRate != targetRate else {
            return buffer.toData()
        }
        let outputFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: targetRate,
            channels: 1,
            interleaved: true
        )!
        guard let converter = AVAudioConverter(from: inputFormat, to: outputFormat) else {
            return nil
        }
        let ratio = targetRate / inputFormat.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(buffer.frameLength) * ratio)
        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: outputFormat, frameCapacity: outputFrameCount
        ) else { return nil }

        var error: NSError?
        var consumed = false
        converter.convert(to: outputBuffer, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return buffer
        }
        return outputBuffer.toData()
    }

    func stop() {
        onMixedBuffer = nil
        lock.lock()
        micBuffer16k.removeAll()
        sysBuffer16k.removeAll()
        lock.unlock()
    }
}

// MARK: - Helpers

extension AVAudioPCMBuffer {
    func toData() -> Data? {
        guard let channelData = int16ChannelData else { return nil }
        return Data(bytes: channelData[0], count: Int(frameLength) * 2)
    }
}

extension CMSampleBuffer {
    func toPCMBuffer() -> AVAudioPCMBuffer? {
        guard let formatDesc = CMSampleBufferGetFormatDescription(self),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(formatDesc) else {
            return nil
        }
        guard let avFormat = AVAudioFormat(streamDescription: asbd) else { return nil }
        let frameCount = CMSampleBufferGetNumSamples(self)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: avFormat,
                                            frameCapacity: AVAudioFrameCount(frameCount)) else {
            return nil
        }
        buffer.frameLength = AVAudioFrameCount(frameCount)

        guard let blockBuffer = CMSampleBufferGetDataBuffer(self) else { return nil }
        var length = 0
        var dataPointer: UnsafeMutablePointer<Int8>?
        CMBlockBufferGetDataPointer(blockBuffer, atOffset: 0, lengthAtOffsetOut: nil,
                                    totalLengthOut: &length, dataPointerOut: &dataPointer)
        guard let dataPointer else { return nil }

        if let floatData = buffer.floatChannelData {
            memcpy(floatData[0], dataPointer, length)
        } else if let int16Data = buffer.int16ChannelData {
            memcpy(int16Data[0], dataPointer, length)
        }
        return buffer
    }
}
```

**Step 2: Build**

```bash
xcodebuild -project Granola.xcodeproj -scheme Granola -configuration Debug build
```

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Granola/Services/Audio/AudioMixer.swift
git commit -m "feat: add dual-channel audio mixer for mic + system audio"
```

---

## Task 7: Deepgram WebSocket Client

**Files:**
- Create: `Granola/Services/Transcription/DeepgramClient.swift`
- Create: `GranolaTests/DeepgramClientTests.swift`

**Step 1: Write tests for response parsing**

```swift
// GranolaTests/DeepgramClientTests.swift
import XCTest
@testable import Granola

final class DeepgramClientTests: XCTestCase {

    func testParseInterimResult() throws {
        let json = """
        {
            "type": "Results",
            "channel_index": [0, 2],
            "duration": 1.5,
            "start": 10.0,
            "is_final": false,
            "channel": {
                "alternatives": [{
                    "transcript": "hello world",
                    "confidence": 0.85,
                    "words": [
                        {"word": "hello", "start": 10.0, "end": 10.5, "confidence": 0.9, "speaker": 0},
                        {"word": "world", "start": 10.5, "end": 11.0, "confidence": 0.8, "speaker": 0}
                    ]
                }]
            }
        }
        """
        let result = try DeepgramClient.parseResponse(Data(json.utf8))
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.transcript, "hello world")
        XCTAssertEqual(result?.isFinal, false)
        XCTAssertEqual(result?.channel, 0)
        XCTAssertEqual(result?.speaker, "Speaker 0")
        XCTAssertEqual(result?.confidence, 0.85, accuracy: 0.01)
    }

    func testParseFinalResult() throws {
        let json = """
        {
            "type": "Results",
            "channel_index": [1, 2],
            "duration": 2.0,
            "start": 5.0,
            "is_final": true,
            "channel": {
                "alternatives": [{
                    "transcript": "the budget is 50k",
                    "confidence": 0.95,
                    "words": [
                        {"word": "the", "start": 5.0, "end": 5.2, "confidence": 0.9, "speaker": 1},
                        {"word": "budget", "start": 5.2, "end": 5.6, "confidence": 0.95, "speaker": 1},
                        {"word": "is", "start": 5.6, "end": 5.7, "confidence": 0.98, "speaker": 1},
                        {"word": "50k", "start": 5.7, "end": 6.0, "confidence": 0.92, "speaker": 1}
                    ]
                }]
            }
        }
        """
        let result = try DeepgramClient.parseResponse(Data(json.utf8))
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.isFinal, true)
        XCTAssertEqual(result?.channel, 1)
        XCTAssertEqual(result?.speaker, "Speaker 1")
    }

    func testParseEmptyTranscript() throws {
        let json = """
        {
            "type": "Results",
            "channel_index": [0, 2],
            "duration": 1.0,
            "start": 0.0,
            "is_final": false,
            "channel": {
                "alternatives": [{
                    "transcript": "",
                    "confidence": 0.0,
                    "words": []
                }]
            }
        }
        """
        let result = try DeepgramClient.parseResponse(Data(json.utf8))
        XCTAssertNil(result) // empty transcripts should be ignored
    }

    func testParseMetadataMessage() throws {
        let json = """
        {"type": "Metadata", "request_id": "abc-123"}
        """
        let result = try DeepgramClient.parseResponse(Data(json.utf8))
        XCTAssertNil(result) // metadata is not a transcript result
    }
}
```

**Step 2: Run tests -- expect failure**

```bash
xcodebuild test -project Granola.xcodeproj -scheme GranolaTests -configuration Debug
```

**Step 3: Implement DeepgramClient**

```swift
// Granola/Services/Transcription/DeepgramClient.swift
import Foundation

struct DeepgramResult {
    let transcript: String
    let startTime: Double
    let endTime: Double
    let channel: Int
    let speaker: String?
    let confidence: Double
    let isFinal: Bool
}

final class DeepgramClient {
    private var webSocket: URLSessionWebSocketTask?
    private let apiKey: String
    private var onResult: ((DeepgramResult) -> Void)?
    private var onError: ((Error) -> Void)?
    private var onConnectionChange: ((Bool) -> Void)?
    private var reconnectAttempts = 0
    private let maxReconnectAttempts = 10

    init(apiKey: String) {
        self.apiKey = apiKey
    }

    func connect(
        sampleRate: Int = 16000,
        channels: Int = 2,
        onResult: @escaping (DeepgramResult) -> Void,
        onError: @escaping (Error) -> Void,
        onConnectionChange: @escaping (Bool) -> Void
    ) {
        self.onResult = onResult
        self.onError = onError
        self.onConnectionChange = onConnectionChange

        let params = [
            "model=nova-2",
            "sample_rate=\(sampleRate)",
            "channels=\(channels)",
            "multichannel=true",
            "diarize=true",
            "punctuate=true",
            "interim_results=true",
            "encoding=linear16",
            "language=multi"
        ].joined(separator: "&")

        var request = URLRequest(
            url: URL(string: "wss://api.deepgram.com/v1/listen?\(params)")!
        )
        request.setValue("Token \(apiKey)", forHTTPHeaderField: "Authorization")

        let session = URLSession(configuration: .default)
        webSocket = session.webSocketTask(with: request)
        webSocket?.resume()
        reconnectAttempts = 0
        onConnectionChange(true)
        receiveMessages()
    }

    func sendAudio(_ data: Data) {
        webSocket?.send(.data(data)) { [weak self] error in
            if let error {
                self?.onError?(error)
            }
        }
    }

    func disconnect() {
        // Send close signal to Deepgram
        webSocket?.send(.data(Data())) { _ in }
        webSocket?.cancel(with: .normalClosure, reason: nil)
        webSocket = nil
        onConnectionChange?(false)
    }

    // MARK: - Message Handling

    private func receiveMessages() {
        webSocket?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    if let data = text.data(using: .utf8),
                       let parsed = try? Self.parseResponse(data) {
                        self.onResult?(parsed)
                    }
                case .data(let data):
                    if let parsed = try? Self.parseResponse(data) {
                        self.onResult?(parsed)
                    }
                @unknown default:
                    break
                }
                self.receiveMessages() // continue listening
            case .failure(let error):
                self.onError?(error)
                self.onConnectionChange?(false)
                self.attemptReconnect()
            }
        }
    }

    private func attemptReconnect() {
        guard reconnectAttempts < maxReconnectAttempts else { return }
        reconnectAttempts += 1
        let delay = min(pow(2.0, Double(reconnectAttempts)), 30.0)
        DispatchQueue.global().asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, let onResult = self.onResult,
                  let onError = self.onError,
                  let onChange = self.onConnectionChange else { return }
            self.connect(onResult: onResult, onError: onError, onConnectionChange: onChange)
        }
    }

    // MARK: - Response Parsing

    static func parseResponse(_ data: Data) throws -> DeepgramResult? {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String,
              type == "Results" else {
            return nil
        }

        guard let channel = json["channel"] as? [String: Any],
              let alternatives = channel["alternatives"] as? [[String: Any]],
              let first = alternatives.first,
              let transcript = first["transcript"] as? String,
              !transcript.isEmpty else {
            return nil
        }

        let channelIndex = json["channel_index"] as? [Int]
        let channelNum = channelIndex?.first ?? 0
        let confidence = first["confidence"] as? Double ?? 0.0
        let startTime = json["start"] as? Double ?? 0.0
        let duration = json["duration"] as? Double ?? 0.0
        let isFinal = json["is_final"] as? Bool ?? false

        // Get dominant speaker from words
        var speaker: String?
        if let words = first["words"] as? [[String: Any]] {
            let speakers = words.compactMap { $0["speaker"] as? Int }
            if let dominant = speakers.max(by: {
                speakers.filter { s in s == $0 }.count < speakers.filter { s in s == $1 }.count
            }) {
                speaker = "Speaker \(dominant)"
            }
        }

        return DeepgramResult(
            transcript: transcript,
            startTime: startTime,
            endTime: startTime + duration,
            channel: channelNum,
            speaker: speaker,
            confidence: confidence,
            isFinal: isFinal
        )
    }
}
```

**Step 4: Run tests**

```bash
xcodebuild test -project Granola.xcodeproj -scheme GranolaTests -configuration Debug
```

Expected: PASS

**Step 5: Commit**

```bash
git add Granola/Services/Transcription/ GranolaTests/DeepgramClientTests.swift
git commit -m "feat: add Deepgram WebSocket client with streaming transcription"
```

---

## Task 8: AI Provider Protocol + Implementations

**Files:**
- Create: `Granola/Services/AI/AIProvider.swift`
- Create: `Granola/Services/AI/PromptTemplates.swift`
- Create: `Granola/Services/AI/ClaudeProvider.swift`
- Create: `Granola/Services/AI/OpenAIProvider.swift`
- Create: `Granola/Services/AI/OllamaProvider.swift`
- Create: `GranolaTests/AIProviderTests.swift`

**Step 1: Write tests for prompt building and response parsing**

```swift
// GranolaTests/AIProviderTests.swift
import XCTest
@testable import Granola

final class AIProviderTests: XCTestCase {

    func testSummarizePromptConstruction() {
        let transcript = "Speaker 0: Hello\nSpeaker 1: Hi there"
        let notes = "- discussed project timeline"
        let prompt = PromptTemplates.summarize(transcript: transcript, notes: notes)

        XCTAssertTrue(prompt.contains(transcript))
        XCTAssertTrue(prompt.contains(notes))
        XCTAssertTrue(prompt.contains("JSON"))
    }

    func testChatPromptConstruction() {
        let context = MeetingContext(
            transcript: "Speaker 0: Budget is 50k",
            notes: "budget discussion",
            summary: "Discussed budget"
        )
        let prompt = PromptTemplates.chat(question: "What was the budget?", context: context)
        XCTAssertTrue(prompt.contains("50k"))
        XCTAssertTrue(prompt.contains("What was the budget?"))
    }

    func testParseSummaryJSON() throws {
        let json = """
        {
            "title": "Project Standup",
            "summary": "Discussed Q3 timeline and budget.",
            "keyPoints": ["Timeline is tight", "Budget approved"],
            "actionItems": [
                {"description": "Review PR", "assignee": "John", "deadline": "Friday"}
            ],
            "decisions": ["Go with option A"]
        }
        """
        let parsed = try PromptTemplates.parseSummaryResponse(json)
        XCTAssertEqual(parsed.title, "Project Standup")
        XCTAssertEqual(parsed.keyPoints.count, 2)
        XCTAssertEqual(parsed.actionItems.count, 1)
        XCTAssertEqual(parsed.actionItems[0].assignee, "John")
        XCTAssertEqual(parsed.decisions.count, 1)
    }

    func testParseSummaryFromMarkdownWrappedJSON() throws {
        let response = """
        Here is the summary:
        ```json
        {
            "title": "Test",
            "summary": "A test meeting.",
            "keyPoints": ["Point 1"],
            "actionItems": [],
            "decisions": []
        }
        ```
        """
        let parsed = try PromptTemplates.parseSummaryResponse(response)
        XCTAssertEqual(parsed.title, "Test")
    }
}
```

**Step 2: Run tests -- expect failure**

```bash
xcodebuild test -project Granola.xcodeproj -scheme GranolaTests -configuration Debug
```

**Step 3: Implement AIProvider protocol and PromptTemplates**

```swift
// Granola/Services/AI/AIProvider.swift
import Foundation

struct MeetingContext {
    let transcript: String
    let notes: String
    let summary: String
}

struct ParsedSummary {
    let title: String
    let summary: String
    let keyPoints: [String]
    let actionItems: [ActionItem]
    let decisions: [String]
}

protocol AIProvider {
    var name: String { get }
    func summarize(transcript: String, notes: String) async throws -> ParsedSummary
    func chat(message: String, context: MeetingContext) async throws -> AsyncStream<String>
    func isAvailable() async -> Bool
}
```

```swift
// Granola/Services/AI/PromptTemplates.swift
import Foundation

enum PromptTemplates {

    static func summarize(transcript: String, notes: String) -> String {
        """
        You are a meeting assistant. Analyze the meeting transcript and user's notes below.
        The user's notes represent what they found important -- prioritize these.

        ## Transcript
        \(transcript)

        ## User's Notes
        \(notes)

        ## Instructions
        Produce a JSON object with this exact structure:
        {
            "title": "short meeting title",
            "summary": "3-5 sentence summary",
            "keyPoints": ["point 1", "point 2"],
            "actionItems": [{"description": "task", "assignee": "person or null", "deadline": "date or null"}],
            "decisions": ["decision 1"]
        }

        Respond ONLY with the JSON object, no other text.
        """
    }

    static func chat(question: String, context: MeetingContext) -> String {
        """
        You are a meeting assistant. Answer questions about the meeting below.

        ## Meeting Summary
        \(context.summary)

        ## Full Transcript
        \(context.transcript)

        ## User's Notes
        \(context.notes)

        ## Question
        \(question)

        Answer concisely based on the meeting content.
        """
    }

    static func parseSummaryResponse(_ text: String) throws -> ParsedSummary {
        // Extract JSON from potential markdown code block
        let jsonString: String
        if let start = text.range(of: "```json"),
           let end = text.range(of: "```", range: start.upperBound..<text.endIndex) {
            jsonString = String(text[start.upperBound..<end.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else if let start = text.range(of: "{"),
                  let end = text.range(of: "}", options: .backwards) {
            jsonString = String(text[start.lowerBound...end.lowerBound])
        } else {
            jsonString = text
        }

        let data = jsonString.data(using: .utf8)!

        struct RawSummary: Codable {
            let title: String
            let summary: String
            let keyPoints: [String]
            let actionItems: [ActionItem]
            let decisions: [String]
        }

        let raw = try JSONDecoder().decode(RawSummary.self, from: data)
        return ParsedSummary(
            title: raw.title,
            summary: raw.summary,
            keyPoints: raw.keyPoints,
            actionItems: raw.actionItems,
            decisions: raw.decisions
        )
    }
}
```

**Step 4: Implement ClaudeProvider**

```swift
// Granola/Services/AI/ClaudeProvider.swift
import Foundation

final class ClaudeProvider: AIProvider {
    let name = "Claude"
    private let apiKey: String
    private let model: String

    init(apiKey: String, model: String = "claude-sonnet-4-6") {
        self.apiKey = apiKey
        self.model = model
    }

    func summarize(transcript: String, notes: String) async throws -> ParsedSummary {
        let prompt = PromptTemplates.summarize(transcript: transcript, notes: notes)
        let response = try await sendMessage(prompt)
        return try PromptTemplates.parseSummaryResponse(response)
    }

    func chat(message: String, context: MeetingContext) async throws -> AsyncStream<String> {
        let prompt = PromptTemplates.chat(question: message, context: context)
        return streamMessage(prompt)
    }

    func isAvailable() async -> Bool {
        !apiKey.isEmpty
    }

    // MARK: - API Calls

    private func sendMessage(_ content: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 4096,
            "messages": [["role": "user", "content": content]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let contentArray = json?["content"] as? [[String: Any]]
        return contentArray?.first?["text"] as? String ?? ""
    }

    private func streamMessage(_ content: String) -> AsyncStream<String> {
        AsyncStream { continuation in
            Task {
                var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
                request.httpMethod = "POST"
                request.setValue(self.apiKey, forHTTPHeaderField: "x-api-key")
                request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")

                let body: [String: Any] = [
                    "model": self.model,
                    "max_tokens": 4096,
                    "stream": true,
                    "messages": [["role": "user", "content": content]]
                ]
                request.httpBody = try? JSONSerialization.data(withJSONObject: body)

                guard let (bytes, _) = try? await URLSession.shared.bytes(for: request) else {
                    continuation.finish()
                    return
                }

                for try await line in bytes.lines {
                    if line.hasPrefix("data: "),
                       let data = line.dropFirst(6).data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       json["type"] as? String == "content_block_delta",
                       let delta = json["delta"] as? [String: Any],
                       let text = delta["text"] as? String {
                        continuation.yield(text)
                    }
                }
                continuation.finish()
            }
        }
    }
}
```

**Step 5: Implement OpenAIProvider**

```swift
// Granola/Services/AI/OpenAIProvider.swift
import Foundation

final class OpenAIProvider: AIProvider {
    let name = "OpenAI"
    private let apiKey: String
    private let model: String

    init(apiKey: String, model: String = "gpt-4o-mini") {
        self.apiKey = apiKey
        self.model = model
    }

    func summarize(transcript: String, notes: String) async throws -> ParsedSummary {
        let prompt = PromptTemplates.summarize(transcript: transcript, notes: notes)
        let response = try await sendMessage(prompt)
        return try PromptTemplates.parseSummaryResponse(response)
    }

    func chat(message: String, context: MeetingContext) async throws -> AsyncStream<String> {
        let prompt = PromptTemplates.chat(question: message, context: context)
        return streamMessage(prompt)
    }

    func isAvailable() async -> Bool {
        !apiKey.isEmpty
    }

    private func sendMessage(_ content: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "messages": [["role": "user", "content": content]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = json?["choices"] as? [[String: Any]]
        let message = choices?.first?["message"] as? [String: Any]
        return message?["content"] as? String ?? ""
    }

    private func streamMessage(_ content: String) -> AsyncStream<String> {
        AsyncStream { continuation in
            Task {
                var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
                request.httpMethod = "POST"
                request.setValue("Bearer \(self.apiKey)", forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")

                let body: [String: Any] = [
                    "model": self.model,
                    "stream": true,
                    "messages": [["role": "user", "content": content]]
                ]
                request.httpBody = try? JSONSerialization.data(withJSONObject: body)

                guard let (bytes, _) = try? await URLSession.shared.bytes(for: request) else {
                    continuation.finish()
                    return
                }

                for try await line in bytes.lines {
                    if line.hasPrefix("data: "), line != "data: [DONE]",
                       let data = line.dropFirst(6).data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let choices = json["choices"] as? [[String: Any]],
                       let delta = choices.first?["delta"] as? [String: Any],
                       let text = delta["content"] as? String {
                        continuation.yield(text)
                    }
                }
                continuation.finish()
            }
        }
    }
}
```

**Step 6: Implement OllamaProvider**

```swift
// Granola/Services/AI/OllamaProvider.swift
import Foundation

final class OllamaProvider: AIProvider {
    let name = "Ollama"
    private let model: String
    private let baseURL: String

    init(model: String = "llama3.2", baseURL: String = "http://localhost:11434") {
        self.model = model
        self.baseURL = baseURL
    }

    func summarize(transcript: String, notes: String) async throws -> ParsedSummary {
        let prompt = PromptTemplates.summarize(transcript: transcript, notes: notes)
        let response = try await sendMessage(prompt)
        return try PromptTemplates.parseSummaryResponse(response)
    }

    func chat(message: String, context: MeetingContext) async throws -> AsyncStream<String> {
        let prompt = PromptTemplates.chat(question: message, context: context)
        return streamMessage(prompt)
    }

    func isAvailable() async -> Bool {
        guard let url = URL(string: "\(baseURL)/api/tags") else { return false }
        guard let (_, response) = try? await URLSession.shared.data(from: url),
              let http = response as? HTTPURLResponse else { return false }
        return http.statusCode == 200
    }

    private func sendMessage(_ content: String) async throws -> String {
        var request = URLRequest(url: URL(string: "\(baseURL)/api/generate")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "prompt": content,
            "stream": false
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return json?["response"] as? String ?? ""
    }

    private func streamMessage(_ content: String) -> AsyncStream<String> {
        AsyncStream { continuation in
            Task {
                var request = URLRequest(url: URL(string: "\(self.baseURL)/api/generate")!)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")

                let body: [String: Any] = [
                    "model": self.model,
                    "prompt": content,
                    "stream": true
                ]
                request.httpBody = try? JSONSerialization.data(withJSONObject: body)

                guard let (bytes, _) = try? await URLSession.shared.bytes(for: request) else {
                    continuation.finish()
                    return
                }

                for try await line in bytes.lines {
                    if let data = line.data(using: .utf8),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let text = json["response"] as? String {
                        continuation.yield(text)
                    }
                }
                continuation.finish()
            }
        }
    }
}
```

**Step 7: Run tests**

```bash
xcodebuild test -project Granola.xcodeproj -scheme GranolaTests -configuration Debug
```

Expected: PASS

**Step 8: Commit**

```bash
git add Granola/Services/AI/ GranolaTests/AIProviderTests.swift
git commit -m "feat: add AI provider protocol with Claude, OpenAI, and Ollama implementations"
```

---

## Task 9: MeetingManager (Orchestrator)

**Files:**
- Create: `Granola/Services/MeetingManager.swift`
- Create: `Granola/App/AppState.swift`

**Step 1: Implement MeetingManager**

The central service that coordinates audio capture, transcription, and storage.

```swift
// Granola/Services/MeetingManager.swift
import Foundation
import Combine

@MainActor
final class MeetingManager: ObservableObject {
    @Published var currentMeeting: Meeting?
    @Published var segments: [TranscriptSegment] = []
    @Published var isRecording = false
    @Published var isConnected = false
    @Published var recordingDuration: TimeInterval = 0

    private let db: DatabaseManager
    private let fileStorage: FileStorage
    private let mic = MicrophoneCapture()
    private let systemAudio = SystemAudioCapture()
    private let mixer = AudioMixer()
    private var deepgram: DeepgramClient?
    private var timer: Timer?

    init(db: DatabaseManager, fileStorage: FileStorage = FileStorage()) {
        self.db = db
        self.fileStorage = fileStorage
    }

    func startRecording(deepgramApiKey: String) async throws {
        let meetingId = UUID().uuidString
        let meeting = Meeting(
            id: meetingId,
            title: "Meeting \(Date().formatted(date: .abbreviated, time: .shortened))",
            startedAt: Date(),
            endedAt: nil,
            status: .recording,
            audioPath: nil
        )
        try await db.saveMeeting(meeting)
        currentMeeting = meeting
        segments = []

        // Set up Deepgram
        deepgram = DeepgramClient(apiKey: deepgramApiKey)
        deepgram?.connect(
            onResult: { [weak self] result in
                Task { @MainActor in
                    self?.handleTranscriptResult(result, meetingId: meetingId)
                }
            },
            onError: { error in
                print("Deepgram error: \(error)")
            },
            onConnectionChange: { [weak self] connected in
                Task { @MainActor in
                    self?.isConnected = connected
                }
            }
        )

        // Set up audio mixer -> Deepgram
        mixer.start { [weak self] data in
            self?.deepgram?.sendAudio(data)
        }

        // Start microphone
        let audioPath = try fileStorage.audioFilePath(meetingId: meetingId)
        try mic.start(writingTo: audioPath) { [weak self] buffer in
            self?.mixer.receiveMicBuffer(buffer)
        }

        // Start system audio
        try await systemAudio.start(writingTo: nil) { [weak self] sampleBuffer in
            self?.mixer.receiveSystemBuffer(sampleBuffer)
        }

        isRecording = true

        // Start duration timer
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.recordingDuration += 1
            }
        }
    }

    func stopRecording() async throws {
        timer?.invalidate()
        timer = nil
        mic.stop()
        await systemAudio.stop()
        mixer.stop()
        deepgram?.disconnect()

        if var meeting = currentMeeting {
            meeting.endedAt = Date()
            meeting.status = .processing
            try await db.saveMeeting(meeting)
            currentMeeting = meeting
        }

        isRecording = false
        isConnected = false
    }

    func generateSummary(provider: AIProvider, notes: String) async throws -> MeetingSummary? {
        guard let meeting = currentMeeting else { return nil }

        let transcript = segments
            .filter { $0.isFinal }
            .map { "\($0.speaker ?? "Unknown"): \($0.text)" }
            .joined(separator: "\n")

        let parsed = try await provider.summarize(transcript: transcript, notes: notes)

        let summary = MeetingSummary(
            id: UUID().uuidString,
            meetingId: meeting.id,
            title: parsed.title,
            summary: parsed.summary,
            keyPoints: parsed.keyPoints,
            actionItems: parsed.actionItems,
            decisions: parsed.decisions,
            provider: provider.name
        )
        try await db.saveSummary(summary)

        // Update meeting status
        if var m = currentMeeting {
            m.status = .done
            m.title = parsed.title
            try await db.saveMeeting(m)
            currentMeeting = m
        }

        return summary
    }

    // MARK: - Private

    private func handleTranscriptResult(_ result: DeepgramResult, meetingId: String) {
        let segment = TranscriptSegment(
            id: UUID().uuidString,
            meetingId: meetingId,
            text: result.transcript,
            startTime: result.startTime,
            endTime: result.endTime,
            speaker: result.speaker,
            channel: result.channel,
            confidence: result.confidence,
            isFinal: result.isFinal
        )

        if result.isFinal {
            // Replace interim with final, add to list
            segments.removeAll { !$0.isFinal && $0.channel == result.channel }
            segments.append(segment)
            Task { try? await db.saveTranscriptSegment(segment) }
        } else {
            // Update interim display
            segments.removeAll { !$0.isFinal && $0.channel == result.channel }
            segments.append(segment)
        }
    }
}
```

```swift
// Granola/App/AppState.swift
import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    let db: DatabaseManager
    let fileStorage: FileStorage
    let meetingManager: MeetingManager

    @Published var selectedProvider: String = "claude"
    @Published var deepgramApiKey: String = ""
    @Published var claudeApiKey: String = ""
    @Published var openaiApiKey: String = ""

    @AppStorage("deepgramApiKey") private var storedDeepgramKey = ""
    @AppStorage("claudeApiKey") private var storedClaudeKey = ""
    @AppStorage("openaiApiKey") private var storedOpenAIKey = ""
    @AppStorage("selectedProvider") private var storedProvider = "claude"

    init() {
        let db = try! DatabaseManager()
        self.db = db
        self.fileStorage = FileStorage()
        self.meetingManager = MeetingManager(db: db)

        // Load stored values
        self.deepgramApiKey = storedDeepgramKey
        self.claudeApiKey = storedClaudeKey
        self.openaiApiKey = storedOpenAIKey
        self.selectedProvider = storedProvider
    }

    func saveSettings() {
        storedDeepgramKey = deepgramApiKey
        storedClaudeKey = claudeApiKey
        storedOpenAIKey = openaiApiKey
        storedProvider = selectedProvider
    }

    func currentAIProvider() -> AIProvider {
        switch selectedProvider {
        case "claude": return ClaudeProvider(apiKey: claudeApiKey)
        case "openai": return OpenAIProvider(apiKey: openaiApiKey)
        case "ollama": return OllamaProvider()
        default: return ClaudeProvider(apiKey: claudeApiKey)
        }
    }
}
```

**Step 2: Build**

```bash
xcodebuild -project Granola.xcodeproj -scheme Granola -configuration Debug build
```

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Granola/Services/MeetingManager.swift Granola/App/AppState.swift
git commit -m "feat: add MeetingManager orchestrator and AppState"
```

---

## Task 10: UI -- Menu Bar + Meeting Window

**Files:**
- Modify: `Granola/App/GranolaApp.swift`
- Create: `Granola/Views/MenuBarView.swift`
- Create: `Granola/Views/MeetingWindow.swift`
- Create: `Granola/Views/TranscriptView.swift`
- Create: `Granola/Views/NotesEditor.swift`

**Step 1: Update GranolaApp.swift**

```swift
// Granola/App/GranolaApp.swift
import SwiftUI

@main
struct GranolaApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("Granola", systemImage: "waveform") {
            MenuBarView()
                .environmentObject(appState)
        }

        Window("Meeting", id: "meeting") {
            MeetingWindow()
                .environmentObject(appState)
                .frame(minWidth: 800, minHeight: 500)
        }

        Window("Review", id: "review") {
            ReviewWindow()
                .environmentObject(appState)
                .frame(minWidth: 700, minHeight: 500)
        }

        Settings {
            SettingsView()
                .environmentObject(appState)
        }
    }
}
```

**Step 2: Create MenuBarView**

```swift
// Granola/Views/MenuBarView.swift
import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if appState.meetingManager.isRecording {
                HStack {
                    Circle()
                        .fill(.red)
                        .frame(width: 8, height: 8)
                    Text("Recording \(formattedDuration)")
                        .font(.headline)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)

                Button("Open Meeting Window") {
                    openWindow(id: "meeting")
                }

                Button("Stop Recording") {
                    Task {
                        try? await appState.meetingManager.stopRecording()
                        openWindow(id: "review")
                    }
                }
            } else {
                Button("Start Recording") {
                    Task {
                        try? await appState.meetingManager.startRecording(
                            deepgramApiKey: appState.deepgramApiKey
                        )
                        openWindow(id: "meeting")
                    }
                }
                .disabled(appState.deepgramApiKey.isEmpty)
                .keyboardShortcut("r", modifiers: [.command, .shift])
            }

            Divider()

            Text("Recent Meetings")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)

            RecentMeetingsList()

            Divider()

            SettingsLink {
                Text("Settings...")
            }

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .padding(.vertical, 4)
    }

    private var formattedDuration: String {
        let d = Int(appState.meetingManager.recordingDuration)
        return String(format: "%02d:%02d:%02d", d / 3600, (d % 3600) / 60, d % 60)
    }
}

struct RecentMeetingsList: View {
    @EnvironmentObject var appState: AppState
    @State private var meetings: [Meeting] = []

    var body: some View {
        ForEach(meetings.prefix(5)) { meeting in
            Button {
                // TODO: open review for this meeting
            } label: {
                VStack(alignment: .leading) {
                    Text(meeting.title)
                        .lineLimit(1)
                    Text(meeting.startedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .task {
            meetings = (try? await appState.db.fetchRecentMeetings()) ?? []
        }
    }
}
```

**Step 3: Create MeetingWindow**

```swift
// Granola/Views/MeetingWindow.swift
import SwiftUI

struct MeetingWindow: View {
    @EnvironmentObject var appState: AppState
    @State private var notesText = ""

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(appState.meetingManager.isRecording ? .red : .gray)
                        .frame(width: 10, height: 10)
                    Text(appState.meetingManager.isRecording ? "REC" : "STOPPED")
                        .font(.headline)
                    Text(formattedDuration)
                        .font(.system(.body, design: .monospaced))
                }

                Spacer()

                if appState.meetingManager.isRecording {
                    Button("Stop") {
                        Task {
                            try? await appState.meetingManager.stopRecording()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
            }
            .padding()
            .background(.bar)

            Divider()

            // Main content: transcript + notes
            HSplitView {
                TranscriptView(segments: appState.meetingManager.segments)
                    .frame(minWidth: 300)

                NotesEditor(text: $notesText)
                    .frame(minWidth: 300)
            }

            Divider()

            // Status bar
            HStack {
                Circle()
                    .fill(appState.meetingManager.isConnected ? .green : .orange)
                    .frame(width: 8, height: 8)
                Text(appState.meetingManager.isConnected ? "Connected" : "Connecting...")
                    .font(.caption)

                Spacer()

                let speakerCount = Set(
                    appState.meetingManager.segments.compactMap(\.speaker)
                ).count
                Text("Speakers: \(speakerCount)")
                    .font(.caption)
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
            .background(.bar)
        }
    }

    private var formattedDuration: String {
        let d = Int(appState.meetingManager.recordingDuration)
        return String(format: "%02d:%02d:%02d", d / 3600, (d % 3600) / 60, d % 60)
    }
}
```

**Step 4: Create TranscriptView**

```swift
// Granola/Views/TranscriptView.swift
import SwiftUI

struct TranscriptView: View {
    let segments: [TranscriptSegment]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(segments, id: \.id) { segment in
                        VStack(alignment: .leading, spacing: 2) {
                            if let speaker = segment.speaker {
                                Text(speaker)
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(
                                        segment.channel == 0 ? .blue : .green
                                    )
                            }
                            Text(segment.text)
                                .font(.body)
                                .opacity(segment.isFinal ? 1.0 : 0.5)
                                .italic(!segment.isFinal)
                        }
                        .id(segment.id)
                    }
                }
                .padding()
            }
            .onChange(of: segments.count) { _, _ in
                if let last = segments.last {
                    withAnimation {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }
}
```

**Step 5: Create NotesEditor**

```swift
// Granola/Views/NotesEditor.swift
import SwiftUI
import AppKit

struct NotesEditor: View {
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("My Notes")
                .font(.headline)
                .padding(.horizontal)
                .padding(.top, 12)
                .padding(.bottom, 8)

            NSTextViewWrapper(text: $text)
        }
    }
}

struct NSTextViewWrapper: NSViewRepresentable {
    @Binding var text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView

        textView.isRichText = false
        textView.font = NSFont.systemFont(ofSize: 14)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.allowsUndo = true
        textView.delegate = context.coordinator

        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        let textView = nsView.documentView as! NSTextView
        if textView.string != text {
            textView.string = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
        }
    }
}
```

**Step 6: Build**

```bash
xcodebuild -project Granola.xcodeproj -scheme Granola -configuration Debug build
```

Expected: BUILD SUCCEEDED

**Step 7: Commit**

```bash
git add Granola/App/GranolaApp.swift Granola/Views/MenuBarView.swift Granola/Views/MeetingWindow.swift Granola/Views/TranscriptView.swift Granola/Views/NotesEditor.swift
git commit -m "feat: add menu bar, meeting window with transcript and notes editor"
```

---

## Task 11: UI -- Review Window + Chat

**Files:**
- Create: `Granola/Views/ReviewWindow.swift`
- Create: `Granola/Views/SummaryView.swift`
- Create: `Granola/Views/ChatView.swift`

**Step 1: Create SummaryView**

```swift
// Granola/Views/SummaryView.swift
import SwiftUI

struct SummaryView: View {
    let summary: MeetingSummary

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(summary.title)
                    .font(.title2)
                    .fontWeight(.bold)

                Text(summary.summary)
                    .font(.body)

                if !summary.keyPoints.isEmpty {
                    Section("Key Points") {
                        ForEach(summary.keyPoints, id: \.self) { point in
                            HStack(alignment: .top) {
                                Text("--")
                                Text(point)
                            }
                        }
                    }
                }

                if !summary.actionItems.isEmpty {
                    Section("Action Items") {
                        ForEach(Array(summary.actionItems.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .top) {
                                Image(systemName: "square")
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading) {
                                    Text(item.description)
                                    if let assignee = item.assignee {
                                        Text(assignee)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                if !summary.decisions.isEmpty {
                    Section("Decisions") {
                        ForEach(summary.decisions, id: \.self) { decision in
                            HStack(alignment: .top) {
                                Text("--")
                                Text(decision)
                            }
                        }
                    }
                }
            }
            .padding()
        }
    }

    @ViewBuilder
    func Section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            content()
        }
    }
}
```

**Step 2: Create ChatView**

```swift
// Granola/Views/ChatView.swift
import SwiftUI

struct ChatView: View {
    @EnvironmentObject var appState: AppState
    let meetingId: String
    let transcript: String
    let notes: String
    let summaryText: String

    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var streamingResponse = ""
    @State private var isLoading = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(messages, id: \.id) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                        }
                        if !streamingResponse.isEmpty {
                            Text(streamingResponse)
                                .padding(10)
                                .background(.quaternary)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .id("streaming")
                        }
                    }
                    .padding()
                }
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            Divider()

            HStack {
                TextField("Ask about this meeting...", text: $input)
                    .textFieldStyle(.plain)
                    .onSubmit { sendMessage() }

                Button(action: sendMessage) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                }
                .disabled(input.isEmpty || isLoading)
                .buttonStyle(.plain)
            }
            .padding()
        }
        .task {
            messages = (try? await appState.db.fetchChatMessages(meetingId: meetingId)) ?? []
        }
    }

    private func sendMessage() {
        guard !input.isEmpty else { return }

        let userMsg = ChatMessage(
            id: UUID().uuidString, meetingId: meetingId,
            role: .user, content: input
        )
        messages.append(userMsg)
        Task { try? await appState.db.saveChatMessage(userMsg) }

        let question = input
        input = ""
        isLoading = true

        Task {
            let context = MeetingContext(
                transcript: transcript, notes: notes, summary: summaryText
            )
            let provider = appState.currentAIProvider()
            let stream = try await provider.chat(message: question, context: context)

            streamingResponse = ""
            for await chunk in stream {
                streamingResponse += chunk
            }

            let assistantMsg = ChatMessage(
                id: UUID().uuidString, meetingId: meetingId,
                role: .assistant, content: streamingResponse
            )
            messages.append(assistantMsg)
            try? await appState.db.saveChatMessage(assistantMsg)
            streamingResponse = ""
            isLoading = false
        }
    }
}

struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.role == .user { Spacer() }
            Text(message.content)
                .padding(10)
                .background(message.role == .user ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            if message.role == .assistant { Spacer() }
        }
    }
}
```

**Step 3: Create ReviewWindow**

```swift
// Granola/Views/ReviewWindow.swift
import SwiftUI

struct ReviewWindow: View {
    @EnvironmentObject var appState: AppState
    @State private var summary: MeetingSummary?
    @State private var notesText = ""
    @State private var selectedTab = 0
    @State private var isGenerating = false

    var body: some View {
        VStack(spacing: 0) {
            if let meeting = appState.meetingManager.currentMeeting {
                // Header
                HStack {
                    VStack(alignment: .leading) {
                        Text(summary?.title ?? meeting.title)
                            .font(.title2)
                            .fontWeight(.bold)
                        Text(meeting.startedAt.formatted(date: .long, time: .shortened))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()

                    if meeting.status == .processing && summary == nil {
                        Button("Generate Summary") {
                            generateSummary()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isGenerating)
                    }
                }
                .padding()
                .background(.bar)

                Divider()

                if isGenerating {
                    ProgressView("Generating summary...")
                        .padding()
                }

                // Summary
                if let summary {
                    SummaryView(summary: summary)
                        .frame(maxHeight: 300)
                    Divider()
                }

                // Tabs
                Picker("", selection: $selectedTab) {
                    Text("Transcript").tag(0)
                    Text("My Notes").tag(1)
                    Text("Chat").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                switch selectedTab {
                case 0:
                    TranscriptView(segments: appState.meetingManager.segments)
                case 1:
                    NotesEditor(text: $notesText)
                case 2:
                    let transcript = appState.meetingManager.segments
                        .filter(\.isFinal)
                        .map { "\($0.speaker ?? "Unknown"): \($0.text)" }
                        .joined(separator: "\n")
                    ChatView(
                        meetingId: meeting.id,
                        transcript: transcript,
                        notes: notesText,
                        summaryText: summary?.summary ?? ""
                    )
                default:
                    EmptyView()
                }
            } else {
                ContentUnavailableView(
                    "No Meeting Selected",
                    systemImage: "waveform.slash",
                    description: Text("Start a recording or select a past meeting.")
                )
            }
        }
    }

    private func generateSummary() {
        isGenerating = true
        Task {
            summary = try? await appState.meetingManager.generateSummary(
                provider: appState.currentAIProvider(),
                notes: notesText
            )
            isGenerating = false
        }
    }
}
```

**Step 4: Build**

```bash
xcodebuild -project Granola.xcodeproj -scheme Granola -configuration Debug build
```

Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add Granola/Views/ReviewWindow.swift Granola/Views/SummaryView.swift Granola/Views/ChatView.swift
git commit -m "feat: add review window with summary, transcript tabs, and AI chat"
```

---

## Task 12: Settings View

**Files:**
- Create: `Granola/Views/SettingsView.swift`

**Step 1: Create SettingsView**

```swift
// Granola/Views/SettingsView.swift
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section("Transcription") {
                SecureField("Deepgram API Key", text: $appState.deepgramApiKey)
                    .textFieldStyle(.roundedBorder)
            }

            Section("AI Provider") {
                Picker("Provider", selection: $appState.selectedProvider) {
                    Text("Claude").tag("claude")
                    Text("OpenAI").tag("openai")
                    Text("Ollama (local)").tag("ollama")
                }

                switch appState.selectedProvider {
                case "claude":
                    SecureField("Claude API Key", text: $appState.claudeApiKey)
                        .textFieldStyle(.roundedBorder)
                case "openai":
                    SecureField("OpenAI API Key", text: $appState.openaiApiKey)
                        .textFieldStyle(.roundedBorder)
                case "ollama":
                    Text("Make sure Ollama is running locally on port 11434.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                default:
                    EmptyView()
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 450)
        .padding()
        .onChange(of: appState.deepgramApiKey) { _, _ in appState.saveSettings() }
        .onChange(of: appState.claudeApiKey) { _, _ in appState.saveSettings() }
        .onChange(of: appState.openaiApiKey) { _, _ in appState.saveSettings() }
        .onChange(of: appState.selectedProvider) { _, _ in appState.saveSettings() }
    }
}
```

**Step 2: Build**

```bash
xcodebuild -project Granola.xcodeproj -scheme Granola -configuration Debug build
```

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Granola/Views/SettingsView.swift
git commit -m "feat: add settings view for API keys and provider selection"
```

---

## Task 13: Integration & Final Polish

**Step 1: Add global hotkey registration to AppState**

Add to `Granola/App/AppState.swift`:

```swift
import Carbon.HIToolbox

extension AppState {
    func registerGlobalHotkeys() {
        // Cmd+Shift+R to toggle recording
        NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return }
            if event.modifierFlags.contains([.command, .shift]) && event.keyCode == 15 { // R key
                Task { @MainActor in
                    if self.meetingManager.isRecording {
                        try? await self.meetingManager.stopRecording()
                    } else {
                        try? await self.meetingManager.startRecording(
                            deepgramApiKey: self.deepgramApiKey
                        )
                    }
                }
            }
        }
    }
}
```

Call `appState.registerGlobalHotkeys()` in `GranolaApp.init()`.

**Step 2: Build and run full app**

```bash
xcodebuild -project Granola.xcodeproj -scheme Granola -configuration Debug build
```

Expected: BUILD SUCCEEDED

**Step 3: Run all tests**

```bash
xcodebuild test -project Granola.xcodeproj -scheme GranolaTests -configuration Debug
```

Expected: All tests PASS

**Step 4: Final commit**

```bash
git add -A
git commit -m "feat: add global hotkeys and final integration"
```

---

## Summary of Tasks

| # | Task | Key Files | Estimated Steps |
|---|---|---|---|
| 1 | Project Setup | project.yml, GranolaApp.swift, Info.plist | 7 |
| 2 | Data Models | Models/*.swift, ModelsTests.swift | 5 |
| 3 | Database Layer | DatabaseManager.swift, Migrations.swift | 5 |
| 4 | Microphone Capture | MicrophoneCapture.swift | 3 |
| 5 | System Audio Capture | SystemAudioCapture.swift | 3 |
| 6 | Audio Mixer | AudioMixer.swift | 3 |
| 7 | Deepgram Client | DeepgramClient.swift, tests | 5 |
| 8 | AI Providers | AIProvider.swift, Claude/OpenAI/Ollama, tests | 8 |
| 9 | MeetingManager | MeetingManager.swift, AppState.swift | 3 |
| 10 | UI: Menu Bar + Meeting | MenuBarView, MeetingWindow, TranscriptView, NotesEditor | 7 |
| 11 | UI: Review + Chat | ReviewWindow, SummaryView, ChatView | 5 |
| 12 | Settings | SettingsView.swift | 3 |
| 13 | Integration | Global hotkeys, final build | 4 |

**Dependencies:** Tasks 1-3 are sequential. Tasks 4-8 can be parallelized after Task 3. Task 9 depends on 4-8. Tasks 10-12 depend on 9. Task 13 is last.
