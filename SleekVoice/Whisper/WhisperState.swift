import Foundation
import SwiftUI
import AVFoundation
import SwiftData
import AppKit
import KeyboardShortcuts
import os
import Combine

// MARK: - Recording State Machine
enum RecordingState: Equatable {
    case idle
    case recording
    case transcribing
    case enhancing
    case busy
}

@MainActor
class WhisperState: NSObject, ObservableObject {
    @Published var recordingState: RecordingState = .idle
    @Published var isModelLoaded = false
    @Published var loadedLocalModel: WhisperModel?
    @Published var currentTranscriptionModel: (any TranscriptionModel)?
    @Published var isModelLoading = false
    @Published var availableModels: [WhisperModel] = []
    @Published var allAvailableModels: [any TranscriptionModel] = PredefinedModels.models
    @Published var clipboardMessage = ""
    @Published var miniRecorderError: String?
    @Published var shouldCancelRecording = false

    // Realtime transcription mode
    @Published var isRealtimeModeActive = false
    @Published var realtimeAudioMeter = AudioMeter(averagePower: 0, peakPower: 0)
    private lazy var realtimeCoordinator = RealtimeTranscriptionCoordinator()
    private var realtimeMeterCancellable: AnyCancellable?


    @Published var recorderType: String = UserDefaults.standard.string(forKey: "RecorderType") ?? "mini" {
        didSet {
            if isMiniRecorderVisible {
                if oldValue == "notch" {
                    notchWindowManager?.hide()
                    notchWindowManager = nil
                } else {
                    miniWindowManager?.hide()
                    miniWindowManager = nil
                }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 50_000_000)
                    showRecorderPanel()
                }
            }
            UserDefaults.standard.set(recorderType, forKey: "RecorderType")
        }
    }
    
    @Published var isMiniRecorderVisible = false {
        didSet {
            if isMiniRecorderVisible {
                showRecorderPanel()
            } else {
                hideRecorderPanel()
            }
        }
    }
    
    var whisperContext: WhisperContext?
    let recorder = Recorder()
    var recordedFile: URL? = nil
    let whisperPrompt = WhisperPrompt()
    
    // Prompt detection service for trigger word handling
    private let promptDetectionService = PromptDetectionService()
    
    let modelContext: ModelContext
    
    // Transcription Services
    private var localTranscriptionService: LocalTranscriptionService!
    private lazy var cloudTranscriptionService = CloudTranscriptionService()
    private lazy var nativeAppleTranscriptionService = NativeAppleTranscriptionService()
    internal lazy var parakeetTranscriptionService = ParakeetTranscriptionService()
    
    private var modelUrl: URL? {
        let possibleURLs = [
            Bundle.main.url(forResource: "ggml-base.en", withExtension: "bin", subdirectory: "Models"),
            Bundle.main.url(forResource: "ggml-base.en", withExtension: "bin"),
            Bundle.main.bundleURL.appendingPathComponent("Models/ggml-base.en.bin")
        ]
        
        for url in possibleURLs {
            if let url = url, FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }
    
    private enum LoadError: Error {
        case couldNotLocateModel
    }
    
    let modelsDirectory: URL
    let recordingsDirectory: URL
    let enhancementService: AIEnhancementService?
    let fastinoMemoryService: FastinoMemoryService?
    var licenseViewModel: LicenseViewModel
    let logger = Logger(subsystem: "com.bharatbvs.sleekvoice", category: "WhisperState")
    var notchWindowManager: NotchWindowManager?
    var miniWindowManager: MiniWindowManager?
    
    // For model progress tracking
    @Published var downloadProgress: [String: Double] = [:]
    @Published var parakeetDownloadStates: [String: Bool] = [:]
    
    init(modelContext: ModelContext, enhancementService: AIEnhancementService? = nil, fastinoMemoryService: FastinoMemoryService? = nil) {
        self.modelContext = modelContext
        let appSupportDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("com.bharatbvs.SleekVoice")

        self.modelsDirectory = appSupportDirectory.appendingPathComponent("WhisperModels")
        self.recordingsDirectory = appSupportDirectory.appendingPathComponent("Recordings")

        self.enhancementService = enhancementService
        self.fastinoMemoryService = fastinoMemoryService
        self.licenseViewModel = LicenseViewModel()
        
        super.init()
        
        // Configure the session manager
        if let enhancementService = enhancementService {
            PowerModeSessionManager.shared.configure(whisperState: self, enhancementService: enhancementService)
        }
        
        // Set the whisperState reference after super.init()
        self.localTranscriptionService = LocalTranscriptionService(modelsDirectory: self.modelsDirectory, whisperState: self)
        
        setupNotifications()
        createModelsDirectoryIfNeeded()
        createRecordingsDirectoryIfNeeded()
        loadAvailableModels()
        loadCurrentTranscriptionModel()
        refreshAllAvailableModels()
    }
    
    private func createRecordingsDirectoryIfNeeded() {
        do {
            try FileManager.default.createDirectory(at: recordingsDirectory, withIntermediateDirectories: true, attributes: nil)
        } catch {
            logger.error("Error creating recordings directory: \(error.localizedDescription)")
        }
    }
    
    func toggleRecord() async {
        if recordingState == .recording {
            // Handle realtime mode stop
            if isRealtimeModeActive {
                await stopRealtimeRecording()
                return
            }

            // Standard batch mode stop
            await recorder.stopRecording()
            if let recordedFile {
                if !shouldCancelRecording {
                    let audioAsset = AVURLAsset(url: recordedFile)
                    let duration = (try? CMTimeGetSeconds(await audioAsset.load(.duration))) ?? 0.0

                    let transcription = Transcription(
                        text: "",
                        duration: duration,
                        audioFileURL: recordedFile.absoluteString,
                        transcriptionStatus: .pending
                    )
                    modelContext.insert(transcription)
                    try? modelContext.save()
                    NotificationCenter.default.post(name: .transcriptionCreated, object: transcription)

                    await transcribeAudio(on: transcription)
                } else {
                    await MainActor.run {
                        recordingState = .idle
                    }
                    await cleanupModelResources()
                }
            } else {
                logger.error("❌ No recorded file found after stopping recording")
                await MainActor.run {
                    recordingState = .idle
                }
            }
        } else {
            guard currentTranscriptionModel != nil else {
                await MainActor.run {
                    NotificationManager.shared.showNotification(
                        title: "No AI Model Selected",
                        type: .error
                    )
                }
                return
            }

            // Check if realtime mode should be used
            if shouldUseRealtimeMode() {
                await startRealtimeRecording()
                return
            }

            shouldCancelRecording = false
            requestRecordPermission { [self] granted in
                if granted {
                    Task {
                        do {
                            // --- Prepare permanent file URL ---
                            let fileName = "\(UUID().uuidString).wav"
                            let permanentURL = self.recordingsDirectory.appendingPathComponent(fileName)
                            self.recordedFile = permanentURL

                            try await self.recorder.startRecording(toOutputFile: permanentURL)

                            await MainActor.run {
                                self.recordingState = .recording
                            }

                            await ActiveWindowService.shared.applyConfigurationForCurrentApp()

                            // Only load model if it's a local model and not already loaded
                            if let model = self.currentTranscriptionModel, model.provider == .local {
                                if let localWhisperModel = self.availableModels.first(where: { $0.name == model.name }),
                                   self.whisperContext == nil {
                                    do {
                                        try await self.loadModel(localWhisperModel)
                                    } catch {
                                        self.logger.error("❌ Model loading failed: \(error.localizedDescription)")
                                    }
                                }
                            } else if let parakeetModel = self.currentTranscriptionModel as? ParakeetModel {
                                try? await self.parakeetTranscriptionService.loadModel(for: parakeetModel)
                            }

                            if let enhancementService = self.enhancementService {
                                enhancementService.captureClipboardContext()
                                await enhancementService.captureScreenContext()
                            }

                        } catch {
                            self.logger.error("❌ Failed to start recording: \(error.localizedDescription)")
                            await NotificationManager.shared.showNotification(title: "Recording failed to start", type: .error)
                            await self.dismissMiniRecorder()
                            // Do not remove the file on a failed start, to preserve all recordings.
                            self.recordedFile = nil
                        }
                    }
                } else {
                    logger.error("❌ Recording permission denied.")
                }
            }
        }
    }

    // MARK: - Realtime Transcription Mode

    /// Check if realtime transcription mode should be used
    /// Only uses realtime mode if: ElevenLabs is selected, realtime is enabled, AND the current app supports a11y text insertion
    func shouldUseRealtimeMode() -> Bool {
        guard let model = currentTranscriptionModel else { return false }
        guard model.provider == .elevenLabs else { return false }
        guard UserDefaults.standard.bool(forKey: "ElevenLabsRealtimeModeEnabled") else { return false }

        // Check if current app supports accessibility text insertion
        // If not, fall back to normal batch mode to prevent lost transcriptions
        return AccessibilityTextReplacer.canInsertTextViaAccessibility()
    }

    /// Start realtime transcription recording
    private func startRealtimeRecording() async {
        logger.notice("🎙️ Starting realtime transcription mode")

        shouldCancelRecording = false

        do {
            await MainActor.run {
                recordingState = .recording
                isRealtimeModeActive = true
            }

            // Play start sound
            SoundManager.shared.playStartSound()

            // Apply power mode configuration
            await ActiveWindowService.shared.applyConfigurationForCurrentApp()

            // Start the realtime transcription coordinator
            try await realtimeCoordinator.startRealtimeTranscription()

            // Subscribe to audio meter updates for UI animation
            realtimeMeterCancellable = realtimeCoordinator.$audioMeter
                .receive(on: RunLoop.main)
                .sink { [weak self] meter in
                    self?.realtimeAudioMeter = meter
                }

            logger.notice("✅ Realtime transcription started successfully")

        } catch {
            logger.error("❌ Failed to start realtime recording: \(error.localizedDescription)")
            await NotificationManager.shared.showNotification(
                title: "Realtime transcription failed: \(error.localizedDescription)",
                type: .error
            )
            await MainActor.run {
                recordingState = .idle
                isRealtimeModeActive = false
            }
            await dismissMiniRecorder()
        }
    }

    /// Stop realtime transcription recording
    private func stopRealtimeRecording() async {
        logger.notice("🛑 Stopping realtime transcription mode")

        // Stop the audio meter subscription
        realtimeMeterCancellable?.cancel()
        realtimeMeterCancellable = nil

        // Play stop sound
        SoundManager.shared.playStopSound()

        if shouldCancelRecording {
            // User cancelled - don't save
            await realtimeCoordinator.cancelRealtimeTranscription()
            await MainActor.run {
                recordingState = .idle
                isRealtimeModeActive = false
            }
            await dismissMiniRecorder()
            shouldCancelRecording = false
            return
        }

        // Get the actual typed character count BEFORE stopping (for accurate deletion)
        let typedCharacterCount = realtimeCoordinator.getTotalTypedCharacterCount()

        // Get final text from coordinator
        let finalText = await realtimeCoordinator.stopRealtimeTranscription()

        // Save to history if we have text
        if !finalText.isEmpty {
            let duration = realtimeCoordinator.getRecordingDuration()

            // Check for note trigger keywords and save note if detected
            let noteTriggerManager = NoteTriggerKeywordsManager.shared
            let noteDetection = noteTriggerManager.detectAndExtractNote(from: finalText)
            if noteDetection.shouldSave {
                let newNote = Note(
                    content: noteDetection.noteContent,
                    color: noteTriggerManager.defaultColor,
                    category: noteTriggerManager.defaultCategory
                )
                NotesManager.shared.addNote(newNote)
                logger.notice("📝 Auto-saved note via trigger '\(noteDetection.triggerUsed ?? "unknown")'")
            }

            var textToSave = finalText
            var enhancedText: String? = nil
            var enhancementDurationValue: TimeInterval? = nil
            var promptNameValue: String? = nil

            // Check if enhancement is enabled and enhance the transcript
            if let enhancementService = enhancementService,
               enhancementService.isEnhancementEnabled,
               enhancementService.isConfigured {

                await MainActor.run { recordingState = .enhancing }

                do {
                    let (enhanced, enhancementDuration, promptName) = try await enhancementService.enhance(finalText)
                    enhancedText = enhanced
                    textToSave = enhanced
                    enhancementDurationValue = enhancementDuration
                    promptNameValue = promptName

                    logger.notice("📝 Realtime AI enhancement completed: \(enhanced.prefix(50))...")

                    // Replace the already-typed text with enhanced version
                    // Use typed character count for accurate backspace deletion
                    await replaceTypedTextWithEnhanced(enhanced, characterCount: typedCharacterCount)

                } catch {
                    logger.error("❌ Realtime enhancement failed: \(error.localizedDescription)")
                    // Continue with original text if enhancement fails
                }
            }

            let transcription = Transcription(
                text: finalText,
                duration: duration,
                audioFileURL: nil, // No audio file saved in realtime mode
                transcriptionStatus: .completed
            )

            // Store enhanced text if available
            if let enhanced = enhancedText {
                transcription.enhancedText = enhanced
                transcription.aiEnhancementModelName = enhancementService?.getAIService()?.currentModel
                transcription.promptName = promptNameValue
                transcription.enhancementDuration = enhancementDurationValue
                transcription.aiRequestSystemMessage = enhancementService?.lastSystemMessageSent
                transcription.aiRequestUserMessage = enhancementService?.lastUserMessageSent
            }

            if let model = currentTranscriptionModel {
                transcription.transcriptionModelName = model.displayName
            }

            let powerModeManager = PowerModeManager.shared
            let activePowerModeConfig = powerModeManager.currentActiveConfiguration
            if activePowerModeConfig?.isEnabled == true {
                transcription.powerModeName = activePowerModeConfig?.name
                transcription.powerModeEmoji = activePowerModeConfig?.emoji
            }

            modelContext.insert(transcription)
            try? modelContext.save()

            NotificationCenter.default.post(name: .transcriptionCreated, object: transcription)
            NotificationCenter.default.post(name: .transcriptionCompleted, object: transcription)

            // Update global stats with the final text (enhanced if available)
            GlobalStatsCache.shared.recordTranscription(text: textToSave, duration: duration)

            logger.notice("✅ Realtime transcription saved: \(textToSave.prefix(50))...")
        }

        await MainActor.run {
            recordingState = .idle
            isRealtimeModeActive = false
        }

        await dismissMiniRecorder()
        shouldCancelRecording = false
    }

    /// Replace the text that was typed during realtime transcription with enhanced text
    /// Uses Accessibility API for direct text replacement (Grammarly-style) with fallback to clipboard paste
    private func replaceTypedTextWithEnhanced(_ enhancedText: String, characterCount: Int) async {
        // Small delay to ensure UI is ready
        try? await Task.sleep(nanoseconds: 100_000_000) // 100ms

        // Safety bounds - limit to reasonable character count
        let safeCount = min(max(0, characterCount), 10000)

        guard safeCount > 0 else {
            // No text to replace, just paste
            await MainActor.run {
                CursorPaster.pasteAtCursor(enhancedText)
            }
            return
        }

        logger.notice("📝 Replacing \(safeCount) characters with enhanced text via Accessibility API")

        // Try direct Accessibility API replacement first (Grammarly-style)
        // This reads the actual text from the focused field, modifies it, and writes it back
        let success = await MainActor.run {
            AccessibilityTextReplacer.replaceText(originalLength: safeCount, with: enhancedText)
        }

        if success {
            logger.notice("✅ Accessibility API replacement successful")
        } else {
            // Fallback to clipboard paste (for apps that don't support AX writing like Terminal)
            logger.notice("⚠️ Accessibility API failed, falling back to clipboard paste")
            await MainActor.run {
                CursorPaster.pasteAtCursor(enhancedText)
            }
        }
    }

    /// Get the realtime coordinator's audio meter for UI
    func getRealtimeAudioMeter() -> AudioMeter {
        return realtimeAudioMeter
    }
    
    private func requestRecordPermission(response: @escaping (Bool) -> Void) {
        response(true)
    }
    
    private func transcribeAudio(on transcription: Transcription) async {
        guard let urlString = transcription.audioFileURL, let url = URL(string: urlString) else {
            logger.error("❌ Invalid audio file URL in transcription object.")
            await MainActor.run {
                recordingState = .idle
            }
            transcription.text = "Transcription Failed: Invalid audio file URL"
            transcription.transcriptionStatus = TranscriptionStatus.failed.rawValue
            try? modelContext.save()
            return
        }

        if shouldCancelRecording {
            await MainActor.run {
                recordingState = .idle
            }
            await cleanupModelResources()
            return
        }

        await MainActor.run {
            recordingState = .transcribing
        }

        // Play stop sound when transcription starts with a small delay
        Task {
            let isSystemMuteEnabled = UserDefaults.standard.bool(forKey: "isSystemMuteEnabled")
            if isSystemMuteEnabled {
                try? await Task.sleep(nanoseconds: 200_000_000) // 200 milliseconds delay
            }
            await MainActor.run {
                SoundManager.shared.playStopSound()
            }
        }

        defer {
            if shouldCancelRecording {
                Task {
                    await cleanupModelResources()
                }
            }
        }

        logger.notice("🔄 Starting transcription...")
        
        var finalPastedText: String?
        var promptDetectionResult: PromptDetectionService.PromptDetectionResult?

        do {
            guard let model = currentTranscriptionModel else {
                throw WhisperStateError.transcriptionFailed
            }

            let transcriptionService: TranscriptionService
            switch model.provider {
            case .local:
                transcriptionService = localTranscriptionService
            case .parakeet:
                transcriptionService = parakeetTranscriptionService
            case .nativeApple:
                transcriptionService = nativeAppleTranscriptionService
            default:
                transcriptionService = cloudTranscriptionService
            }

            let transcriptionStart = Date()
            var text = try await transcriptionService.transcribe(audioURL: url, model: model)
            logger.notice("📝 Raw transcript: \(text, privacy: .public)")
            text = TranscriptionOutputFilter.filter(text)
            logger.notice("📝 Output filter result: \(text, privacy: .public)")
            let transcriptionDuration = Date().timeIntervalSince(transcriptionStart)

            let powerModeManager = PowerModeManager.shared
            let activePowerModeConfig = powerModeManager.currentActiveConfiguration
            let powerModeName = (activePowerModeConfig?.isEnabled == true) ? activePowerModeConfig?.name : nil
            let powerModeEmoji = (activePowerModeConfig?.isEnabled == true) ? activePowerModeConfig?.emoji : nil

            if await checkCancellationAndCleanup() { return }

            text = text.trimmingCharacters(in: .whitespacesAndNewlines)

            if UserDefaults.standard.object(forKey: "IsTextFormattingEnabled") as? Bool ?? true {
                text = WhisperTextFormatter.format(text)
                logger.notice("📝 Formatted transcript: \(text, privacy: .public)")
            }

            text = WordReplacementService.shared.applyReplacements(to: text)
            logger.notice("📝 WordReplacement: \(text, privacy: .public)")

            // Check for note trigger keywords and save note if detected
            let noteTriggerManager = NoteTriggerKeywordsManager.shared
            let noteDetection = noteTriggerManager.detectAndExtractNote(from: text)
            if noteDetection.shouldSave {
                let newNote = Note(
                    content: noteDetection.noteContent,
                    color: noteTriggerManager.defaultColor,
                    category: noteTriggerManager.defaultCategory
                )
                NotesManager.shared.addNote(newNote)
                logger.notice("📝 Auto-saved note via trigger '\(noteDetection.triggerUsed ?? "unknown", privacy: .public)': \(noteDetection.noteContent, privacy: .public)")
            }

            let audioAsset = AVURLAsset(url: url)
            let actualDuration = (try? CMTimeGetSeconds(await audioAsset.load(.duration))) ?? 0.0
            
            transcription.text = text
            transcription.duration = actualDuration
            transcription.transcriptionModelName = model.displayName
            transcription.transcriptionDuration = transcriptionDuration
            transcription.powerModeName = powerModeName
            transcription.powerModeEmoji = powerModeEmoji
            finalPastedText = text
            
            if let enhancementService = enhancementService, enhancementService.isConfigured {
                let detectionResult = await promptDetectionService.analyzeText(text, with: enhancementService)
                promptDetectionResult = detectionResult
                await promptDetectionService.applyDetectionResult(detectionResult, to: enhancementService)
            }

            if let enhancementService = enhancementService,
               enhancementService.isEnhancementEnabled,
               enhancementService.isConfigured {
                if await checkCancellationAndCleanup() { return }

                await MainActor.run { self.recordingState = .enhancing }
                let textForAI = promptDetectionResult?.processedText ?? text
                
                do {
                    let (enhancedText, enhancementDuration, promptName) = try await enhancementService.enhance(textForAI)
                    logger.notice("📝 AI enhancement: \(enhancedText, privacy: .public)")
                    transcription.enhancedText = enhancedText
                    transcription.aiEnhancementModelName = enhancementService.getAIService()?.currentModel
                    transcription.promptName = promptName
                    transcription.enhancementDuration = enhancementDuration
                    transcription.aiRequestSystemMessage = enhancementService.lastSystemMessageSent
                    transcription.aiRequestUserMessage = enhancementService.lastUserMessageSent
                    finalPastedText = enhancedText
                } catch {
                    transcription.enhancedText = "Enhancement failed: \(error)"
                  
                    if await checkCancellationAndCleanup() { return }
                }
            }

            transcription.transcriptionStatus = TranscriptionStatus.completed.rawValue

        } catch {
            let errorDescription = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            let recoverySuggestion = (error as? LocalizedError)?.recoverySuggestion ?? ""
            let fullErrorText = recoverySuggestion.isEmpty ? errorDescription : "\(errorDescription) \(recoverySuggestion)"

            transcription.text = "Transcription Failed: \(fullErrorText)"
            transcription.transcriptionStatus = TranscriptionStatus.failed.rawValue
        }

        // --- Finalize and save ---
        try? modelContext.save()

        // Auto-ingest to Fastino Memory if enabled
        if let fastinoService = fastinoMemoryService,
           fastinoService.isAutoIngestEnabled,
           fastinoService.isConfigured,
           transcription.transcriptionStatus == TranscriptionStatus.completed.rawValue {
            Task {
                do {
                    let textToIngest = transcription.enhancedText ?? transcription.text
                    try await fastinoService.ingestTranscription(
                        text: textToIngest,
                        transcriptionId: transcription.id
                    )
                    logger.notice("Successfully ingested transcription to Fastino Memory")
                } catch {
                    logger.error("Failed to ingest to Fastino: \(error.localizedDescription)")
                    // Don't fail the transcription, just log the error
                }
            }
        }

        if transcription.transcriptionStatus == TranscriptionStatus.completed.rawValue {
            NotificationCenter.default.post(name: .transcriptionCompleted, object: transcription)

            // Update global stats cache (persists even when history is deleted)
            GlobalStatsCache.shared.recordTranscription(
                text: transcription.enhancedText ?? transcription.text,
                duration: transcription.duration
            )
        }

        if await checkCancellationAndCleanup() { return }

        if var textToPaste = finalPastedText, transcription.transcriptionStatus == TranscriptionStatus.completed.rawValue {
            if case .trialExpired = licenseViewModel.licenseState {
                textToPaste = """
                    Your trial has expired. Upgrade to SleekVoice Pro
                    \n\(textToPaste)
                    """
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                let powerMode = PowerModeManager.shared
                let activeConfig = powerMode.currentActiveConfiguration

                // Check if Auto File Tagging is enabled
                if let config = activeConfig, config.isAutoFileTaggingEnabled {
                    // Use smart paste that detects @filename patterns and presses Tab after each
                    CursorPaster.pasteWithFileTagging(textToPaste) {
                        // After file tagging is complete, handle Auto Send if enabled
                        if config.isAutoSendEnabled {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                CursorPaster.pressEnter()
                            }
                        }
                    }
                } else {
                    // Regular paste without auto file tagging
                    CursorPaster.pasteAtCursor(textToPaste)

                    if let config = activeConfig {
                        var currentDelay = 0.2  // Base delay after paste

                        // Handle Manual Tab Count - press Tab key(s) if configured
                        if config.autoTabCount > 0 {
                            DispatchQueue.main.asyncAfter(deadline: .now() + currentDelay) {
                                CursorPaster.pressTabs(count: config.autoTabCount, delay: 0.15)
                            }
                            // Add delay for all tab presses (0.15s per tab + buffer)
                            currentDelay += Double(config.autoTabCount) * 0.15 + 0.1
                        }

                        // Handle Auto Send - press Enter after tabs (if any)
                        if config.isAutoSendEnabled {
                            DispatchQueue.main.asyncAfter(deadline: .now() + currentDelay) {
                                CursorPaster.pressEnter()
                            }
                        }
                    }
                }
            }
        }

        if let result = promptDetectionResult,
           let enhancementService = enhancementService,
           result.shouldEnableAI {
            await promptDetectionService.restoreOriginalSettings(result, to: enhancementService)
        }

        await self.dismissMiniRecorder()

        shouldCancelRecording = false
    }

    func getEnhancementService() -> AIEnhancementService? {
        return enhancementService
    }
    
    private func checkCancellationAndCleanup() async -> Bool {
        if shouldCancelRecording {
            await cleanupModelResources()
            return true
        }
        return false
    }

    private func cleanupAndDismiss() async {
        await dismissMiniRecorder()
    }
}
