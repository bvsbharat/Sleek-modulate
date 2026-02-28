import SwiftUI
import AppKit

// MARK: - Realtime Speed Options
enum RealtimeSpeed: String, CaseIterable {
    case ultraFast = "Ultra Fast"
    case fast = "Fast"
    case balanced = "Balanced"

    // Audio chunk duration - minimum 100ms for good transcription quality
    var chunkDurationMs: Int {
        switch self {
        case .ultraFast: return 100  // Same audio quality, faster text updates
        case .fast: return 100
        case .balanced: return 100
        }
    }

    // Text insertion debounce - this controls typing speed
    var debounceMs: Int {
        switch self {
        case .ultraFast: return 15   // Very fast text updates
        case .fast: return 30        // Smooth text updates
        case .balanced: return 60    // Slower, more stable
        }
    }

    var description: String {
        switch self {
        case .ultraFast: return "Fastest text display"
        case .fast: return "Recommended"
        case .balanced: return "Most stable"
        }
    }

    static func fromString(_ value: String) -> RealtimeSpeed {
        return RealtimeSpeed(rawValue: value) ?? .fast
    }
}

// MARK: - Cloud Model Card View
struct CloudModelCardView: View {
    let model: CloudModel
    let isCurrent: Bool
    var setDefaultAction: () -> Void

    @EnvironmentObject private var whisperState: WhisperState
    @StateObject private var aiService = AIService()
    @State private var isExpanded = false
    @State private var apiKey = ""
    @State private var isVerifying = false
    @State private var verificationStatus: VerificationStatus = .none
    @State private var isConfiguredState: Bool = false
    @State private var verificationError: String? = nil

    enum VerificationStatus {
        case none, verifying, success, failure
    }

    private var isConfigured: Bool {
        guard let savedKey = UserDefaults.standard.string(forKey: "\(providerKey)APIKey") else {
            return false
        }
        return !savedKey.isEmpty
    }

    private var providerKey: String {
        switch model.provider {
        case .groq:
            return "GROQ"
        case .elevenLabs:
            return "ElevenLabs"
        case .deepgram:
            return "Deepgram"
        case .mistral:
            return "Mistral"
        case .gemini:
            return "Gemini"
        case .soniox:
            return "Soniox"
        case .modulate:
            return "Modulate"
        default:
            return model.provider.rawValue
        }
    }

    private var providerIcon: String {
        switch model.provider {
        case .gemini: return "sparkle"
        case .groq: return "bolt.fill"
        case .elevenLabs: return "waveform"
        case .modulate: return "waveform.circle"
        default: return "cloud.fill"
        }
    }

    private var accuracyScore: String {
        let score = model.accuracy * 10
        return String(format: "%.1f/10", score)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Compact main row
            HStack(spacing: 12) {
                // Provider icon
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.15))
                        .frame(width: 36, height: 36)
                    Image(systemName: providerIcon)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.accentColor)
                }

                // Model info
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(model.displayName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color(.labelColor))

                        if isCurrent {
                            Text("Default")
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color.accentColor))
                                .foregroundColor(.white)
                        }
                    }

                    Text(model.description)
                        .font(.system(size: 11))
                        .foregroundColor(Color(.secondaryLabelColor))
                        .lineLimit(1)
                }

                Spacer()

                // Action
                if isConfiguredState && !isCurrent {
                    Button(action: setDefaultAction) {
                        Text("Set as Default")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                } else if !isConfiguredState {
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isExpanded.toggle()
                        }
                    }) {
                        Text("Configure")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.accentColor))
                    }
                    .buttonStyle(.plain)
                }

                // More menu
                if isConfiguredState {
                    Menu {
                        Button {
                            clearAPIKey()
                        } label: {
                            Label("Remove API Key", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 16))
                            .foregroundColor(Color(.secondaryLabelColor))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 24, height: 24)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            // Compact metadata row
            HStack(spacing: 16) {
                metadataItem(icon: "globe", text: model.language)
                metadataItem(icon: "star.fill", text: accuracyScore)
                if isConfiguredState {
                    metadataItem(icon: "checkmark.circle.fill", text: "Ready", color: .green)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)

            // Expandable configuration section
            if isExpanded {
                Divider()
                    .padding(.horizontal, 14)

                configurationSection
                    .padding(14)
            }

            // Realtime mode section for ElevenLabs
            if model.provider == .elevenLabs && isConfiguredState {
                Divider()
                    .padding(.horizontal, 14)

                realtimeModeSection
                    .padding(14)
            }
        }
        .background(CardBackground(isSelected: isCurrent, useAccentGradientWhenSelected: isCurrent))
        .onAppear {
            loadSavedAPIKey()
            isConfiguredState = isConfigured
        }
    }

    private func metadataItem(icon: String, text: String, color: Color = Color(.secondaryLabelColor)) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundColor(color)
            Text(text)
                .font(.system(size: 11))
                .foregroundColor(color)
        }
    }

    private var configurationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                SecureField("Enter \(model.provider.rawValue) API key", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .disabled(isVerifying)

                Button(action: verifyAPIKey) {
                    HStack(spacing: 4) {
                        if isVerifying {
                            ProgressView()
                                .scaleEffect(0.6)
                                .frame(width: 10, height: 10)
                        } else {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        Text(isVerifying ? "..." : "Save")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(verificationStatus == .success ? Color.green : Color.accentColor))
                }
                .buttonStyle(.plain)
                .disabled(apiKey.isEmpty || isVerifying)
            }

            if verificationStatus == .failure {
                Text(verificationError ?? "Verification failed")
                    .font(.system(size: 10))
                    .foregroundColor(.red)
            }
        }
    }

    // MARK: - Realtime Mode Section (ElevenLabs only)
    @State private var isRealtimeModeEnabled: Bool = UserDefaults.standard.bool(forKey: "ElevenLabsRealtimeModeEnabled")
    @State private var realtimeSpeed: RealtimeSpeed = RealtimeSpeed.fromString(UserDefaults.standard.string(forKey: "RealtimeSpeed") ?? "Fast")

    private var realtimeModeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Text("Realtime Mode")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(.labelColor))

                    Text("Beta")
                        .font(.system(size: 9, weight: .semibold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.orange))
                        .foregroundColor(.white)
                }
                Spacer()
                Toggle("", isOn: $isRealtimeModeEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                    .onChange(of: isRealtimeModeEnabled) { _, newValue in
                        UserDefaults.standard.set(newValue, forKey: "ElevenLabsRealtimeModeEnabled")
                    }
            }

            Text("Live transcription as you speak. May have occasional errors or delays.")
                .font(.system(size: 10))
                .foregroundColor(Color(.tertiaryLabelColor))

            if isRealtimeModeEnabled {
                Picker("Speed", selection: $realtimeSpeed) {
                    ForEach(RealtimeSpeed.allCases, id: \.self) { speed in
                        Text(speed.rawValue).tag(speed)
                    }
                }
                .pickerStyle(.segmented)
                .controlSize(.small)
                .onChange(of: realtimeSpeed) { _, newValue in
                    UserDefaults.standard.set(newValue.rawValue, forKey: "RealtimeSpeed")
                    UserDefaults.standard.set(newValue.chunkDurationMs, forKey: "RealtimeChunkDurationMs")
                    UserDefaults.standard.set(newValue.debounceMs, forKey: "RealtimeDebounceMs")
                }
            }
        }
    }
    
    private func loadSavedAPIKey() {
        if let savedKey = UserDefaults.standard.string(forKey: "\(providerKey)APIKey") {
            apiKey = savedKey
            verificationStatus = .success
        }
    }
    
    private func verifyAPIKey() {
        guard !apiKey.isEmpty else { return }
        
        isVerifying = true
        verificationStatus = .verifying
        
        switch model.provider {
        case .groq:
            aiService.selectedProvider = .groq
        case .elevenLabs:
            aiService.selectedProvider = .elevenLabs
        case .deepgram:
            aiService.selectedProvider = .deepgram
        case .mistral:
            aiService.selectedProvider = .mistral
        case .gemini:
            aiService.selectedProvider = .gemini
        case .soniox:
            aiService.selectedProvider = .soniox
        case .modulate:
            aiService.selectedProvider = .modulate
        default:
            // This case should ideally not be hit for cloud models in this view
            print("Warning: verifyAPIKey called for unsupported provider \(model.provider.rawValue)")
            isVerifying = false
            verificationStatus = .failure
            return
        }
        
        aiService.saveAPIKey(apiKey) { isValid, errorMessage in
            DispatchQueue.main.async {
                self.isVerifying = false
                if isValid {
                    self.verificationStatus = .success
                    self.verificationError = nil
                    // Save the API key
                    UserDefaults.standard.set(self.apiKey, forKey: "\(self.providerKey)APIKey")
                    self.isConfiguredState = true
                    
                    // Collapse the configuration section after successful verification
                    withAnimation(.easeInOut(duration: 0.3)) {
                        self.isExpanded = false
                    }
                } else {
                    self.verificationStatus = .failure
                    self.verificationError = errorMessage
                }
                
                // Restore original provider
                // aiService.selectedProvider = originalProvider // This line was removed as per the new_code
            }
        }
    }
    
    private func clearAPIKey() {
        UserDefaults.standard.removeObject(forKey: "\(providerKey)APIKey")
        apiKey = ""
        verificationStatus = .none
        verificationError = nil
        isConfiguredState = false
        
        // If this model is currently the default, clear it
        if isCurrent {
            Task {
                await MainActor.run {
                    whisperState.currentTranscriptionModel = nil
                    UserDefaults.standard.removeObject(forKey: "CurrentTranscriptionModel")
                }
            }
        }
        
        withAnimation(.easeInOut(duration: 0.3)) {
            isExpanded = false
        }
    }
}
