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
        }
        .padding(.vertical, 4)
    }

    private var formattedDuration: String {
        let d = Int(appState.meetingManager.recordingDuration)
        return String(format: "%02d:%02d:%02d", d / 3600, (d % 3600) / 60, d % 60)
    }
}

// MARK: - Recent meetings list shown in the menu bar dropdown

struct RecentMeetingsList: View {
    @EnvironmentObject var appState: AppState
    @State private var meetings: [Meeting] = []

    var body: some View {
        ForEach(meetings.prefix(5)) { meeting in
            Button {
                // Open review for this meeting (future)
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
