import Foundation
import Combine

/// GlobalStatsCache maintains cumulative statistics that persist even when transcription history is deleted.
/// It tracks total sessions, words transcribed, and calculates WPM from all-time data.
@MainActor
class GlobalStatsCache: ObservableObject {
    static let shared = GlobalStatsCache()

    // MARK: - Published Properties (Global cumulative stats)
    @Published private(set) var totalSessions: Int {
        didSet { UserDefaults.standard.set(totalSessions, forKey: Keys.totalSessions) }
    }

    @Published private(set) var totalWords: Int {
        didSet { UserDefaults.standard.set(totalWords, forKey: Keys.totalWords) }
    }

    @Published private(set) var totalRecordingDuration: TimeInterval {
        didSet { UserDefaults.standard.set(totalRecordingDuration, forKey: Keys.totalRecordingDuration) }
    }

    // MARK: - Computed Properties
    var averageWPM: Int {
        guard totalRecordingDuration > 0 else { return 0 }
        return Int(Double(totalWords) / (totalRecordingDuration / 60.0))
    }

    var formattedWords: String {
        let doubleValue = Double(totalWords)
        if doubleValue >= 1000 {
            return String(format: "%.1fK", doubleValue / 1000)
        }
        return "\(totalWords)"
    }

    // MARK: - UserDefaults Keys
    private enum Keys {
        static let totalSessions = "GlobalStats_TotalSessions"
        static let totalWords = "GlobalStats_TotalWords"
        static let totalRecordingDuration = "GlobalStats_TotalRecordingDuration"
    }

    // MARK: - Initialization
    private init() {
        // Load persisted values from UserDefaults
        self.totalSessions = UserDefaults.standard.integer(forKey: Keys.totalSessions)
        self.totalWords = UserDefaults.standard.integer(forKey: Keys.totalWords)
        self.totalRecordingDuration = UserDefaults.standard.double(forKey: Keys.totalRecordingDuration)
    }

    // MARK: - Public Methods

    /// Record a new transcription session. Call this when a transcription completes.
    /// - Parameters:
    ///   - text: The transcribed text
    ///   - duration: Recording duration in seconds
    func recordTranscription(text: String, duration: TimeInterval) {
        let wordCount = text.split(separator: " ").count

        totalSessions += 1
        totalWords += wordCount
        totalRecordingDuration += duration

        // Post notification for any listeners
        NotificationCenter.default.post(name: .globalStatsUpdated, object: nil)
    }

    /// Reset all statistics (use with caution - typically for debugging or user request)
    func resetStats() {
        totalSessions = 0
        totalWords = 0
        totalRecordingDuration = 0

        NotificationCenter.default.post(name: .globalStatsUpdated, object: nil)
    }
}

// MARK: - Notification Extension
extension Notification.Name {
    static let globalStatsUpdated = Notification.Name("globalStatsUpdated")
}
