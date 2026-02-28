import SwiftUI

struct OnboardingModelDownloadView: View {
    @Binding var hasCompletedOnboarding: Bool
    @EnvironmentObject private var whisperState: WhisperState
    @State private var scale: CGFloat = 0.8
    @State private var opacity: CGFloat = 0
    @State private var isDownloading = false
    @State private var isModelSet = false
    @State private var showTutorial = false
    
    // Cloud Model State
    @State private var selectedModelType: ModelType = .local
    @State private var selectedCloudProvider: ModelProvider = .groq
    @State private var apiKey: String = ""
    @State private var selectedCloudModel: (any TranscriptionModel)?
    @State private var showApiKey = false
    
    private enum ModelType: String, CaseIterable {
        case local = "Local Model"
        case cloud = "Cloud Model"
    }
    
    private let turboModel = PredefinedModels.models.first { $0.name == "ggml-large-v3-turbo-q5_0" } as! LocalModel
    
    var body: some View {
        ZStack {
            GeometryReader { geometry in
                // Reusable background
                OnboardingBackgroundView()
                
                VStack(spacing: 30) {
                    // Model icon and title
                    VStack(spacing: 20) {
                        // Model icon
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.15))
                                .frame(width: 80, height: 80)

                            if isModelSet {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(.white)
                                    .transition(.scale.combined(with: .opacity))
                            } else {
                                Image(systemName: selectedModelType == .local ? "brain" : "cloud.fill")
                                    .font(.system(size: 32))
                                    .foregroundColor(.white)
                            }
                        }
                        .scaleEffect(scale)
                        .opacity(opacity)

                        // Title and description
                        VStack(spacing: 8) {
                            Text("Select AI Model")
                                .font(.system(size: 24, weight: .bold, design: .serif))
                                .foregroundColor(.white)

                            Text("Choose between a local model for privacy or a cloud provider for speed.")
                                .font(.system(size: 16, weight: .regular))
                                .foregroundColor(.white.opacity(0.8))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                        .scaleEffect(scale)
                        .opacity(opacity)
                    }
                    
                    // Model Selection Card
                    VStack(alignment: .leading, spacing: 20) {
                        // Model Type Picker
                        Picker("Model Type", selection: $selectedModelType) {
                            ForEach(ModelType.allCases, id: \.self) { type in
                                Text(type.rawValue).tag(type)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        
                        if selectedModelType == .local {
                            localModelView
                        } else {
                            cloudModelView
                        }
                    }
                    .padding(24)
                    .frame(width: min(geometry.size.width * 0.7, 450))
                    .background(Color.black.opacity(0.2))
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    )
                    .scaleEffect(scale)
                    .opacity(opacity)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: selectedModelType)
                    
                    // Action buttons
                    VStack(spacing: 16) {
                        Button(action: handleAction) {
                            Text(getButtonTitle())
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.black)
                                .frame(width: 200, height: 50)
                                .background(Color(hex: "F5C846"))
                                .cornerRadius(25)
                        }
                        .buttonStyle(ScaleButtonStyle())
                        .disabled(isDownloading || (selectedModelType == .cloud && apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))

                        if !isModelSet {
                            SkipButton(text: "Skip for now", darkText: false) {
                                withAnimation {
                                    showTutorial = true
                                }
                            }
                        }
                    }
                    .opacity(opacity)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
            }
            
            if showTutorial {
                OnboardingTutorialView(hasCompletedOnboarding: $hasCompletedOnboarding)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .onAppear {
            animateIn()
            checkModelStatus()
            // Pre-select cloud model if available
            updateSelectedCloudModel()
        }
        .onChange(of: selectedCloudProvider) { _ in
            updateSelectedCloudModel()
            loadApiKey()
        }
    }
    
    private var localModelView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Model name and details
            VStack(alignment: .center, spacing: 8) {
                Text(turboModel.displayName)
                    .font(.headline)
                    .foregroundColor(.white)
                Text("\(turboModel.size) • \(turboModel.language)")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))
            }
            .frame(maxWidth: .infinity)

            Divider()
                .background(Color.white.opacity(0.2))
            
            // Performance indicators
            HStack(spacing: 20) {
                performanceIndicator(label: "Speed", value: turboModel.speed)
                performanceIndicator(label: "Accuracy", value: turboModel.accuracy)
                ramUsageLabel(gb: turboModel.ramUsage)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            
            // Download progress
            if isDownloading {
                DownloadProgressView(
                    modelName: turboModel.name,
                    downloadProgress: whisperState.downloadProgress
                )
                .transition(.opacity)
            }
        }
    }
    
    private var cloudModelView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Provider Selection
            VStack(alignment: .leading, spacing: 8) {
                Text("Provider")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))

                Menu {
                    ForEach([ModelProvider.groq, .elevenLabs, .deepgram, .mistral, .gemini, .soniox], id: \.self) { provider in
                        Button(action: { selectedCloudProvider = provider }) {
                            HStack {
                                Text(provider.rawValue)
                                if selectedCloudProvider == provider {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack {
                        Text(selectedCloudProvider.rawValue)
                            .foregroundColor(.white)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .padding(12)
                    .background(Color.white.opacity(0.15))
                    .cornerRadius(8)
                }
                .menuStyle(.borderlessButton)
            }

            // API Key Input
            VStack(alignment: .leading, spacing: 8) {
                Text("API Key")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))

                HStack {
                    if showApiKey {
                        TextField("Enter API Key", text: $apiKey)
                            .textFieldStyle(.plain)
                    } else {
                        SecureField("Enter API Key", text: $apiKey)
                            .textFieldStyle(.plain)
                    }

                    Button(action: { showApiKey.toggle() }) {
                        Image(systemName: showApiKey ? "eye.slash" : "eye")
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(Color.white.opacity(0.15))
                .cornerRadius(8)
                .foregroundColor(.white)
            }

            // Model Selection
            VStack(alignment: .leading, spacing: 8) {
                Text("Model")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))

                Menu {
                    ForEach(availableCloudModels, id: \.id) { model in
                        Button(action: { selectedCloudModel = model }) {
                            HStack {
                                Text(model.displayName)
                                if selectedCloudModel?.id == model.id {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack {
                        Text(selectedCloudModel?.displayName ?? "Select Model")
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .padding(12)
                    .background(Color.white.opacity(0.15))
                    .cornerRadius(8)
                }
                .menuStyle(.borderlessButton)
            }
        }
    }
    
    private var availableCloudModels: [any TranscriptionModel] {
        PredefinedModels.models.filter { $0.provider == selectedCloudProvider }
    }
    
    private func updateSelectedCloudModel() {
        if let firstModel = availableCloudModels.first {
            selectedCloudModel = firstModel
        }
    }
    
    private func loadApiKey() {
        let key = apiKeyKey(for: selectedCloudProvider)
        apiKey = UserDefaults.standard.string(forKey: key) ?? ""
    }
    
    private func saveApiKey() {
        let key = apiKeyKey(for: selectedCloudProvider)
        UserDefaults.standard.set(apiKey, forKey: key)
    }
    
    private func apiKeyKey(for provider: ModelProvider) -> String {
        switch provider {
        case .groq: return "GROQAPIKey"
        case .elevenLabs: return "ElevenLabsAPIKey"
        case .deepgram: return "DeepgramAPIKey"
        case .mistral: return "MistralAPIKey"
        case .gemini: return "GeminiAPIKey"
        case .soniox: return "SonioxAPIKey"
        default: return ""
        }
    }
    
    private func animateIn() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
            scale = 1
            opacity = 1
        }
    }
    
    private func checkModelStatus() {
        if selectedModelType == .local {
            if whisperState.availableModels.contains(where: { $0.name == turboModel.name }) {
                isModelSet = whisperState.currentTranscriptionModel?.name == turboModel.name
            } else {
                isModelSet = false
            }
        } else {
            // specific logic for cloud model check if needed
            isModelSet = false
        }
    }
    
    private func handleAction() {
        if selectedModelType == .cloud {
            guard !apiKey.isEmpty, let model = selectedCloudModel else { return }
            
            // Save API Key
            saveApiKey()
            
            // Set Model
            Task {
                await whisperState.setDefaultTranscriptionModel(model)
                withAnimation {
                    isModelSet = true
                    showTutorial = true
                }
            }
            return
        }

        if isModelSet {
            withAnimation {
                showTutorial = true
            }
        } else if whisperState.availableModels.contains(where: { $0.name == turboModel.name }) {
            if let modelToSet = whisperState.allAvailableModels.first(where: { $0.name == turboModel.name }) {
                Task {
                    await whisperState.setDefaultTranscriptionModel(modelToSet)
                    withAnimation {
                        isModelSet = true
                    }
                }
            }
        } else {
            withAnimation {
                isDownloading = true
            }
            Task {
                await whisperState.downloadModel(turboModel)
                if let modelToSet = whisperState.allAvailableModels.first(where: { $0.name == turboModel.name }) {
                    await whisperState.setDefaultTranscriptionModel(modelToSet)
                    withAnimation {
                        isModelSet = true
                        isDownloading = false
                    }
                }
            }
        }
    }
    
    private func getButtonTitle() -> String {
        if selectedModelType == .cloud {
            return "Save & Continue"
        }
        
        if isModelSet {
            return "Continue"
        } else if isDownloading {
            return "Downloading..."
        } else if whisperState.availableModels.contains(where: { $0.name == turboModel.name }) {
            return "Set as Default"
        } else {
            return "Download Model"
        }
    }
    
    private func performanceIndicator(label: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundColor(.white.opacity(0.7))

            HStack(spacing: 4) {
                ForEach(0..<5) { index in
                    Circle()
                        .fill(Double(index) / 5.0 <= value ? Color(hex: "F5C846") : Color.white.opacity(0.2))
                        .frame(width: 6, height: 6)
                }
            }
        }
    }

    private func ramUsageLabel(gb: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("RAM")
                .font(.caption)
                .foregroundColor(.white.opacity(0.7))

            Text(String(format: "%.1f GB", gb))
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
        }
    }
}

