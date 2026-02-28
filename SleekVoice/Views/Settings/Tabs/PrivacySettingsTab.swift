import SwiftUI
import SwiftData

struct PrivacySettingsTab: View {
    @EnvironmentObject private var whisperState: WhisperState
    @EnvironmentObject private var enhancementService: AIEnhancementService
    @EnvironmentObject private var hotkeyManager: HotkeyManager
    @EnvironmentObject private var menuBarManager: MenuBarManager

    // Audio cleanup settings
    @AppStorage("IsTranscriptionCleanupEnabled") private var isTranscriptionCleanupEnabled = false
    @AppStorage("TranscriptionRetentionMinutes") private var transcriptionRetentionMinutes = 24 * 60
    @AppStorage("IsAudioCleanupEnabled") private var isAudioCleanupEnabled = false
    @AppStorage("AudioRetentionPeriod") private var audioRetentionPeriod = 7

    @State private var isPerformingCleanup = false
    @State private var isShowingConfirmation = false
    @State private var cleanupInfo: (fileCount: Int, totalSize: Int64, transcriptions: [Transcription]) = (0, 0, [])
    @State private var showResultAlert = false
    @State private var cleanupResult: (deletedCount: Int, errorCount: Int) = (0, 0)
    @State private var showTranscriptCleanupResult = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // MARK: - Intro
                Text("Control how SleekVoice handles your transcription data and audio recordings for privacy and storage management.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 40)
                    .padding(.top, 20)
                    .padding(.bottom, 8)

                // MARK: - Transcript Cleanup Section
                SettingsSectionHeader(title: "Transcript Cleanup")

                SettingsCard {
                    SettingsRow(title: "Auto-delete Transcript History", description: "Automatically remove old transcripts") {
                        Toggle("", isOn: $isTranscriptionCleanupEnabled)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }

                    if isTranscriptionCleanupEnabled {
                        SettingsDivider()

                        HStack {
                            Text("Delete transcripts older than")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.primary)

                            Spacer()

                            Picker("", selection: $transcriptionRetentionMinutes) {
                                Text("Immediately").tag(0)
                                Text("1 hour").tag(60)
                                Text("1 day").tag(24 * 60)
                                Text("3 days").tag(3 * 24 * 60)
                                Text("7 days").tag(7 * 24 * 60)
                            }
                            .pickerStyle(.menu)
                            .frame(width: 130)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .transition(.opacity.combined(with: .move(edge: .top)))

                        SettingsDivider()

                        HStack {
                            Text("Manual Cleanup")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.primary)

                            Spacer()

                            SettingsButton(title: "Run Cleanup Now", icon: "trash.circle") {
                                Task {
                                    await TranscriptionAutoCleanupService.shared.runManualCleanup(modelContext: whisperState.modelContext)
                                    await MainActor.run {
                                        showTranscriptCleanupResult = true
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                // MARK: - Audio Cleanup Section
                if !isTranscriptionCleanupEnabled {
                    SettingsSectionHeader(title: "Audio File Cleanup")

                    SettingsCard {
                        SettingsRow(title: "Enable Automatic Audio Cleanup", description: "Delete old audio files while keeping transcripts") {
                            Toggle("", isOn: $isAudioCleanupEnabled)
                                .toggleStyle(.switch)
                                .labelsHidden()
                        }

                        if isAudioCleanupEnabled {
                            SettingsDivider()

                            HStack {
                                Text("Keep audio files for")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.primary)

                                Spacer()

                                Picker("", selection: $audioRetentionPeriod) {
                                    Text("1 day").tag(1)
                                    Text("3 days").tag(3)
                                    Text("7 days").tag(7)
                                    Text("14 days").tag(14)
                                    Text("30 days").tag(30)
                                }
                                .pickerStyle(.menu)
                                .frame(width: 110)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .transition(.opacity.combined(with: .move(edge: .top)))

                            SettingsDivider()

                            HStack {
                                Text("Manual Cleanup")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.primary)

                                Spacer()

                                Button(action: {
                                    Task {
                                        await MainActor.run {
                                            isPerformingCleanup = true
                                        }

                                        let info = await AudioCleanupManager.shared.getCleanupInfo(modelContext: whisperState.modelContext)

                                        await MainActor.run {
                                            cleanupInfo = info
                                            isPerformingCleanup = false
                                            isShowingConfirmation = true
                                        }
                                    }
                                }) {
                                    HStack(spacing: 6) {
                                        if isPerformingCleanup {
                                            ProgressView()
                                                .controlSize(.small)
                                        } else {
                                            Image(systemName: "arrow.clockwise")
                                                .font(.system(size: 11))
                                        }
                                        Text(isPerformingCleanup ? "Analyzing..." : "Run Cleanup Now")
                                            .font(.system(size: 12, weight: .medium))
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color(NSColor.controlBackgroundColor))
                                    .cornerRadius(6)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .disabled(isPerformingCleanup)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                }

                // MARK: - Data Management Section
                SettingsSectionHeader(title: "Data Management")

                Text("Export your custom prompts, power modes, word replacements, keyboard shortcuts, and app preferences to a backup file. API keys are not included in the export.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 40)
                    .padding(.bottom, 14)

                SettingsCard {
                    HStack(spacing: 12) {
                        Button {
                            ImportExportService.shared.importSettings(
                                enhancementService: enhancementService,
                                whisperPrompt: whisperState.whisperPrompt,
                                hotkeyManager: hotkeyManager,
                                menuBarManager: menuBarManager,
                                mediaController: MediaController.shared,
                                playbackController: PlaybackController.shared,
                                soundManager: SoundManager.shared,
                                whisperState: whisperState
                            )
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.down.doc")
                                    .font(.system(size: 11))
                                Text("Import Settings...")
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            ImportExportService.shared.exportSettings(
                                enhancementService: enhancementService,
                                whisperPrompt: whisperState.whisperPrompt,
                                hotkeyManager: hotkeyManager,
                                menuBarManager: menuBarManager,
                                mediaController: MediaController.shared,
                                playbackController: PlaybackController.shared,
                                soundManager: SoundManager.shared,
                                whisperState: whisperState
                            )
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.doc")
                                    .font(.system(size: 11))
                                Text("Export Settings...")
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }

                Spacer()
                    .frame(height: 32)
            }
            .animation(.easeInOut(duration: 0.25), value: isTranscriptionCleanupEnabled)
            .animation(.easeInOut(duration: 0.25), value: isAudioCleanupEnabled)
        }
        .background(Color(NSColor.windowBackgroundColor))
        .onChange(of: isTranscriptionCleanupEnabled) { _, newValue in
            if newValue {
                AudioCleanupManager.shared.stopAutomaticCleanup()
            } else if isAudioCleanupEnabled {
                AudioCleanupManager.shared.startAutomaticCleanup(modelContext: whisperState.modelContext)
            }
        }
        .alert("Transcript Cleanup", isPresented: $showTranscriptCleanupResult) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Cleanup triggered. Old transcripts are cleaned up according to your retention setting.")
        }
        .alert("Audio Cleanup", isPresented: $isShowingConfirmation) {
            Button("Cancel", role: .cancel) { }

            if cleanupInfo.fileCount > 0 {
                Button("Delete \(cleanupInfo.fileCount) Files", role: .destructive) {
                    Task {
                        await MainActor.run {
                            isPerformingCleanup = true
                        }

                        let result = await AudioCleanupManager.shared.runCleanupForTranscriptions(
                            modelContext: whisperState.modelContext,
                            transcriptions: cleanupInfo.transcriptions
                        )

                        await MainActor.run {
                            cleanupResult = result
                            isPerformingCleanup = false
                            showResultAlert = true
                        }
                    }
                }
            }
        } message: {
            if cleanupInfo.fileCount > 0 {
                Text("This will delete \(cleanupInfo.fileCount) audio files older than \(audioRetentionPeriod) day\(audioRetentionPeriod > 1 ? "s" : ""). Total size to be freed: \(AudioCleanupManager.shared.formatFileSize(cleanupInfo.totalSize)). The text transcripts will be preserved.")
            } else {
                Text("No audio files found that are older than \(audioRetentionPeriod) day\(audioRetentionPeriod > 1 ? "s" : "").")
            }
        }
        .alert("Cleanup Complete", isPresented: $showResultAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            if cleanupResult.errorCount > 0 {
                Text("Successfully deleted \(cleanupResult.deletedCount) audio files. Failed to delete \(cleanupResult.errorCount) files.")
            } else {
                Text("Successfully deleted \(cleanupResult.deletedCount) audio files.")
            }
        }
    }
}
