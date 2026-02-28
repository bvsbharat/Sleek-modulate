# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build Commands

```bash
# First-time setup and build (builds whisper.cpp dependency automatically)
make all

# Development workflow - build and run
make dev

# Build only (Debug)
make build

# Build for distribution (Release)
make build-release

# Create DMG installer
make dmg

# Run the built app
make run

# Clean build artifacts and dependencies
make clean

# Check prerequisites (git, xcodebuild, swift)
make check
```

The Makefile manages the whisper.cpp framework dependency automatically in `~/sleekVoice-Dependencies`.

## Running Tests

```bash
xcodebuild -project sleekVoice.xcodeproj -scheme sleekVoice -configuration Debug test
```

## Architecture Overview

sleekVoice is a native macOS voice-to-text application built with SwiftUI + AppKit hybrid architecture.

### Core State Management

**WhisperState** (`sleekVoice/Whisper/WhisperState.swift`) is the central coordinator managing the recording/transcription state machine. It uses a `RecordingState` enum for state transitions:
- `.idle` → `.recording` → `.transcribing` → (optional) `.enhancing` → `.idle`

Services are initialized in `sleekVoice.swift` (App entry point) and passed via `@StateObject` and `.environmentObject()` to the view hierarchy.

### Service Architecture

Protocol-driven design with `TranscriptionService` protocol allowing pluggable implementations:

- **Local**: `LocalTranscriptionService` - whisper.cpp offline processing
- **Cloud**: Multiple providers in `Services/CloudTranscription/` - Groq, Deepgram, etc.
- **Native**: `NativeAppleTranscriptionService` - macOS Speech Recognition API
- **Parakeet**: `ParakeetTranscriptionService` - FluidAudio-based model

### Data Flow

```
User Input (Hotkey/UI) → WhisperState → Recorder (Audio Capture)
    → TranscriptionService (Local/Cloud/Native)
    → AIEnhancementService (Optional) → TextInsertionFormatter
    → Output (Clipboard/Direct Insertion) → SwiftData Storage
```

### Key Directories

- `Models/` - Data models including SwiftData entities (`Transcription`, `ChatMessage`)
- `Services/` - Business logic, transcription providers, AI enhancement
- `Views/` - SwiftUI views organized by feature (Settings, Recorder, Chat, etc.)
- `Whisper/` - whisper.cpp integration and model management
- `PowerMode/` - App-aware settings with active window/URL detection

### SwiftData Storage

Uses fallback mechanism for robustness: Persistent → In-Memory → Minimal → Dummy container. Main models: `Transcription`, `ChatMessage`, `ChatConversation`.

### Inter-component Communication

Views communicate via `NotificationCenter` for navigation and cross-window events.

## Key Dependencies

- **whisper.cpp** - Core transcription engine (built via Makefile)
- **Sparkle** - Auto-updates
- **KeyboardShortcuts** - Global hotkeys (sindresorhus)
- **LaunchAtLogin** - Launch at login (sindresorhus)
- **FluidAudio** - Parakeet model support
- **SelectedTextKit** - Get selected text from other apps

## Platform Requirements

- macOS 14.0+
- Swift 5.0+
- Xcode (latest recommended)
