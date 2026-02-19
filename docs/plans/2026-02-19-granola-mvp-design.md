# Granola MVP -- Design Document

## Overview

Native macOS application for AI-powered meeting notes. Records audio during meetings, transcribes in real-time with speaker diarization, provides a notepad for manual notes, and generates AI summaries with action items after the meeting.

## Key Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Platform | macOS native (Swift + SwiftUI) | System audio capture requires deep macOS integration (ScreenCaptureKit) |
| System audio | ScreenCaptureKit (macOS 13+) | Official Apple API, no third-party drivers, per-app filtering |
| Microphone | AVAudioEngine | Real-time buffer access for streaming transcription |
| Stream combination | Dual-channel stereo (L=mic, R=system) | Best diarization accuracy, single WebSocket, single billing |
| Transcription | Deepgram (streaming, WebSocket) | Multichannel streaming diarization, low latency (~300ms), Russian language support |
| AI providers | Hybrid: Claude + OpenAI + Ollama | Single protocol, user picks provider; Claude default for summarization |
| Storage | SQLite (GRDB.swift) + local files | Privacy, simplicity, no server needed |
| Rich text editor | NSTextView via NSViewRepresentable | SwiftUI TextEditor too limited for rich text |

## MVP Features

1. **Audio capture** -- microphone + system audio simultaneously
2. **Streaming transcription** -- live text with speaker diarization
3. **Notes editor** -- user writes notes during meeting
4. **AI post-processing** -- summary, action items, decisions, key points
5. **AI chat** -- ask questions about the transcript after meeting

## Architecture

```
+-------------------------------------+
|          UI Layer (SwiftUI)         |
|  Menu Bar - Meeting View - Notes    |
|       Editor - Chat View            |
+-------------------------------------+
|          Service Layer              |
|  AudioCapture - Transcription -     |
|  AIProvider - MeetingManager        |
+-------------------------------------+
|          Data Layer                 |
|  SQLite (GRDB) - FileStorage        |
+-------------------------------------+
```

## Audio Module

### System Audio (ScreenCaptureKit)

- `SCShareableContent` to enumerate running applications
- `SCStreamConfiguration` with `capturesAudio = true`, `excludesCurrentProcessAudio = true`
- Filter by specific app (Zoom, Meet, Teams) or capture all system audio
- Requires Screen Recording permission in System Settings

### Microphone (AVAudioEngine)

- `AVAudioEngine.inputNode` for default microphone capture
- Requires Microphone Access permission

### Stream Pipeline

```
Microphone ----> AVAudioEngine ---+
                                  +--> Mixer --> Transcription API (WebSocket)
System Audio --> SCStream --------+         |
                                            v
                                       Audio Files (disk)
```

- Dual-channel: channel 0 = microphone, channel 1 = system audio
- 16kHz mono PCM for transcription, original quality for archive
- Audio always written to disk regardless of WebSocket state

### Connection Resilience

1. Audio always writes to disk independently
2. WebSocket auto-reconnect with exponential backoff (1s, 2s, 4s...)
3. Missed audio chunks re-sent after reconnect
4. Fallback to batch mode after 30s of failed reconnects
5. UI shows connection status indicator

## Transcription Module

### Deepgram Streaming

- WebSocket connection with dual-channel audio
- Two result types: interim (preliminary) and final (immutable)
- Interim results shown in UI (gray, italic), replaced by final

### Data Model

```swift
struct TranscriptSegment {
    let id: UUID
    let text: String
    let startTime: TimeInterval
    let endTime: TimeInterval
    let channel: Int          // 0 = mic, 1 = system
    let speaker: String?      // from diarization
    let isFinal: Bool
    let confidence: Float
}
```

## AI Provider Module

### Protocol

```swift
protocol AIProvider {
    var name: String { get }
    var maxContextTokens: Int { get }

    func summarize(transcript: String, notes: String) async throws -> MeetingSummary
    func chat(message: String, context: MeetingContext) async throws -> AsyncStream<String>
    func isAvailable() async -> Bool
}
```

Three implementations: `ClaudeProvider`, `OpenAIProvider`, `OllamaProvider`.

### Provider Characteristics

| Provider | Strength | Context | Cost |
|---|---|---|---|
| Claude | Best summarization, 200K context | Full multi-hour meetings | Medium |
| OpenAI GPT-4o-mini | Fast, cheap for routine tasks | 128K context | Low |
| Ollama (local) | Free, private, offline | Depends on model | Free |

Default: Claude for summarization, Ollama as offline fallback.

### AI Output

```swift
struct MeetingSummary {
    let title: String
    let summary: String            // 3-5 sentences
    let keyPoints: [String]
    let actionItems: [ActionItem]
    let decisions: [String]
}

struct ActionItem {
    let description: String
    let assignee: String?          // from diarization
    let deadline: String?          // if mentioned
}
```

User notes take priority -- AI uses transcript for context but structures around what the user deemed important.

### AI Chat

- Full transcript + notes + summary sent as context
- Streaming response (token-by-token)
- Chat history saved in SQLite per meeting
- No RAG/embeddings needed -- 1h meeting is ~15-30K tokens, fits any provider

## Data Layer

### SQLite Schema (GRDB.swift)

```sql
meetings
  id              TEXT PRIMARY KEY
  title           TEXT
  started_at      DATETIME
  ended_at        DATETIME
  status          TEXT (recording / processing / done)
  audio_path      TEXT
  created_at      DATETIME

transcript_segments
  id              TEXT PRIMARY KEY
  meeting_id      TEXT FK -> meetings
  text            TEXT
  start_time      REAL
  end_time        REAL
  speaker         TEXT
  channel         INTEGER (0=mic, 1=system)
  confidence      REAL
  is_final        BOOLEAN

notes
  id              TEXT PRIMARY KEY
  meeting_id      TEXT FK -> meetings
  content         TEXT (rich text as JSON)
  updated_at      DATETIME

summaries
  id              TEXT PRIMARY KEY
  meeting_id      TEXT FK -> meetings
  title           TEXT
  summary         TEXT
  key_points      TEXT (JSON array)
  action_items    TEXT (JSON array)
  decisions       TEXT (JSON array)
  provider        TEXT (claude / openai / ollama)
  created_at      DATETIME

chat_messages
  id              TEXT PRIMARY KEY
  meeting_id      TEXT FK -> meetings
  role            TEXT (user / assistant)
  content         TEXT
  created_at      DATETIME
```

### File Storage

```
~/Library/Application Support/Granola/
  db.sqlite
  audio/
    {meeting_id}.caf          // original, dual-channel
    {meeting_id}_16k.wav      // downsampled for transcription
  exports/                     // future exports
```

### Meeting Lifecycle

```
[Idle] --> Start Recording --> [Recording]
                                   |
                          audio writes to disk
                          streaming transcription
                          user writes notes
                                   |
                             Stop Recording
                                   |
                             [Processing]
                                   |
                          AI generates summary
                                   |
                                [Done]
                                   |
                          chat, edit notes
```

## UI

### Screens

**1. Menu Bar (MenuBarExtra)**

- Start/stop recording
- List of recent meetings
- Settings
- Global hotkey: Cmd+Shift+R (start/stop), Cmd+Shift+G (open window)

**2. Meeting Window (during recording)**

Split view:
- Left panel: live streaming transcript (read-only, auto-scroll, interim results in gray)
- Right panel: notes editor (NSTextView, rich text)
- Top bar: recording indicator, timer, pause/stop buttons
- Status bar: connection status, detected speakers count

**3. Meeting Review (after meeting)**

- AI-generated summary at top (title, summary, action items, decisions)
- Tabbed content below: Transcript | My Notes | Chat
- Chat input field at bottom for questions about the meeting

### Technical Details

- `MenuBarExtra` for menu bar (SwiftUI, macOS 13+)
- `Window` / `WindowGroup` for windows (no AppDelegate needed)
- `NSViewRepresentable` wrapping `NSTextView` for notes editor
- `ScrollView` + `LazyVStack` for transcript display

## Future Features (post-MVP)

- Calendar integration (EventKit)
- Note templates for different meeting types
- Export/sharing (Slack, Notion, email)
- iCloud sync
