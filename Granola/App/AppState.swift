import AppKit
import Foundation
import SwiftUI

// Global application state that holds references to the database, file storage,
// meeting manager, and user-configurable API keys / provider selection.
// Persists settings via @AppStorage (UserDefaults).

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

        // Load persisted settings
        self.deepgramApiKey = storedDeepgramKey
        self.claudeApiKey = storedClaudeKey
        self.openaiApiKey = storedOpenAIKey
        self.selectedProvider = storedProvider
    }

    // Persist current settings to UserDefaults
    func saveSettings() {
        storedDeepgramKey = deepgramApiKey
        storedClaudeKey = claudeApiKey
        storedOpenAIKey = openaiApiKey
        storedProvider = selectedProvider
    }

    // Return the AI provider matching the current selection
    func currentAIProvider() -> AIProvider {
        switch selectedProvider {
        case "claude": return ClaudeProvider(apiKey: claudeApiKey)
        case "openai": return OpenAIProvider(apiKey: openaiApiKey)
        case "ollama": return OllamaProvider()
        default: return ClaudeProvider(apiKey: claudeApiKey)
        }
    }

    // Register global hotkeys for the app (Cmd+Shift+R toggles recording)
    func registerGlobalHotkeys() {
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
