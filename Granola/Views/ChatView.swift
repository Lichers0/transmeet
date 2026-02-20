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

// MARK: - Chat message bubble with role-based styling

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
