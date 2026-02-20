import SwiftUI

struct MeetingWindow: View {
    @EnvironmentObject var appState: AppState
    @State private var notesText = ""

    var body: some View {
        VStack(spacing: 0) {
            // Top bar with recording status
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

            // Main content: transcript on the left, notes on the right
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
