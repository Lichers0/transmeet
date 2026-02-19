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
