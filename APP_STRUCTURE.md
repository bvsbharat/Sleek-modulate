# sleekVoice App Structure

A comprehensive guide to the sleekVoice codebase for developers.

## Overview

sleekVoice is a native macOS voice-to-text application that transcribes speech almost instantly using local AI models (whisper.cpp) or cloud providers.

**Tech Stack:**
- SwiftUI + AppKit hybrid
- Swift 5.0
- macOS 14.0+
- SwiftData for persistence

**Codebase Size:** ~172 Swift files, ~30,686 lines of code

---

## Directory Structure

```
sleekVoice/
├── sleekVoice.swift                 # @main entry point - initializes all services
├── AppDelegate.swift              # App lifecycle, file open handling
├── Recorder.swift                 # AVAudioRecorder wrapper
├── HotkeyManager.swift            # Global keyboard shortcut handling
├── MenuBarManager.swift           # Menu bar presence control
├── WindowManager.swift            # Window lifecycle management
├── SoundManager.swift             # Audio feedback (start/stop sounds)
│
├── Models/                        # Data models and protocols
│   ├── Transcription.swift        # SwiftData model for transcriptions
│   ├── ChatMessage.swift          # SwiftData model for chat
│   ├── TranscriptionModel.swift   # Protocol for transcription models
│   ├── CustomPrompt.swift         # User-defined AI prompts
│   ├── PredefinedModels.swift     # Built-in model definitions
│   └── AIPrompts.swift            # AI prompt templates
│
├── Views/                         # 74 SwiftUI view files
│   ├── ContentView.swift          # Main NavigationSplitView
│   ├── MenuBarView.swift          # Menu bar dropdown UI
│   ├── Recorder/                  # Mini and notch recorder UIs
│   ├── Chat/                      # AI chat interface
│   ├── AI Models/                 # Model management views
│   ├── Settings/                  # Settings and configuration
│   ├── Dictionary/                # Word replacement feature
│   ├── Onboarding/                # First-run experience
│   └── Common/                    # Reusable components
│
├── Services/                      # 35+ business logic services
│   ├── TranscriptionService.swift # Protocol for transcription
│   ├── LocalTranscriptionService.swift    # whisper.cpp wrapper
│   ├── CloudTranscription/        # Cloud provider implementations
│   │   ├── GroqTranscriptionService.swift
│   │   ├── DeepgramTranscriptionService.swift
│   │   ├── ElevenLabsTranscriptionService.swift
│   │   ├── MistralTranscriptionService.swift
│   │   ├── GeminiTranscriptionService.swift
│   │   └── SonioxTranscriptionService.swift
│   ├── AIEnhancement/             # AI text enhancement
│   │   ├── AIEnhancementService.swift
│   │   ├── AIService.swift        # Multi-provider AI API
│   │   └── ReasoningConfig.swift
│   ├── AudioDeviceManager.swift   # Microphone enumeration
│   ├── AudioFileProcessor.swift   # Audio format conversion
│   └── WordReplacementService.swift
│
├── Whisper/                       # whisper.cpp C++ integration
│   ├── WhisperState.swift         # Central state machine
│   ├── LibWhisper.swift           # C++ bridge
│   ├── WhisperState+ModelManagement.swift
│   ├── WhisperState+UI.swift
│   ├── VADModelManager.swift      # Voice activity detection
│   └── WhisperTextFormatter.swift
│
├── PowerMode/                     # Context-aware automation
│   ├── PowerModeConfig.swift      # Config model + manager
│   ├── PowerModeSessionManager.swift
│   ├── ActiveWindowService.swift  # App detection
│   └── BrowserURLService.swift    # URL extraction
│
├── Notifications/                 # In-app notification system
├── AppIntents/                    # Siri Shortcuts support
│
└── Resources/
    ├── Sounds/                    # recstart.mp3, recstop.mp3, etc.
    └── models/                    # VAD model (Silero)
```

---

## Entry Points & Initialization

### sleekVoice.swift (Main Entry)
The `@main` struct that:
1. Creates SwiftData ModelContainer (Transcription, ChatMessage, ChatConversation)
2. Initializes core services as `@StateObject`:
   - `WhisperState` - Central transcription coordinator
   - `HotkeyManager` - Global keyboard shortcuts
   - `MenuBarManager` - Menu bar visibility
   - `AIEnhancementService` - AI text enhancement
   - `ActiveWindowService` - PowerMode detection
3. Decides between onboarding flow or main app
4. Sets up MenuBarExtra for menu bar icon

### AppDelegate.swift
Handles:
- `applicationDidFinishLaunching` - Sets activation policy
- `applicationShouldHandleReopen` - Handles dock icon clicks
- `application(open:)` - Audio file drop handling

### ContentView.swift
Main UI with `NavigationSplitView` containing 12 sections:
- Dashboard, Transcribe Audio, Chat, History
- AI Models, Enhancement, PowerMode
- Permissions, Audio Input, Dictionary
- Settings, License

---

## Core Managers

### WhisperState (Central State Machine)
**File:** `Whisper/WhisperState.swift`

The heart of the app. Manages recording state transitions:
```
.idle → .recording → .transcribing → .enhancing (optional) → .idle
```

Key responsibilities:
- Coordinates between Recorder and TranscriptionService
- Manages model loading/unloading
- Publishes state via `@Published` properties
- Integrates with AI enhancement

### HotkeyManager
**File:** `HotkeyManager.swift`

Global keyboard shortcut handling:
- 8 hotkey options: Right/Left Option, Control, Fn, Command, Shift, Custom
- Push-to-talk mode (hold to record)
- Double-tap detection for hands-free toggle
- Integrates with KeyboardShortcuts library

### MenuBarManager
**File:** `MenuBarManager.swift`

Controls app visibility:
- Toggle between menu-bar-only and windowed mode
- Updates NSApplication activation policy

### Recorder
**File:** `Recorder.swift`

AVAudioRecorder wrapper:
- 16 kHz, 16-bit PCM audio capture
- Audio meter data (average/peak power)
- Microphone device change detection

### SoundManager
**File:** `SoundManager.swift`

Audio feedback:
- Start/stop/cancel sounds
- Custom sound support
- Volume control

---

## Key Views

| View | Purpose |
|------|---------|
| `ContentView.swift` | Main navigation with sidebar |
| `MiniRecorderView.swift` | Floating pill-shaped recorder |
| `NotchRecorderView.swift` | Notch-aware recorder for MacBook Pro |
| `ChatView.swift` | AI chat interface |
| `ModelManagementView.swift` | Select transcription models |
| `EnhancementSettingsView.swift` | Configure AI enhancement |
| `PowerModeView.swift` | Manage context-aware presets |
| `TranscriptionHistoryView.swift` | Browse past transcriptions |
| `SettingsView.swift` | App configuration |
| `OnboardingView.swift` | First-run setup flow |
| `AudioTranscribeView.swift` | File drop zone for transcription |
| `DictionarySettingsView.swift` | Word replacement rules |

---

## Services Architecture

### Transcription Services

**Protocol:** `TranscriptionService`
```swift
protocol TranscriptionService {
    func transcribe(audioURL: URL, language: String?) async throws -> String
}
```

**Implementations:**

| Service | Description |
|---------|-------------|
| `LocalTranscriptionService` | whisper.cpp offline processing |
| `CloudTranscriptionService` | Routes to cloud providers |
| `NativeAppleTranscriptionService` | macOS Speech Recognition API |
| `ParakeetTranscriptionService` | FluidAudio-based model |

**Cloud Providers (8):**
- Groq, Deepgram, ElevenLabs, Mistral
- Gemini, Soniox, OpenAI-compatible, Custom

### AI Enhancement Services

**AIEnhancementService** (`Services/AIEnhancement/AIEnhancementService.swift`)
- Manages enhancement prompts and settings
- Coordinates context injection (clipboard, screenshot)
- Toggle enhancement on/off

**AIService** (`Services/AIEnhancement/AIService.swift`)
- Multi-provider AI API handling
- Supports 12 providers: OpenAI, Anthropic, Groq, Gemini, Mistral, Cerebras, OpenRouter, ElevenLabs, Deepgram, Soniox, Ollama, Custom
- Routes requests to selected provider

### Audio Services

| Service | Purpose |
|---------|---------|
| `Recorder` | Audio capture |
| `AudioFileProcessor` | Format conversion/validation |
| `AudioDeviceManager` | Microphone enumeration |
| `AudioFileTranscriptionService` | File-based transcription |

---

## Data Models

### SwiftData Models (Persistent)

**Transcription**
```swift
@Model final class Transcription {
    var id: UUID
    var text: String
    var enhancedText: String?
    var timestamp: Date
    var duration: TimeInterval
    var audioFileURL: String?
    var transcriptionModelName: String?
    var aiEnhancementModelName: String?
    var promptName: String?
    var powerModeName: String?
    // ...
}
```

**ChatMessage**
```swift
@Model final class ChatMessage {
    var id: UUID
    var role: MessageRole  // user, assistant, system
    var content: String
    var timestamp: Date
    var conversationId: UUID
    var contentType: ContentType  // text, image, audio
}
```

**ChatConversation**
```swift
@Model final class ChatConversation {
    var id: UUID
    var title: String
    var createdAt: Date
    var provider: AIProvider
    var modelId: String
}
```

### Configuration Models

**PowerModeConfig** - App-aware settings preset
```swift
struct PowerModeConfig: Codable, Identifiable {
    var name: String
    var emoji: String
    var appConfigs: [AppConfig]?     // Apps that trigger this mode
    var urlConfigs: [URLConfig]?     // URLs that trigger this mode
    var isAIEnhancementEnabled: Bool
    var selectedPrompt: String?
    var selectedTranscriptionModelName: String?
    // ...
}
```

**CustomPrompt** - User-defined AI prompts
```swift
struct CustomPrompt: Identifiable, Codable {
    let id: UUID
    let title: String
    let promptText: String
    var isActive: Bool
    let triggerWords: [String]
}
```

---

## Whisper.cpp Integration

### LibWhisper.swift (C++ Bridge)
- `WhisperContext` actor wrapping OpaquePointer to C++ context
- Thread-safe transcription via `fullTranscribe()`
- Configures VAD, language, temperature, CPU threads

### WhisperState.swift (State Machine)
Central coordinator with extensions:
- `WhisperState+ModelManagement.swift` - Model switching
- `WhisperState+LocalModelManager.swift` - Download management
- `WhisperState+UI.swift` - UI state updates
- `WhisperState+Parakeet.swift` - Parakeet handling

### Model Storage
- Local models: `~/Library/Application Support/com.prakashjoshipax.sleekVoice/WhisperModels/`
- VAD model: Bundled `ggml-silero-v5.1.2.bin`

---

## PowerMode System

Context-aware automation that auto-applies settings based on active app or URL.

### Components

| Component | Purpose |
|-----------|---------|
| `PowerModeManager` | CRUD for PowerMode configs (stored in UserDefaults) |
| `PowerModeSessionManager` | Captures/restores app state when switching modes |
| `ActiveWindowService` | Detects active app via Accessibility API |
| `BrowserURLService` | Extracts URL from browser (AppleScript) |

### Flow
1. User switches to app (e.g., Mail)
2. `ActiveWindowService` detects bundle ID
3. `PowerModeManager` finds matching config
4. `PowerModeSessionManager` saves current state, applies config
5. User records with PowerMode settings
6. On app switch, original settings restored

---

## Data Flow

### Recording → Transcription → Enhancement
```
User presses hotkey
    ↓
HotkeyManager notifies WhisperState
    ↓
WhisperState starts Recorder (AVAudioRecorder)
    ↓
User releases hotkey
    ↓
Audio saved to temp file
    ↓
TranscriptionService.transcribe()
    ├─ LocalTranscriptionService (whisper.cpp)
    ├─ CloudTranscriptionService (API call)
    └─ NativeAppleTranscriptionService
    ↓
Text filtered (TranscriptionOutputFilter)
    ↓
Word replacements applied (WordReplacementService)
    ↓
If enhancement enabled:
    ├─ Gather context (clipboard, screenshot)
    ├─ AIService sends to selected AI provider
    └─ Enhanced text returned
    ↓
Transcription saved to SwiftData
    ↓
Text copied/inserted
```

### PowerMode Detection
```
App comes to foreground
    ↓
ActiveWindowService detects bundle ID
    ↓
PowerModeManager.getConfigurationForApp()
    ↓
If config found:
    PowerModeSessionManager.startSession()
    ↓
    Save current state → Apply config settings
    ↓
When app changes:
    PowerModeSessionManager.endSession()
    ↓
    Restore original settings
```

---

## Data Persistence

### SwiftData
Location: `~/Library/Application Support/com.prakashjoshipax.sleekVoice/default.store`

Models: Transcription, ChatMessage, ChatConversation

Fallback mechanism: Persistent → In-Memory → Minimal → Dummy container

### UserDefaults
- Recording/transcription settings
- UI preferences
- API keys (obfuscated)
- PowerMode configs (JSON)
- Custom prompts (JSON)

### File System
- Audio recordings: `~/Library/Application Support/com.prakashjoshipax.sleekVoice/Recordings/`
- Whisper models: `~/Library/Application Support/com.prakashjoshipax.sleekVoice/WhisperModels/`
- Custom sounds: `~/Library/Application Support/com.prakashjoshipax.sleekVoice/CustomSounds/`

---

## Key Dependencies

| Dependency | Purpose |
|------------|---------|
| whisper.cpp | Core transcription engine (C++ framework) |
| Sparkle | Auto-update mechanism |
| KeyboardShortcuts | Global hotkey handling |
| LaunchAtLogin | Launch at login functionality |
| FluidAudio | Parakeet model support |
| SelectedTextKit | Get selected text from other apps |
| MediaRemoteAdapter | Media playback control during recording |

---

## Getting Started for Developers

1. **Build the project:**
   ```bash
   make all  # Builds whisper.cpp and sleekVoice
   ```

2. **Run for development:**
   ```bash
   make dev  # Build and run
   ```

3. **Key files to understand first:**
   - `sleekVoice.swift` - How the app initializes
   - `WhisperState.swift` - Core state management
   - `ContentView.swift` - Main UI structure
   - `TranscriptionService.swift` - Transcription protocol

4. **Adding a new transcription provider:**
   - Implement `TranscriptionService` protocol
   - Add to `CloudTranscriptionService` router
   - Create UI in `AI Models/` views

5. **Adding a new AI enhancement provider:**
   - Add case to `AIProvider` enum
   - Implement in `AIService.swift`
   - Add UI in `EnhancementSettingsView`
