import Foundation
import OSLog
import Combine

// MARK: - Realtime Transcription Coordinator
/// Orchestrates streaming audio capture, WebSocket communication, and text insertion
/// for ElevenLabs realtime speech-to-text.
@MainActor
class RealtimeTranscriptionCoordinator: ObservableObject {
    private let logger = Logger(subsystem: "com.bharatbvs.sleekvoice", category: "RealtimeTranscriptionCoordinator")

    // Services
    private var realtimeService: (any RealtimeTranscriptionService)?
    private let audioCapture = StreamingAudioCapture()
    private let textInserter = RealtimeTextInserter()

    // State
    @Published var isActive = false
    @Published var currentPartialText = ""
    @Published var accumulatedFinalText = ""
    @Published var errorMessage: String?
    @Published var audioMeter = AudioMeter(averagePower: 0, peakPower: 0)

    // Tracking
    private var startTime: Date?
    private var lastCommittedText = ""

    // Debouncing for partial transcripts
    private var debounceTask: Task<Void, Never>?
    private var latestPartialText: String = ""

    // Cancellables for Combine subscriptions
    private var cancellables = Set<AnyCancellable>()

    init() {
        audioCapture.delegate = self
    }

    // MARK: - Factory

    private func createRealtimeService(for provider: ModelProvider) -> any RealtimeTranscriptionService {
        switch provider {
        case .modulate:
            return ModulateRealtimeService()
        default:
            return ElevenLabsRealtimeService()
        }
    }

    // MARK: - Public Methods

    /// Start realtime transcription session
    func startRealtimeTranscription(provider: ModelProvider = .elevenLabs) async throws {
        guard !isActive else {
            logger.warning("Realtime transcription already active")
            return
        }

        logger.notice("Starting realtime transcription for provider: \(provider.rawValue)")

        // Reset state
        resetState()

        // Create service for the selected provider
        let service = createRealtimeService(for: provider)
        service.delegate = self
        realtimeService = service

        do {
            // Connect to WebSocket first
            try await service.connect()

            // Start audio capture
            try await audioCapture.startCapturing()

            isActive = true
            startTime = Date()

            logger.notice("Realtime transcription started successfully")

        } catch {
            logger.error("Failed to start realtime transcription: \(error.localizedDescription)")
            errorMessage = error.localizedDescription
            await cleanup()
            throw error
        }
    }

    /// Stop realtime transcription and return final text
    func stopRealtimeTranscription() async -> String {
        guard isActive else {
            logger.warning("Realtime transcription not active")
            return accumulatedFinalText
        }

        logger.notice("Stopping realtime transcription")

        // Stop text inserter first to prevent any more insertions
        textInserter.stop()

        // Mark as inactive to prevent error reporting
        isActive = false

        // Stop audio capture to stop sending chunks
        await audioCapture.stopCapturing()

        // Build the full transcript: committed text + current partial (if any)
        var fullTranscript = realtimeService?.getAccumulatedText() ?? ""
        let currentPartial = currentPartialText.trimmingCharacters(in: .whitespacesAndNewlines)

        // If there's uncommitted partial text, append it
        if !currentPartial.isEmpty {
            if fullTranscript.isEmpty {
                fullTranscript = currentPartial
            } else {
                fullTranscript += " " + currentPartial
            }
        }

        let result = fullTranscript.trimmingCharacters(in: .whitespacesAndNewlines)

        // Now disconnect WebSocket cleanly
        realtimeService?.disconnect()
        realtimeService = nil

        logger.notice("Realtime transcription stopped. Final text: \(result)")

        return result
    }

    /// Cancel realtime transcription without saving
    func cancelRealtimeTranscription() async {
        guard isActive else { return }

        logger.notice("Cancelling realtime transcription")

        await audioCapture.stopCapturing()
        realtimeService?.disconnect()
        realtimeService = nil

        isActive = false
        resetState()
    }

    // MARK: - State Management

    private func resetState() {
        currentPartialText = ""
        accumulatedFinalText = ""
        lastCommittedText = ""
        latestPartialText = ""
        debounceTask?.cancel()
        debounceTask = nil
        errorMessage = nil
        startTime = nil
        textInserter.reset()
        realtimeService?.resetAccumulatedText()
        audioMeter = AudioMeter(averagePower: 0, peakPower: 0)
    }

    private func cleanup() async {
        await audioCapture.stopCapturing()
        realtimeService?.disconnect()
        realtimeService = nil
        isActive = false
    }

    // MARK: - Duration

    func getRecordingDuration() -> TimeInterval {
        guard let start = startTime else { return 0 }
        return Date().timeIntervalSince(start)
    }

    /// Get the total number of characters typed to screen during this session
    /// This is the accurate count for deletion when replacing with enhanced text
    func getTotalTypedCharacterCount() -> Int {
        return textInserter.getTotalTypedCharacterCount()
    }
}

// MARK: - RealtimeTranscriptionDelegate
extension RealtimeTranscriptionCoordinator: RealtimeTranscriptionDelegate {
    nonisolated func realtimeServiceDidConnect(_ service: any RealtimeTranscriptionService) {
        Task { @MainActor in
            logger.notice("Connected to realtime service")
        }
    }

    nonisolated func realtimeService(_ service: any RealtimeTranscriptionService, didReceivePartialTranscript text: String) {
        Task { @MainActor in
            // Store the latest partial text
            latestPartialText = text

            // Cancel any pending debounce task
            debounceTask?.cancel()

            // Get debounce from settings - use stored value or default to 20ms
            // A value of -1 or unset will use default, 0 means minimal debounce (10ms for safety)
            var debounceMs = UserDefaults.standard.integer(forKey: "RealtimeDebounceMs")
            if debounceMs <= 0 {
                debounceMs = 10 // Minimum 10ms debounce for stability
            }
            let debounceNs = UInt64(debounceMs) * 1_000_000

            // Always use debounce for stability
            debounceTask = Task {
                try? await Task.sleep(nanoseconds: debounceNs)

                // Check if cancelled during sleep
                guard !Task.isCancelled else { return }

                // Process the latest partial text
                currentPartialText = latestPartialText
                textInserter.handlePartialTranscript(latestPartialText)
            }
        }
    }

    nonisolated func realtimeService(_ service: any RealtimeTranscriptionService, didReceiveCommittedTranscript text: String) {
        Task { @MainActor in
            lastCommittedText = text
            accumulatedFinalText = service.getAccumulatedText()
            textInserter.handleCommittedTranscript(text)
            logger.notice("Committed: \(text), Total: \(self.accumulatedFinalText)")
        }
    }

    nonisolated func realtimeService(_ service: any RealtimeTranscriptionService, didFailWithError error: Error) {
        Task { @MainActor in
            logger.error("Realtime service error: \(error.localizedDescription)")
            errorMessage = error.localizedDescription

            // Show user notification
            NotificationManager.shared.showNotification(
                title: "Realtime transcription error",
                type: .error
            )
        }
    }

    nonisolated func realtimeServiceDidDisconnect(_ service: any RealtimeTranscriptionService) {
        Task { @MainActor in
            logger.notice("Disconnected from ElevenLabs realtime service")

            // If still supposed to be active, this is an unexpected disconnection
            if isActive {
                errorMessage = "Connection lost"
                NotificationManager.shared.showNotification(
                    title: "Realtime connection lost",
                    type: .warning
                )
            }
        }
    }
}

// MARK: - StreamingAudioCaptureDelegate
extension RealtimeTranscriptionCoordinator: StreamingAudioCaptureDelegate {
    nonisolated func audioCapture(_ capture: StreamingAudioCapture, didCaptureBuffer buffer: Data) {
        // Send audio chunk to realtime service
        realtimeService?.sendAudioChunk(buffer)
    }

    nonisolated func audioCaptureDidStart(_ capture: StreamingAudioCapture) {
        Task { @MainActor in
            logger.notice("Audio capture started")
        }
    }

    nonisolated func audioCaptureDidStop(_ capture: StreamingAudioCapture) {
        Task { @MainActor in
            logger.notice("Audio capture stopped")
        }
    }

    nonisolated func audioCapture(_ capture: StreamingAudioCapture, didFailWithError error: Error) {
        Task { @MainActor in
            logger.error("Audio capture error: \(error.localizedDescription)")
            errorMessage = error.localizedDescription

            NotificationManager.shared.showNotification(
                title: "Audio capture error",
                type: .error
            )
        }
    }

    nonisolated func audioCapture(_ capture: StreamingAudioCapture, didUpdateMeter meter: AudioMeter) {
        DispatchQueue.main.async { [weak self] in
            self?.audioMeter = meter
        }
    }
}
