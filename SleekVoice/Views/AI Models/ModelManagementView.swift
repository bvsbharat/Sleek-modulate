import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

enum ModelFilter: String, CaseIterable, Identifiable {
    case recommended = "Recommended"
    case local = "Local"
    case cloud = "Cloud"
    case memory = "Memory"
    case custom = "Custom"
    var id: String { self.rawValue }
}

struct ModelManagementView: View {
    @ObservedObject var whisperState: WhisperState
    @State private var customModelToEdit: CustomCloudModel?
    @StateObject private var aiService = AIService()
    @StateObject private var customModelManager = CustomModelManager.shared
    @EnvironmentObject private var enhancementService: AIEnhancementService
    @EnvironmentObject private var fastinoMemoryService: FastinoMemoryService
    @Environment(\.modelContext) private var modelContext
    @StateObject private var whisperPrompt = WhisperPrompt()
    @ObservedObject private var warmupCoordinator = WhisperModelWarmupCoordinator.shared

    @State private var selectedFilter: ModelFilter = .recommended
    @State private var isShowingSettings = false
    
    // State for the unified alert
    @State private var isShowingDeleteAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var deleteActionClosure: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    defaultModelSection
                    languageNoteView
                }
                availableModelsSection
            }
            .padding(40)
        }
        .frame(minWidth: 600, minHeight: 500)
        .background(Color(NSColor.controlBackgroundColor))
        .alert(isPresented: $isShowingDeleteAlert) {
            Alert(
                title: Text(alertTitle),
                message: Text(alertMessage),
                primaryButton: .destructive(Text("Delete"), action: deleteActionClosure),
                secondaryButton: .cancel()
            )
        }
    }

    private var languageNoteView: some View {
        Group {
            if let model = whisperState.currentTranscriptionModel {
                if model.provider == .gemini || model.provider == .parakeet {
                    Text("Language is automatically detected by \(model.displayName)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
    
    private func getProviderIcon(_ provider: ModelProvider) -> String {
        switch provider {
        case .gemini: return "sparkle"
        case .groq: return "bolt.fill"
        case .elevenLabs: return "waveform"
        case .nativeApple: return "apple.logo"
        case .parakeet: return "bird.fill"
        case .local: return "desktopcomputer"
        default: return "cloud.fill"
        }
    }

    private var defaultModelSection: some View {
        HStack(spacing: 14) {
            // Provider icon
            if let model = whisperState.currentTranscriptionModel {
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.15))
                        .frame(width: 44, height: 44)
                    Image(systemName: getProviderIcon(model.provider))
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(.accentColor)
                }
            }

            // Model info
            VStack(alignment: .leading, spacing: 4) {
                Text(whisperState.currentTranscriptionModel?.displayName ?? "No model selected")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Color(.labelColor))

                if let model = whisperState.currentTranscriptionModel {
                    HStack(spacing: 12) {
                        HStack(spacing: 4) {
                            Image(systemName: "globe")
                                .font(.system(size: 11))
                            Text(model.isMultilingualModel ? "Multilingual" : "English")
                                .font(.system(size: 12))
                        }
                        .foregroundColor(Color(.secondaryLabelColor))

                        if let accuracy = getModelAccuracy(model) {
                            HStack(spacing: 4) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 11))
                                Text(String(format: "%.1f/10", accuracy * 10))
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .foregroundColor(.orange)
                        }

                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11))
                            Text("Active")
                                .font(.system(size: 12))
                        }
                        .foregroundColor(.green)
                    }
                }
            }

            Spacer()
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var currentLanguageText: String {
        guard let model = whisperState.currentTranscriptionModel else {
            return "No language"
        }
        if model.provider == .gemini || model.provider == .parakeet {
            return "Autodetected"
        }
        let selectedLang = UserDefaults.standard.string(forKey: "SelectedLanguage") ?? "en"
        if selectedLang == "auto" {
            return "Autodetected"
        }
        return model.supportedLanguages[selectedLang] ?? "English"
    }

    private func getModelAccuracy(_ model: any TranscriptionModel) -> Double? {
        if let localModel = model as? LocalModel {
            return localModel.accuracy
        } else if let cloudModel = model as? CloudModel {
            return cloudModel.accuracy
        } else if let parakeetModel = model as? ParakeetModel {
            return parakeetModel.accuracy
        }
        return nil
    }

    private func modelChip(emoji: String, text: String) -> some View {
        HStack(spacing: 6) {
            Text(emoji)
                .font(.system(size: 14))
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.primary.opacity(0.8))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.05))
        .cornerRadius(20)
    }

    private func accuracyChip(accuracy: Double) -> some View {
        // Accuracy is out of 10, so we need to fill dots proportionally
        // 5 dots = 10 points, each dot represents 2 points
        let filledDots = Int(round(accuracy / 2.0))

        return HStack(spacing: 6) {
            Text("Accuracy")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.primary.opacity(0.6))
            HStack(spacing: 2) {
                ForEach(0..<5) { index in
                    Circle()
                        .fill(index < filledDots ? Color.green : Color.gray.opacity(0.3))
                        .frame(width: 8, height: 8)
                }
            }
            Text(String(format: "%.1f", accuracy))
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.primary.opacity(0.8))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.05))
        .cornerRadius(20)
    }
    
    private var availableModelsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                // Modern compact pill switcher
                HStack(spacing: 12) {
                    ForEach(ModelFilter.allCases, id: \.self) { filter in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                selectedFilter = filter
                                isShowingSettings = false
                            }
                        }) {
                            Text(filter.rawValue)
                                .font(.system(size: 14, weight: selectedFilter == filter ? .semibold : .medium))
                                .foregroundColor(selectedFilter == filter ? .primary : .primary.opacity(0.7))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(
                                    CardBackground(isSelected: selectedFilter == filter, cornerRadius: 22)
                                )
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                
                Spacer()
                
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isShowingSettings.toggle()
                    }
                }) {
                    Image(systemName: "gear")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(isShowingSettings ? .accentColor : .primary.opacity(0.7))
                        .padding(12)
                        .background(
                            CardBackground(isSelected: isShowingSettings, cornerRadius: 22)
                        )
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.bottom, 12)
            
            if isShowingSettings {
                ModelSettingsView(whisperPrompt: whisperPrompt)
            } else if selectedFilter == .memory {
                // Memory configuration view
                FastinoMemoryConfigurationView(fastinoService: fastinoMemoryService)
            } else {
                VStack(spacing: 12) {
                    ForEach(filteredModels, id: \.id) { model in
                        let isWarming = (model as? LocalModel).map { localModel in
                            warmupCoordinator.isWarming(modelNamed: localModel.name)
                        } ?? false

                        ModelCardRowView(
                            model: model,
                            whisperState: whisperState, 
                            isDownloaded: whisperState.availableModels.contains { $0.name == model.name },
                            isCurrent: whisperState.currentTranscriptionModel?.name == model.name,
                            downloadProgress: whisperState.downloadProgress,
                            modelURL: whisperState.availableModels.first { $0.name == model.name }?.url,
                            isWarming: isWarming,
                            deleteAction: {
                                if let customModel = model as? CustomCloudModel {
                                    alertTitle = "Delete Custom Model"
                                    alertMessage = "Are you sure you want to delete the custom model '\(customModel.displayName)'?"
                                    deleteActionClosure = {
                                        customModelManager.removeCustomModel(withId: customModel.id)
                                        whisperState.refreshAllAvailableModels()
                                    }
                                    isShowingDeleteAlert = true
                                } else if let downloadedModel = whisperState.availableModels.first(where: { $0.name == model.name }) {
                                    alertTitle = "Delete Model"
                                    alertMessage = "Are you sure you want to delete the model '\(downloadedModel.name)'?"
                                    deleteActionClosure = {
                                        Task {
                                            await whisperState.deleteModel(downloadedModel)
                                        }
                                    }
                                    isShowingDeleteAlert = true
                                }
                            },
                            setDefaultAction: {
                                Task {
                                    await whisperState.setDefaultTranscriptionModel(model)
                                }
                            },
                            downloadAction: {
                                if let localModel = model as? LocalModel {
                                    Task { await whisperState.downloadModel(localModel) }
                                }
                            },
                            editAction: model.provider == .custom ? { customModel in
                                customModelToEdit = customModel
                            } : nil
                        )
                    }
                    
                    // Import button as a card at the end of the Local list
                    if selectedFilter == .local {
                        HStack(spacing: 8) {
                            Button(action: { presentImportPanel() }) {
                                HStack(spacing: 8) {
                                    Image(systemName: "square.and.arrow.down")
                                    Text("Import Local Model…")
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(16)
                                .background(CardBackground(isSelected: false))
                                .cornerRadius(10)
                            }
                            .buttonStyle(.plain)

                            InfoTip(
                                title: "Import local Whisper models",
                                message: "Add a custom fine-tuned whisper model to use with Slick. Select the downloaded .bin file.",
                                learnMoreURL: "https://example.com/docs/custom-local-whisper-models"
                            )
                            .help("Read more about custom local models")
                        }
                    }
                    
                    if selectedFilter == .custom {
                        // Add Custom Model Card at the bottom
                        AddCustomModelCardView(
                            customModelManager: customModelManager,
                            editingModel: customModelToEdit
                        ) {
                            // Refresh the models when a new custom model is added
                            whisperState.refreshAllAvailableModels()
                            customModelToEdit = nil // Clear editing state
                        }
                    }
                }
            }
        }
        .padding()
    }

    private var filteredModels: [any TranscriptionModel] {
        switch selectedFilter {
        case .recommended:
            return whisperState.allAvailableModels.filter {
                let recommendedNames = ["gemini-2.5-flash", "scribe_v2"]
                return recommendedNames.contains($0.name)
            }.sorted { model1, model2 in
                let recommendedOrder = ["gemini-2.5-flash", "scribe_v2"]
                let index1 = recommendedOrder.firstIndex(of: model1.name) ?? Int.max
                let index2 = recommendedOrder.firstIndex(of: model2.name) ?? Int.max
                return index1 < index2
            }
        case .local:
            return whisperState.allAvailableModels.filter { $0.provider == .nativeApple || $0.provider == .parakeet }
        case .cloud:
            let cloudModelNames = ["gemini-2.5-flash", "whisper-large-v3-turbo", "scribe_v2", "velma-2-stt-streaming"]
            return whisperState.allAvailableModels.filter { cloudModelNames.contains($0.name) }.sorted { model1, model2 in
                let cloudOrder = ["gemini-2.5-flash", "whisper-large-v3-turbo", "scribe_v2", "velma-2-stt-streaming"]
                let index1 = cloudOrder.firstIndex(of: model1.name) ?? Int.max
                let index2 = cloudOrder.firstIndex(of: model2.name) ?? Int.max
                return index1 < index2
            }
        case .memory:
            return [] // Memory tab shows configuration view, not models
        case .custom:
            return whisperState.allAvailableModels.filter { $0.provider == .custom }
        }
    }

    // MARK: - Import Panel
    private func presentImportPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.init(filenameExtension: "bin")!]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.resolvesAliases = true
        panel.title = "Select a Whisper ggml .bin model"
        if panel.runModal() == .OK, let url = panel.url {
            Task { @MainActor in
                await whisperState.importLocalModel(from: url)
            }
        }
    }
}
