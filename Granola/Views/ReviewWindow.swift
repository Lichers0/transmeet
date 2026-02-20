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
                // Header with meeting title and generate button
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

                if let summary {
                    SummaryView(summary: summary)
                        .frame(maxHeight: 300)
                    Divider()
                }

                // Tab picker for transcript, notes, and chat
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
