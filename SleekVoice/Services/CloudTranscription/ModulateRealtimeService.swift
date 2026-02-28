import Foundation
import OSLog

// MARK: - Error Types
enum ModulateRealtimeError: Error, LocalizedError {
    case missingAPIKey
    case connectionFailed(String)
    case invalidMessage
    case webSocketError(Error)
    case notConnected

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Modulate API key is missing. Please configure it in settings."
        case .connectionFailed(let message):
            return "Failed to connect to Modulate realtime service: \(message)"
        case .invalidMessage:
            return "Received invalid message from server"
        case .webSocketError(let error):
            return "WebSocket error: \(error.localizedDescription)"
        case .notConnected:
            return "Not connected to Modulate realtime service"
        }
    }
}

// MARK: - Modulate Realtime Service
class ModulateRealtimeService: NSObject, RealtimeTranscriptionService {
    private let logger = Logger(subsystem: "com.bharatbvs.sleekvoice", category: "ModulateRealtimeService")

    private var webSocketTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?

    weak var delegate: RealtimeTranscriptionDelegate?

    private(set) var isConnected = false
    private var accumulatedCommittedText = ""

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
        guard let apiKey = UserDefaults.standard.string(forKey: "ModulateAPIKey"), !apiKey.isEmpty else {
            throw ModulateRealtimeError.missingAPIKey
        }

        // Disconnect existing connection if any
        disconnect()

        // Build WebSocket URL with api_key query param
        var urlComponents = URLComponents(string: "wss://modulate-developer-apis.com/api/velma-2-stt-streaming")!
        urlComponents.queryItems = [
            URLQueryItem(name: "api_key", value: apiKey)
        ]

        guard let url = urlComponents.url else {
            throw ModulateRealtimeError.connectionFailed("Invalid URL")
        }

        logger.notice("Connecting to Modulate realtime at: \(url.absoluteString)")

        let request = URLRequest(url: url)

        // Create URL session and WebSocket task
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 600
        configuration.waitsForConnectivity = true
        configuration.allowsCellularAccess = true

        let queue = OperationQueue()
        queue.name = "com.bharatbvs.sleekvoice.modulate.websocket"
        queue.qualityOfService = .userInteractive

        urlSession = URLSession(configuration: configuration, delegate: self, delegateQueue: queue)
        webSocketTask = urlSession?.webSocketTask(with: request)

        webSocketTask?.resume()

        // Start receiving messages
        receiveMessages()

        // Start ping timer for keep-alive (every 15 seconds)
        startPingTimer()

        // Modulate is ready on WebSocket open (no session_started message)
        // Wait for connection or timeout
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Task {
                try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds

                if self.isConnected {
                    continuation.resume()
                } else if self.webSocketTask?.state == .running {
                    try? await Task.sleep(nanoseconds: 1_500_000_000) // 1.5 more seconds

                    if self.isConnected {
                        continuation.resume()
                    } else {
                        continuation.resume(throwing: ModulateRealtimeError.connectionFailed("Connection timeout"))
                    }
                } else {
                    continuation.resume(throwing: ModulateRealtimeError.connectionFailed("WebSocket failed to start"))
                }
            }
        }
    }

    func disconnect() {
        logger.notice("Disconnecting from Modulate realtime")

        isIntentionalDisconnect = true
        isConnected = false

        stopPingTimer()

        // Send empty text frame to signal end of stream
        if let webSocketTask = webSocketTask, webSocketTask.state == .running {
            webSocketTask.send(.string("")) { _ in }
        }

        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil
        reconnectAttempts = 0
    }

    // MARK: - Ping Keep-Alive

    private func startPingTimer() {
        DispatchQueue.main.async { [weak self] in
            self?.pingTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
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

        // Modulate accepts raw binary audio frames (PCM16) - no base64 encoding needed
        webSocketTask.send(.data(audioData)) { [weak self] error in
            if let error = error {
                self?.logger.error("Failed to send audio chunk: \(error.localizedDescription)")
            }
        }
    }

    func getAccumulatedText() -> String {
        return accumulatedCommittedText
    }

    func resetAccumulatedText() {
        accumulatedCommittedText = ""
        isIntentionalDisconnect = false
    }

    // MARK: - Message Handling

    private func receiveMessages() {
        webSocketTask?.receive { [weak self] result in
            guard let self = self else { return }

            switch result {
            case .success(let message):
                self.handleMessage(message)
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
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                logger.error("Failed to parse JSON message")
                return
            }

            let type = json["type"] as? String

            switch type {
            case "utterance":
                if let utteranceObj = json["utterance"] as? [String: Any],
                   let text = utteranceObj["text"] as? String, !text.isEmpty {
                    logger.notice("Utterance: \(text)")
                    accumulatedCommittedText += (accumulatedCommittedText.isEmpty ? "" : " ") + text
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self else { return }
                        self.delegate?.realtimeService(self, didReceiveCommittedTranscript: text)
                    }
                }

            case "error":
                let errorMsg = json["error"] as? String ?? "Unknown error"
                logger.error("Server error: \(errorMsg)")
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.delegate?.realtimeService(self, didFailWithError: ModulateRealtimeError.connectionFailed(errorMsg))
                }

            case "done":
                logger.notice("Received done message from Modulate")
                // Server is done processing - this is normal on disconnect

            default:
                logger.debug("Unhandled message type: \(type ?? "nil")")
            }
        } catch {
            logger.error("Failed to decode message: \(error.localizedDescription), raw: \(jsonString)")
        }
    }

    private func handleDisconnection(error: Error?) {
        let wasConnected = isConnected
        isConnected = false

        if isIntentionalDisconnect {
            logger.debug("Ignoring disconnection error - was intentional")
            return
        }

        // Attempt reconnection if unexpected disconnect and within retry limit
        if wasConnected && reconnectAttempts < maxReconnectAttempts {
            reconnectAttempts += 1
            let delay = pow(2.0, Double(reconnectAttempts - 1))

            logger.notice("Connection lost. Attempting reconnection \(self.reconnectAttempts)/\(self.maxReconnectAttempts) in \(delay)s")

            Task {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))

                if !self.isIntentionalDisconnect {
                    do {
                        try await self.connect()
                        self.logger.notice("Reconnection successful")
                    } catch {
                        self.logger.error("Reconnection failed: \(error.localizedDescription)")
                        if self.reconnectAttempts >= self.maxReconnectAttempts {
                            DispatchQueue.main.async { [weak self] in
                                guard let self = self else { return }
                                self.delegate?.realtimeService(self, didFailWithError: ModulateRealtimeError.connectionFailed("Reconnection failed after \(self.maxReconnectAttempts) attempts"))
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
                    self.delegate?.realtimeService(self, didFailWithError: ModulateRealtimeError.webSocketError(error))
                }
                self.delegate?.realtimeServiceDidDisconnect(self)
            }
        }
    }
}

// MARK: - URLSessionWebSocketDelegate
extension ModulateRealtimeService: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        logger.notice("WebSocket connection opened - Modulate ready")
        // Modulate is ready on open (no session_started message needed)
        isConnected = true
        reconnectAttempts = 0
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.delegate?.realtimeServiceDidConnect(self)
        }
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
