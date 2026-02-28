import Foundation

// MARK: - Realtime Transcription Delegate Protocol
protocol RealtimeTranscriptionDelegate: AnyObject {
    func realtimeServiceDidConnect(_ service: any RealtimeTranscriptionService)
    func realtimeService(_ service: any RealtimeTranscriptionService, didReceivePartialTranscript text: String)
    func realtimeService(_ service: any RealtimeTranscriptionService, didReceiveCommittedTranscript text: String)
    func realtimeService(_ service: any RealtimeTranscriptionService, didFailWithError error: Error)
    func realtimeServiceDidDisconnect(_ service: any RealtimeTranscriptionService)
}

// MARK: - Realtime Transcription Service Protocol
protocol RealtimeTranscriptionService: AnyObject {
    var delegate: RealtimeTranscriptionDelegate? { get set }
    var isConnected: Bool { get }
    func connect() async throws
    func disconnect()
    func sendAudioChunk(_ audioData: Data)
    func getAccumulatedText() -> String
    func resetAccumulatedText()
}
