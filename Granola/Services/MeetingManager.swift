import Foundation
import Combine

// Central orchestrator that coordinates audio capture, transcription, and storage.
// Bridges MicrophoneCapture, SystemAudioCapture, AudioMixer, and DeepgramClient
// into a single recording session tied to a Meeting model.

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

    // MARK: - Start a new recording session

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

        // Set up Deepgram streaming transcription
        let client = DeepgramClient(apiKey: deepgramApiKey)
        deepgram = client

        client.connect(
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

        // Route mixed audio into Deepgram
        let localMixer = mixer
        let localDeepgram = client
        localMixer.start { data in
            localDeepgram.sendAudio(data)
        }

        // Start microphone capture with file recording
        let audioPath = try fileStorage.audioFilePath(meetingId: meetingId)
        try mic.start(writingTo: audioPath) { buffer in
            localMixer.receiveMicBuffer(buffer)
        }

        // Start system audio capture (no file output, audio-only)
        try await systemAudio.start(writingTo: nil) { sampleBuffer in
            localMixer.receiveSystemBuffer(sampleBuffer)
        }

        isRecording = true

        // Update duration every second
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.recordingDuration += 1
            }
        }
    }

    // MARK: - Stop the current recording session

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

    // MARK: - Generate an AI summary for the current meeting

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
            // Replace interim segments for this channel with the final version
            segments.removeAll { !$0.isFinal && $0.channel == result.channel }
            segments.append(segment)
            Task { try? await db.saveTranscriptSegment(segment) }
        } else {
            // Replace previous interim segment for this channel
            segments.removeAll { !$0.isFinal && $0.channel == result.channel }
            segments.append(segment)
        }
    }
}
