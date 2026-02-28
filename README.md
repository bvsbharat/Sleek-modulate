# SleekVoice

SleekVoice is a native macOS application that transcribes what you say to text almost instantly, powered by **Modulate's Velma-2 STT Streaming API** for real-time cloud transcription.


## Modulate STT Integration

SleekVoice integrates with **Modulate's Velma-2 Speech-to-Text APIs** to provide industry-leading transcription capabilities.

### Available Models

Browse available models and their documentation. Each model has an overview, API documentation, and a quickstart guide. Released models are available to all users; preview models require an access grant.

| Model | Status | Documentation |
|---|---|---|
| **Velma-2 STT Batch** | released | [API Docs](https://modulate-developer-apis.com/api/velma-2-stt-batch) |
| **Velma-2 STT Batch - English Fast** | released | [API Docs](https://modulate-developer-apis.com/api/velma-2-stt-batch-english-vfast) |
| **Velma-2 STT Streaming** | released | [API Docs](https://modulate-developer-apis.com/api/velma-2-stt-streaming) |

### API Overview

| Feature | Description |
|---|---|
| **Endpoint** | `wss://modulate-developer-apis.com/api/velma-2-stt-streaming` |
| **Protocol** | WebSocket (binary audio frames in, JSON utterances out) |
| **Authentication** | API key via `api_key` query parameter |
| **Audio Formats** | AAC, AIFF, FLAC, MP3, MP4, MOV, OGG, Opus, WAV, WebM |

### Features Provided by Modulate API

- **Real-time Streaming Transcription** - Audio is streamed over WebSocket and utterances are returned as they complete
- **Automatic Language Detection** - Detects the spoken language per utterance, supports code-switching
- **Speaker Diarization** - Identifies different speakers with 1-indexed speaker IDs (`speaker_diarization=true`)
- **Emotion Detection** - Detects emotional tone per utterance (`emotion_signal=true`). Values include: Neutral, Calm, Happy, Frustrated, Angry, Sad, Surprised, Confident, and more
- **Accent Detection** - Identifies speaker accent per utterance (`accent_signal=true`). Values include: American, British, Australian, Indian, and more
- **PII/PHI Tagging** - Tags personally identifiable and health information in transcribed text (`pii_phi_tagging=true`)

### Connection Flow

```
1. Client connects to WebSocket with api_key
2. Client streams raw audio as binary frames (64KB chunks)
3. Server returns JSON messages with completed utterances
4. Client sends empty text frame ("") to signal end of audio
5. Server sends final "done" message with total duration
6. Connection closes
```

### Server Message Types

**Utterance** - A completed transcription segment:
```json
{
  "type": "utterance",
  "utterance": {
    "utterance_uuid": "a1b2c3d4-e5f6-7890-abcd-ef1234567890",
    "text": "Hello, how are you today?",
    "start_ms": 0,
    "duration_ms": 2500,
    "speaker": 1,
    "language": "en",
    "emotion": "Neutral",
    "accent": "American"
  }
}
```

**Done** - Transcription completed:
```json
{
  "type": "done",
  "duration_ms": 45000
}
```

**Error** - An error occurred:
```json
{
  "type": "error",
  "error": "Internal server error"
}
```

### Query Parameters

| Parameter | Type | Default | Description |
|---|---|---|---|
| `api_key` | string (UUID) | *required* | Your Modulate API key |
| `speaker_diarization` | boolean | `true` | Enable speaker identification |
| `emotion_signal` | boolean | `false` | Enable emotion detection |
| `accent_signal` | boolean | `false` | Enable accent detection |
| `pii_phi_tagging` | boolean | `false` | Enable PII/PHI tagging |

### Error Codes

| WebSocket Close Code | Meaning |
|---|---|
| `4001` | Invalid API key |
| `4003` | Access not enabled for your organization |
| `4029` | Rate limit exceeded (monthly hours or concurrent connections) |

### Implementation in SleekVoice

The integration lives in `SleekVoice/Services/CloudTranscription/ModulateTranscriptionService.swift` and follows this pattern:

```swift
// 1. Connect to WebSocket with API key
let wsURL = "wss://modulate-developer-apis.com/api/velma-2-stt-streaming?api_key=YOUR_KEY"

// 2. Send audio data in 64KB binary chunks
while offset < audioData.count {
    let chunk = audioData[offset..<min(offset + 65536, audioData.count)]
    try await wsTask.send(.data(Data(chunk)))
    offset += 65536
}

// 3. Signal end of audio
try await wsTask.send(.string(""))

// 4. Receive utterances until "done"
// Each message is JSON with type: "utterance", "error", or "done"
```

### Setup

1. Obtain an API key from [Modulate](https://modulate-developer-apis.com)
2. In SleekVoice, go to **Settings > AI Models > Cloud Transcription**
3. Enter your Modulate API key
4. Select Modulate as your transcription provider

## Features

- **Accurate Transcription**: Cloud-powered real-time transcription via Modulate's Velma-2 model, plus local AI models for offline use
- **Privacy Options**: Choose between cloud transcription (Modulate) or 100% offline local processing
- **Power Mode**: Intelligent app detection automatically applies pre-configured settings based on the active app/URL
- **Context Aware**: Smart AI that understands your screen content and adapts to the context
- **Global Shortcuts**: Configurable keyboard shortcuts for quick recording and push-to-talk
- **Personal Dictionary**: Train the AI with custom words, industry terms, and smart text replacements
- **Smart Modes**: Switch between AI-powered modes optimized for different writing styles
- **AI Assistant**: Built-in voice assistant for conversational AI interactions

## Build from Source

```bash
# Clone the repository
git clone https://github.com/bvsbharat/Sleek-modulate.git
cd Sleek-modulate

# Build and run (development)
make dev

# Build only (Debug)
make build

# Build for distribution (Release) and create DMG
make dmg

# Clean build artifacts
make clean
```

The Makefile manages the whisper.cpp framework dependency automatically.

## Requirements

- macOS 14.0 or later
- Xcode (latest recommended)

## Architecture

SleekVoice uses a SwiftUI + AppKit hybrid architecture with a protocol-driven transcription service layer:

- **Local**: whisper.cpp offline processing
- **Cloud**: Modulate Velma-2 STT (WebSocket streaming), Groq, Deepgram
- **Native**: macOS Speech Recognition API

```
Audio Input -> TranscriptionService (Local/Modulate/Cloud)
    -> AI Enhancement (Optional) -> Text Output (Clipboard/Direct Insertion)
```

## Dependencies

- [whisper.cpp](https://github.com/ggerganov/whisper.cpp) - Local transcription engine
- [Sparkle](https://github.com/sparkle-project/Sparkle) - Auto-updates
- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) - Global hotkeys
- [LaunchAtLogin](https://github.com/sindresorhus/LaunchAtLogin) - Launch at login
- [FluidAudio](https://github.com/FluidInference/FluidAudio) - Parakeet model support
- [SelectedTextKit](https://github.com/tisfeng/SelectedTextKit) - Selected text detection

## License

This project is licensed under the GNU General Public License v3.0 - see the [LICENSE](LICENSE) file for details.

---

Made with care by Bharat
