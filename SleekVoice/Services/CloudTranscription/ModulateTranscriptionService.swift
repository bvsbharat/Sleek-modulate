import Foundation
import os

class ModulateTranscriptionService {
    private let chunkSize = 64 * 1024 // 64KB per frame
    private let logger = Logger(subsystem: "com.sleekvoice", category: "ModulateSTT")

    func transcribe(audioURL: URL, model: any TranscriptionModel) async throws -> String {
        guard let apiKey = UserDefaults.standard.string(forKey: "ModulateAPIKey"), !apiKey.isEmpty else {
            throw CloudTranscriptionError.missingAPIKey
        }

        guard FileManager.default.fileExists(atPath: audioURL.path) else {
            throw CloudTranscriptionError.audioFileNotFound
        }

        let audioData = try Data(contentsOf: audioURL)

        guard var components = URLComponents(string: "wss://modulate-developer-apis.com/api/velma-2-stt-streaming") else {
            throw CloudTranscriptionError.dataEncodingError
        }
        components.queryItems = [URLQueryItem(name: "api_key", value: apiKey)]

        guard let wsURL = components.url else {
            throw CloudTranscriptionError.dataEncodingError
        }

        let delegate = WebSocketDelegate(logger: logger)
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        let wsTask = session.webSocketTask(with: wsURL)
        wsTask.resume()

        // Wait for WebSocket to open (or fail)
        try await delegate.waitForOpen(timeout: 15)

        logger.info("WebSocket connected to Modulate API")

        // Send audio in chunks
        var offset = 0
        while offset < audioData.count {
            let end = min(offset + chunkSize, audioData.count)
            let chunk = audioData[offset..<end]
            try await wsTask.send(.data(Data(chunk)))
            offset = end
        }

        logger.info("Sent \(audioData.count) bytes of audio in chunks")

        // Signal end of audio
        try await wsTask.send(.string(""))

        // Receive and accumulate utterances
        var utterances: [String] = []

        while true {
            let message: URLSessionWebSocketTask.Message
            do {
                message = try await wsTask.receive()
            } catch {
                // Connection closed unexpectedly
                let closeCode = delegate.closeCode
                let errorMessage = mapCloseCode(closeCode)
                if let errorMessage = errorMessage {
                    throw CloudTranscriptionError.apiRequestFailed(statusCode: Int(closeCode.rawValue), message: errorMessage)
                }
                throw CloudTranscriptionError.networkError(error)
            }

            switch message {
            case .string(let text):
                guard let data = text.data(using: .utf8),
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    continue
                }

                let type = json["type"] as? String
                switch type {
                case "utterance":
                    if let utteranceObj = json["utterance"] as? [String: Any],
                       let text = utteranceObj["text"] as? String, !text.isEmpty {
                        utterances.append(text)
                    }
                case "error":
                    let errorMsg = json["error"] as? String ?? "Unknown error"
                    wsTask.cancel(with: .normalClosure, reason: nil)
                    throw CloudTranscriptionError.apiRequestFailed(statusCode: 0, message: errorMsg)
                case "done":
                    wsTask.cancel(with: .normalClosure, reason: nil)
                    let result = utterances.joined(separator: " ")
                    guard !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        throw CloudTranscriptionError.noTranscriptionReturned
                    }
                    logger.info("Transcription complete: \(utterances.count) utterances")
                    return result
                default:
                    break
                }

            case .data:
                continue

            @unknown default:
                continue
            }
        }
    }

    private func mapCloseCode(_ code: URLSessionWebSocketTask.CloseCode) -> String? {
        switch code.rawValue {
        case 4001:
            return "Invalid API key. Please check your Modulate API key in settings."
        case 4003:
            return "Access denied. Your API key does not have permission for this endpoint."
        case 4029:
            return "Rate limit exceeded. Please try again later."
        default:
            return nil
        }
    }
}

// MARK: - WebSocket Delegate

private class WebSocketDelegate: NSObject, URLSessionWebSocketDelegate {
    private let logger: Logger
    private let state = OSAllocatedUnfairLock(initialState: ContinuationState())
    private(set) var closeCode: URLSessionWebSocketTask.CloseCode = .invalid

    private struct ContinuationState {
        var continuation: CheckedContinuation<Void, Error>?
        var isOpen = false
    }

    init(logger: Logger) {
        self.logger = logger
    }

    /// Resumes the continuation exactly once. Returns `true` if it was resumed.
    private func resumeOnce(with result: Result<Void, Error>) -> Bool {
        state.withLock { s in
            guard let cont = s.continuation else { return false }
            s.continuation = nil
            cont.resume(with: result)
            return true
        }
    }

    func waitForOpen(timeout: TimeInterval) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            state.withLock { $0.continuation = continuation }

            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { [weak self] in
                guard let self else { return }
                let alreadyOpen = self.state.withLock { $0.isOpen }
                if !alreadyOpen {
                    _ = self.resumeOnce(with: .failure(CloudTranscriptionError.networkError(
                        URLError(.timedOut, userInfo: [NSLocalizedDescriptionKey: "WebSocket connection to Modulate timed out"])
                    )))
                }
            }
        }
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        state.withLock { $0.isOpen = true }
        _ = resumeOnce(with: .success(()))
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        self.closeCode = closeCode
        let isOpen = state.withLock { $0.isOpen }
        if !isOpen {
            let msg = "WebSocket closed before opening with code \(closeCode.rawValue)"
            _ = resumeOnce(with: .failure(CloudTranscriptionError.apiRequestFailed(statusCode: Int(closeCode.rawValue), message: msg)))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            let isOpen = state.withLock { $0.isOpen }
            if !isOpen {
                logger.error("WebSocket connection failed: \(error.localizedDescription)")
                _ = resumeOnce(with: .failure(CloudTranscriptionError.networkError(error)))
            }
        }
    }
}
