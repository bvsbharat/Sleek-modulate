import Foundation
import AVFoundation
import OSLog

// MARK: - Delegate Protocol
protocol StreamingAudioCaptureDelegate: AnyObject {
    func audioCapture(_ capture: StreamingAudioCapture, didCaptureBuffer buffer: Data)
    func audioCaptureDidStart(_ capture: StreamingAudioCapture)
    func audioCaptureDidStop(_ capture: StreamingAudioCapture)
    func audioCapture(_ capture: StreamingAudioCapture, didFailWithError error: Error)
    func audioCapture(_ capture: StreamingAudioCapture, didUpdateMeter meter: AudioMeter)
}

// MARK: - Error Types
enum StreamingAudioCaptureError: Error, LocalizedError {
    case engineNotAvailable
    case inputNodeNotAvailable
    case formatConversionFailed
    case deviceConfigurationFailed(String)

    var errorDescription: String? {
        switch self {
        case .engineNotAvailable:
            return "Audio engine is not available"
        case .inputNodeNotAvailable:
            return "Audio input node is not available"
        case .formatConversionFailed:
            return "Failed to convert audio format"
        case .deviceConfigurationFailed(let message):
            return "Failed to configure audio device: \(message)"
        }
    }
}

// MARK: - Streaming Audio Capture
@MainActor
class StreamingAudioCapture: ObservableObject {
    private let logger = Logger(subsystem: "com.bharatbvs.sleekvoice", category: "StreamingAudioCapture")

    private var audioEngine: AVAudioEngine?
    private let deviceManager = AudioDeviceManager.shared
    private let mediaController = MediaController.shared
    private let playbackController = PlaybackController.shared

    weak var delegate: StreamingAudioCaptureDelegate?

    @Published var audioMeter = AudioMeter(averagePower: 0, peakPower: 0)
    @Published var isCapturing = false

    // Audio format settings - match ElevenLabs requirements
    private let targetSampleRate: Double = 16000
    private let targetChannels: AVAudioChannelCount = 1
    private let targetBitDepth: UInt32 = 16

    // Chunk settings - 100ms is optimal for ElevenLabs transcription quality
    private var chunkDurationMs: Int {
        let value = UserDefaults.standard.integer(forKey: "RealtimeChunkDurationMs")
        return value >= 100 ? value : 100 // Minimum 100ms for good transcription quality
    }
    private var audioBuffer = Data()
    private var chunkTimer: DispatchSourceTimer?
    private let bufferLock = NSLock()
    private let chunkQueue = DispatchQueue(label: "com.bharatbvs.sleekvoice.audioChunks", qos: .userInitiated)

    // Audio level detection
    private var hasDetectedAudioInCurrentSession = false
    private var audioLevelCheckTask: Task<Void, Never>?

    init() {}

    // MARK: - Public Methods

    func startCapturing() async throws {
        guard !isCapturing else {
            logger.warning("Already capturing audio")
            return
        }

        logger.notice("Starting streaming audio capture")

        // Configure audio device
        let currentDeviceID = deviceManager.getCurrentDevice()
        if currentDeviceID != 0 {
            do {
                try AudioDeviceConfiguration.setDefaultInputDevice(currentDeviceID)
            } catch {
                logger.warning("Failed to configure audio device: \(error.localizedDescription)")
            }
        }

        // Pause media and mute system audio
        await playbackController.pauseMedia()
        _ = await mediaController.muteSystemAudio()

        hasDetectedAudioInCurrentSession = false

        do {
            try setupAudioEngine()
            try audioEngine?.start()
            isCapturing = true
            deviceManager.isRecordingActive = true

            // Start chunk timer
            startChunkTimer()

            // Start audio level monitoring
            startAudioLevelMonitoring()

            delegate?.audioCaptureDidStart(self)
            logger.notice("Streaming audio capture started successfully")

        } catch {
            logger.error("Failed to start audio capture: \(error.localizedDescription)")
            await cleanup()
            throw error
        }
    }

    func stopCapturing() async {
        guard isCapturing else { return }

        logger.notice("Stopping streaming audio capture")

        // Stop timer and flush remaining buffer
        stopChunkTimer()
        flushBuffer()

        // Stop audio level monitoring
        audioLevelCheckTask?.cancel()
        audioLevelCheckTask = nil

        // Stop engine
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil

        isCapturing = false
        deviceManager.isRecordingActive = false

        // Restore media
        await mediaController.unmuteSystemAudio()
        try? await Task.sleep(nanoseconds: 100_000_000)
        await playbackController.resumeMedia()

        delegate?.audioCaptureDidStop(self)
        logger.notice("Streaming audio capture stopped")
    }

    // MARK: - Audio Engine Setup

    private func setupAudioEngine() throws {
        audioEngine = AVAudioEngine()

        guard let engine = audioEngine else {
            throw StreamingAudioCaptureError.engineNotAvailable
        }

        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)

        logger.notice("Input format: \(inputFormat.sampleRate) Hz, \(inputFormat.channelCount) channels")

        // Create target format for 16kHz mono
        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: targetSampleRate,
            channels: targetChannels,
            interleaved: true
        ) else {
            throw StreamingAudioCaptureError.formatConversionFailed
        }

        // Create converter if sample rate differs
        let converter: AVAudioConverter?
        if inputFormat.sampleRate != targetSampleRate || inputFormat.channelCount != targetChannels {
            // Create intermediate float format for conversion
            guard let floatFormat = AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: targetSampleRate,
                channels: targetChannels,
                interleaved: false
            ) else {
                throw StreamingAudioCaptureError.formatConversionFailed
            }

            converter = AVAudioConverter(from: inputFormat, to: floatFormat)
            if converter == nil {
                logger.warning("Could not create audio converter, will use input format directly")
            }
        } else {
            converter = nil
        }

        // Calculate buffer size for tap (approximately 100ms of audio at input sample rate)
        let bufferSize = AVAudioFrameCount(inputFormat.sampleRate * Double(chunkDurationMs) / 1000.0)

        // Install tap on input node
        inputNode.installTap(onBus: 0, bufferSize: bufferSize, format: inputFormat) { [weak self] buffer, time in
            self?.processAudioBuffer(buffer, converter: converter)
        }

        // Prepare engine
        engine.prepare()
    }

    // MARK: - Audio Processing

    private func processAudioBuffer(_ buffer: AVAudioPCMBuffer, converter: AVAudioConverter?) {
        // Update audio meter
        updateAudioMeter(from: buffer)

        // Convert to target format (16kHz, mono, 16-bit PCM)
        guard let pcmData = convertToPCM16(buffer: buffer, converter: converter) else {
            return
        }

        // Add to buffer
        bufferLock.lock()
        audioBuffer.append(pcmData)
        bufferLock.unlock()
    }

    private func convertToPCM16(buffer: AVAudioPCMBuffer, converter: AVAudioConverter?) -> Data? {
        let frameCount = buffer.frameLength

        if let converter = converter {
            // Need to convert sample rate/channels
            let ratio = targetSampleRate / buffer.format.sampleRate
            let outputFrameCapacity = AVAudioFrameCount(Double(frameCount) * ratio) + 1

            guard let outputBuffer = AVAudioPCMBuffer(
                pcmFormat: converter.outputFormat,
                frameCapacity: outputFrameCapacity
            ) else {
                return nil
            }

            var error: NSError?
            let inputBlock: AVAudioConverterInputBlock = { inNumPackets, outStatus in
                outStatus.pointee = .haveData
                return buffer
            }

            converter.convert(to: outputBuffer, error: &error, withInputFrom: inputBlock)

            if let error = error {
                logger.error("Audio conversion error: \(error.localizedDescription)")
                return nil
            }

            // Convert float buffer to Int16
            return floatBufferToInt16Data(outputBuffer)
        } else {
            // Already in correct format, extract data
            return extractPCMData(from: buffer)
        }
    }

    private func floatBufferToInt16Data(_ buffer: AVAudioPCMBuffer) -> Data? {
        guard let floatData = buffer.floatChannelData else { return nil }

        let frameCount = Int(buffer.frameLength)
        var int16Data = Data(capacity: frameCount * 2)

        for i in 0..<frameCount {
            let sample = floatData[0][i]
            // Clamp and convert to Int16
            let clampedSample = max(-1.0, min(1.0, sample))
            let int16Sample = Int16(clampedSample * Float(Int16.max))

            // Little-endian
            withUnsafeBytes(of: int16Sample.littleEndian) { bytes in
                int16Data.append(contentsOf: bytes)
            }
        }

        return int16Data
    }

    private func extractPCMData(from buffer: AVAudioPCMBuffer) -> Data? {
        // Handle different audio formats
        if let int16Data = buffer.int16ChannelData {
            let frameCount = Int(buffer.frameLength)
            let channelCount = Int(buffer.format.channelCount)

            var data = Data(capacity: frameCount * 2)

            // Extract mono (first channel or mix)
            for i in 0..<frameCount {
                let sample: Int16
                if channelCount == 1 {
                    sample = int16Data[0][i]
                } else {
                    // Mix stereo to mono
                    let left = Int32(int16Data[0][i])
                    let right = Int32(int16Data[1][i])
                    sample = Int16((left + right) / 2)
                }

                withUnsafeBytes(of: sample.littleEndian) { bytes in
                    data.append(contentsOf: bytes)
                }
            }

            return data
        } else if let floatData = buffer.floatChannelData {
            return floatBufferToInt16Data(buffer)
        }

        return nil
    }

    // MARK: - Chunk Timer

    private func startChunkTimer() {
        // Use DispatchSourceTimer for precise, background-thread timing
        let timer = DispatchSource.makeTimerSource(queue: chunkQueue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(chunkDurationMs))

        timer.setEventHandler { [weak self] in
            self?.sendChunkFromBackground()
        }

        chunkTimer = timer
        timer.resume()
    }

    private func stopChunkTimer() {
        chunkTimer?.cancel()
        chunkTimer = nil
    }

    /// Send chunk from background queue - extracts data and dispatches to main for delegate call
    private func sendChunkFromBackground() {
        bufferLock.lock()
        let chunkData = audioBuffer
        audioBuffer = Data()
        bufferLock.unlock()

        if !chunkData.isEmpty {
            // Dispatch to main actor for delegate call
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.delegate?.audioCapture(self, didCaptureBuffer: chunkData)
            }
        }
    }

    private func sendChunk() {
        bufferLock.lock()
        let chunkData = audioBuffer
        audioBuffer = Data()
        bufferLock.unlock()

        if !chunkData.isEmpty {
            delegate?.audioCapture(self, didCaptureBuffer: chunkData)
        }
    }

    private func flushBuffer() {
        bufferLock.lock()
        let remainingData = audioBuffer
        audioBuffer = Data()
        bufferLock.unlock()

        if !remainingData.isEmpty {
            delegate?.audioCapture(self, didCaptureBuffer: remainingData)
        }
    }

    // MARK: - Audio Meter

    private func updateAudioMeter(from buffer: AVAudioPCMBuffer) {
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return }

        var sum: Float = 0
        var peak: Float = 0

        // Handle float data
        if let floatData = buffer.floatChannelData {
            for i in 0..<frameCount {
                let sample = abs(floatData[0][i])
                sum += sample * sample
                peak = max(peak, sample)
            }
        }
        // Handle int16 data
        else if let int16Data = buffer.int16ChannelData {
            let scale: Float = 1.0 / Float(Int16.max)
            for i in 0..<frameCount {
                let sample = abs(Float(int16Data[0][i]) * scale)
                sum += sample * sample
                peak = max(peak, sample)
            }
        } else {
            // No valid audio data
            return
        }

        let rms = sqrt(sum / Float(frameCount))

        // Convert to dB
        let minDb: Float = -60.0
        let maxDb: Float = 0.0

        let rmsDb = rms > 0 ? 20 * log10(rms) : minDb
        let peakDb = peak > 0 ? 20 * log10(peak) : minDb

        // Normalize to 0-1 range
        let normalizedRms = (rmsDb - minDb) / (maxDb - minDb)
        let normalizedPeak = (peakDb - minDb) / (maxDb - minDb)

        let meter = AudioMeter(
            averagePower: Double(max(0, min(1, normalizedRms))),
            peakPower: Double(max(0, min(1, normalizedPeak)))
        )

        // Update on main thread - use synchronous dispatch for responsiveness
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            if !self.hasDetectedAudioInCurrentSession && meter.averagePower > 0.01 {
                self.hasDetectedAudioInCurrentSession = true
            }

            self.audioMeter = meter
            self.delegate?.audioCapture(self, didUpdateMeter: meter)
        }
    }

    // MARK: - Audio Level Monitoring

    private func startAudioLevelMonitoring() {
        audioLevelCheckTask = Task {
            let notificationChecks: [TimeInterval] = [5.0, 12.0]

            for delay in notificationChecks {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))

                if Task.isCancelled { return }

                if hasDetectedAudioInCurrentSession {
                    return
                }

                await MainActor.run {
                    NotificationManager.shared.showNotification(
                        title: "No Audio Detected",
                        type: .warning
                    )
                }
            }
        }
    }

    // MARK: - Cleanup

    private func cleanup() async {
        stopChunkTimer()
        audioLevelCheckTask?.cancel()
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        isCapturing = false
        deviceManager.isRecordingActive = false
        await mediaController.unmuteSystemAudio()
        await playbackController.resumeMedia()
    }

    deinit {
        chunkTimer?.cancel()
        audioLevelCheckTask?.cancel()
    }
}
