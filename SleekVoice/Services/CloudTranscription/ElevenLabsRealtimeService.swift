import Foundation
import OSLog

// MARK: - Error Types
enum ElevenLabsRealtimeError: Error, LocalizedError {
    case missingAPIKey
    case connectionFailed(String)
    case invalidMessage
    case webSocketError(Error)
    case notConnected

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "ElevenLabs API key is missing. Please configure it in settings."
        case .connectionFailed(let message):
            return "Failed to connect to ElevenLabs realtime service: \(message)"
        case .invalidMessage:
            return "Received invalid message from server"
        case .webSocketError(let error):
            return "WebSocket error: \(error.localizedDescription)"
        case .notConnected:
            return "Not connected to ElevenLabs realtime service"
        }
    }
}

// MARK: - Message Types
private struct AudioChunkMessage: Encodable {
    let message_type = "input_audio_chunk"
    let audio_base_64: String
    let sample_rate: Int
    let commit: Bool

    init(audioBase64: String, sampleRate: Int = 16000, commit: Bool = false) {
        self.audio_base_64 = audioBase64
        self.sample_rate = sampleRate
        self.commit = commit
    }
}

private struct IncomingMessage: Decodable {
    let message_type: String
    let text: String?
    let session_id: String?
    let error: String?
}

// MARK: - ElevenLabs Realtime Service
class ElevenLabsRealtimeService: NSObject, RealtimeTranscriptionService {
    private let logger = Logger(subsystem: "com.bharatbvs.sleekvoice", category: "ElevenLabsRealtimeService")

    private var webSocketTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?

    weak var delegate: RealtimeTranscriptionDelegate?

    private(set) var isConnected = false
    private var accumulatedCommittedText = ""
    private var lastPartialText = ""  // Track last partial for fallback

    // Configuration
    private let modelId = "scribe_v2_realtime"
    private let sampleRate = 16000

    // Reconnection
    private var reconnectAttempts = 0
    private let maxReconnectAttempts = 3

    // Track if we're intentionally disconnecting
    private var isIntentionalDisconnect = false

    // Ping timer for keep-alive
    private var pingTimer: Timer?

    override init() {
        super.init()
    }

    // MARK: - Connection Management

    func connect() async throws {
        guard let apiKey = UserDefaults.standard.string(forKey: "ElevenLabsAPIKey"), !apiKey.isEmpty else {
            throw ElevenLabsRealtimeError.missingAPIKey
        }

        // Disconnect existing connection if any
        disconnect()

        // Build WebSocket URL with query parameters
        // Using VAD commit strategy for automatic speech segmentation on silence
        var urlComponents = URLComponents(string: "wss://api.elevenlabs.io/v1/speech-to-text/realtime")!
        urlComponents.queryItems = [
            URLQueryItem(name: "model_id", value: modelId),
            URLQueryItem(name: "audio_format", value: "pcm_16000"),
            URLQueryItem(name: "commit_strategy", value: "vad"),
            URLQueryItem(name: "vad_silence_threshold_secs", value: "1.0"),
            URLQueryItem(name: "vad_threshold", value: "0.5"),
            URLQueryItem(name: "min_speech_duration_ms", value: "100"),
            URLQueryItem(name: "min_silence_duration_ms", value: "100")
        ]

        // Add language if set
        let selectedLanguage = UserDefaults.standard.string(forKey: "SelectedLanguage") ?? "auto"
        if selectedLanguage != "auto" && !selectedLanguage.isEmpty {
            urlComponents.queryItems?.append(URLQueryItem(name: "language_code", value: selectedLanguage))
        }

        guard let url = urlComponents.url else {
            throw ElevenLabsRealtimeError.connectionFailed("Invalid URL")
        }

        logger.notice("Connecting to ElevenLabs realtime at: \(url.absoluteString)")

        // Create URL request with auth header
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")

        // Create URL session and WebSocket task
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 600
        configuration.waitsForConnectivity = true
        configuration.allowsCellularAccess = true

        // Use a dedicated operation queue for the WebSocket
        let queue = OperationQueue()
        queue.name = "com.bharatbvs.sleekvoice.elevenlabs.websocket"
        queue.qualityOfService = .userInteractive

        urlSession = URLSession(configuration: configuration, delegate: self, delegateQueue: queue)
        webSocketTask = urlSession?.webSocketTask(with: request)

        webSocketTask?.resume()

        // Start receiving messages
        receiveMessages()

        // Start ping timer for keep-alive (every 15 seconds)
        startPingTimer()

        // Wait for connection confirmation or timeout
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Task {
                // Give it a moment to connect
                try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds

                if self.isConnected {
                    continuation.resume()
                } else if self.webSocketTask?.state == .running {
                    // WebSocket is running but we haven't received session_started yet
                    // Wait a bit more
                    try? await Task.sleep(nanoseconds: 1_500_000_000) // 1.5 more seconds

                    if self.isConnected {
                        continuation.resume()
                    } else {
                        continuation.resume(throwing: ElevenLabsRealtimeError.connectionFailed("Connection timeout"))
                    }
                } else {
                    continuation.resume(throwing: ElevenLabsRealtimeError.connectionFailed("WebSocket failed to start"))
                }
            }
        }
    }

    func disconnect() {
        logger.notice("Disconnecting from ElevenLabs realtime")

        isIntentionalDisconnect = true
        isConnected = false

        stopPingTimer()

        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil
        reconnectAttempts = 0
    }

    // MARK: - Ping Keep-Alive

    private func startPingTimer() {
        DispatchQueue.main.async { [weak self] in
            // Ping every 10 seconds for more robust keep-alive
            self?.pingTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { [weak self] _ in
                self?.sendPing()
            }
        }
    }

    private func stopPingTimer() {
        DispatchQueue.main.async { [weak self] in
            self?.pingTimer?.invalidate()
            self?.pingTimer = nil
        }
    }

    private func sendPing() {
        guard isConnected, let webSocketTask = webSocketTask else { return }

        webSocketTask.sendPing { [weak self] error in
            if let error = error {
                self?.logger.debug("Ping failed: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Audio Streaming

    func sendAudioChunk(_ audioData: Data) {
        guard isConnected, let webSocketTask = webSocketTask else {
            logger.warning("Cannot send audio chunk: not connected")
            return
        }

        let base64Audio = audioData.base64EncodedString()
        let message = AudioChunkMessage(audioBase64: base64Audio, sampleRate: sampleRate, commit: false)

        do {
            let jsonData = try JSONEncoder().encode(message)
            guard let jsonString = String(data: jsonData, encoding: .utf8) else {
                logger.error("Failed to encode audio chunk message")
                return
            }

            webSocketTask.send(.string(jsonString)) { [weak self] error in
                if let error = error {
                    self?.logger.error("Failed to send audio chunk: \(error.localizedDescription)")
                }
            }
        } catch {
            logger.error("Failed to encode audio message: \(error.localizedDescription)")
        }
    }

    func commitTranscript() {
        guard isConnected, let webSocketTask = webSocketTask else {
            logger.warning("Cannot commit transcript: not connected")
            return
        }

        logger.notice("Committing transcript")

        // Send empty audio chunk with commit flag
        let message = AudioChunkMessage(audioBase64: "", sampleRate: sampleRate, commit: true)

        do {
            let jsonData = try JSONEncoder().encode(message)
            guard let jsonString = String(data: jsonData, encoding: .utf8) else {
                logger.error("Failed to encode commit message")
                return
            }

            webSocketTask.send(.string(jsonString)) { [weak self] error in
                if let error = error {
                    self?.logger.error("Failed to send commit: \(error.localizedDescription)")
                }
            }
        } catch {
            logger.error("Failed to encode commit message: \(error.localizedDescription)")
        }
    }

    /// Get the final accumulated text - uses committed text if available, otherwise last partial
    func getAccumulatedText() -> String {
        // If we have committed text, use it
        if !accumulatedCommittedText.isEmpty {
            return accumulatedCommittedText
        }
        // Otherwise fall back to last partial transcript
        return lastPartialText
    }

    func resetAccumulatedText() {
        accumulatedCommittedText = ""
        lastPartialText = ""
        isIntentionalDisconnect = false
    }

    // MARK: - Message Handling

    private func receiveMessages() {
        webSocketTask?.receive { [weak self] result in
            guard let self = self else { return }

            switch result {
            case .success(let message):
                self.handleMessage(message)
                // Continue receiving
                self.receiveMessages()

            case .failure(let error):
                self.logger.error("WebSocket receive error: \(error.localizedDescription)")
                self.handleDisconnection(error: error)
            }
        }
    }

    private func handleMessage(_ message: URLSessionWebSocketTask.Message) {
        switch message {
        case .string(let text):
            parseMessage(text)
        case .data(let data):
            if let text = String(data: data, encoding: .utf8) {
                parseMessage(text)
            }
        @unknown default:
            logger.warning("Received unknown message type")
        }
    }

    private func parseMessage(_ jsonString: String) {
        guard let data = jsonString.data(using: .utf8) else {
            logger.error("Failed to convert message to data")
            return
        }

        do {
            let message = try JSONDecoder().decode(IncomingMessage.self, from: data)

            switch message.message_type {
            case "session_started":
                logger.notice("Session started: \(message.session_id ?? "unknown")")
                isConnected = true
                reconnectAttempts = 0
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.delegate?.realtimeServiceDidConnect(self)
                }

            case "partial_transcript":
                if let text = message.text {
                    logger.notice("Partial transcript: \(text)")
                    // Track last partial for fallback
                    lastPartialText = text
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self else { return }
                        self.delegate?.realtimeService(self, didReceivePartialTranscript: text)
                    }
                } else {
                    logger.warning("Partial transcript received but text is nil")
                }

            case "committed_transcript":
                if let text = message.text {
                    logger.notice("Committed transcript: \(text)")
                    accumulatedCommittedText += (accumulatedCommittedText.isEmpty ? "" : " ") + text
                    // Clear partial since we got committed
                    lastPartialText = ""
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self else { return }
                        self.delegate?.realtimeService(self, didReceiveCommittedTranscript: text)
                    }
                }

            case "committed_transcript_with_timestamps":
                // Also treat as committed transcript
                if let text = message.text {
                    logger.notice("Committed transcript with timestamps: \(text)")
                    accumulatedCommittedText += (accumulatedCommittedText.isEmpty ? "" : " ") + text
                    lastPartialText = ""
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self else { return }
                        self.delegate?.realtimeService(self, didReceiveCommittedTranscript: text)
                    }
                }

            case "commit_throttled":
                // Commit was throttled - this is normal, just log it
                logger.notice("Commit throttled - too many commits in short period")

            case "input_error", "error", "auth_error", "quota_exceeded":
                let errorMessage = message.error ?? message.text ?? "Unknown error"
                logger.error("Server error (\(message.message_type)): \(errorMessage)")
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.delegate?.realtimeService(self, didFailWithError: ElevenLabsRealtimeError.connectionFailed(errorMessage))
                }

            default:
                logger.debug("Unhandled message type: \(message.message_type)")
            }
        } catch {
            logger.error("Failed to decode message: \(error.localizedDescription), raw: \(jsonString)")
        }
    }

    private func handleDisconnection(error: Error?) {
        let wasConnected = isConnected
        isConnected = false

        // Don't report errors if we intentionally disconnected
        if isIntentionalDisconnect {
            logger.debug("Ignoring disconnection error - was intentional")
            return
        }

        // Attempt reconnection if unexpected disconnect and within retry limit
        if wasConnected && reconnectAttempts < maxReconnectAttempts {
            reconnectAttempts += 1
            let delay = pow(2.0, Double(reconnectAttempts - 1)) // Exponential backoff: 1s, 2s, 4s

            logger.notice("Connection lost. Attempting reconnection \(self.reconnectAttempts)/\(self.maxReconnectAttempts) in \(delay)s")

            Task {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))

                // Check if we haven't been intentionally disconnected during wait
                if !self.isIntentionalDisconnect {
                    do {
                        try await self.connect()
                        self.logger.notice("Reconnection successful")
                    } catch {
                        self.logger.error("Reconnection failed: \(error.localizedDescription)")
                        // Report to delegate after all retry attempts exhausted
                        if self.reconnectAttempts >= self.maxReconnectAttempts {
                            DispatchQueue.main.async { [weak self] in
                                guard let self = self else { return }
                                self.delegate?.realtimeService(self, didFailWithError: ElevenLabsRealtimeError.connectionFailed("Reconnection failed after \(self.maxReconnectAttempts) attempts"))
                                self.delegate?.realtimeServiceDidDisconnect(self)
                            }
                        }
                    }
                }
            }
            return
        }

        if wasConnected {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if let error = error {
                    self.delegate?.realtimeService(self, didFailWithError: ElevenLabsRealtimeError.webSocketError(error))
                }
                self.delegate?.realtimeServiceDidDisconnect(self)
            }
        }
    }
}

// MARK: - URLSessionWebSocketDelegate
extension ElevenLabsRealtimeService: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        logger.notice("WebSocket connection opened")
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        logger.notice("WebSocket connection closed with code: \(closeCode.rawValue)")
        handleDisconnection(error: nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            logger.error("URLSession task completed with error: \(error.localizedDescription)")
            handleDisconnection(error: error)
        }
    }
}
