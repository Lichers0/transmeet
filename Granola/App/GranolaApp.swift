import SwiftUI

@main
struct GranolaApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("Granola", systemImage: "waveform") {
            MenuBarView()
                .environmentObject(appState)
                .onAppear {
                    appState.registerGlobalHotkeys()
                }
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
