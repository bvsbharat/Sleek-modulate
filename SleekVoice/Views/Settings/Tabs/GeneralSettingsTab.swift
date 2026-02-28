import SwiftUI
import LaunchAtLogin

struct GeneralSettingsTab: View {
    @EnvironmentObject private var updaterViewModel: UpdaterViewModel
    @EnvironmentObject private var menuBarManager: MenuBarManager
    @EnvironmentObject private var whisperState: WhisperState
    @ObservedObject private var soundManager = SoundManager.shared
    @ObservedObject private var mediaController = MediaController.shared
    @ObservedObject private var playbackController = PlaybackController.shared
    @ObservedObject private var powerModeManager = PowerModeManager.shared

    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true
    @AppStorage("autoUpdateCheck") private var autoUpdateCheck = true
    @AppStorage("powerModeUIFlag") private var powerModeUIFlag = false
    @AppStorage(PowerModeDefaults.autoRestoreKey) private var powerModeAutoRestoreEnabled = false
    @AppStorage("isExperimentalFeaturesEnabled") private var isExperimentalFeaturesEnabled = false

    @State private var showResetOnboardingAlert = false
    @State private var showDisableAlert = false
    @State private var isCustomSoundsExpanded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // MARK: - Appearance Section
                SettingsSectionHeader(title: "Appearance")

                SettingsCard {
                    SettingsRow(title: "Theme") {
                        Picker("", selection: Binding(
                            get: { ThemeManager.shared.currentTheme },
                            set: { ThemeManager.shared.currentTheme = $0 }
                        )) {
                            ForEach(ThemeManager.Theme.allCases, id: \.self) { theme in
                                HStack {
                                    Image(systemName: theme.icon)
                                    Text(theme.rawValue)
                                }
                                .tag(theme)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 220)
                    }

                    SettingsDivider()

                    SettingsRow(title: "Recorder Style", description: "Choose how the recorder appears on your screen") {
                        Picker("", selection: $whisperState.recorderType) {
                            Text("Notch").tag("notch")
                            Text("Mini").tag("mini")
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 140)
                    }

                    SettingsDivider()

                    SettingsRow(title: "Hide Dock Icon", description: "Run SleekVoice from menu bar only") {
                        Toggle("", isOn: $menuBarManager.isMenuBarOnly)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                }

                // MARK: - Startup Section
                SettingsSectionHeader(title: "Startup & Updates")

                SettingsCard {
                    SettingsRow(title: "Launch at Login") {
                        LaunchAtLogin.Toggle("")
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }

                    SettingsDivider()

                    SettingsRow(title: "Automatic Update Checks") {
                        Toggle("", isOn: $autoUpdateCheck)
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .onChange(of: autoUpdateCheck) { _, newValue in
                                updaterViewModel.toggleAutoUpdates(newValue)
                            }
                    }

                    SettingsDivider()

                    SettingsRow(title: "Check for Updates") {
                        SettingsButton(title: "Check Now", icon: "arrow.clockwise") {
                            updaterViewModel.checkForUpdates()
                        }
                    }

                    SettingsDivider()

                    SettingsRow(title: "Reset Onboarding", description: "Show the introduction screens again") {
                        SettingsButton(title: "Reset") {
                            showResetOnboardingAlert = true
                        }
                    }
                }

                // MARK: - Recording Feedback Section
                SettingsSectionHeader(title: "Recording Feedback")

                SettingsCard {
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Sound Feedback")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.primary)
                            Text("Play sounds when recording starts and stops")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        if soundManager.isEnabled {
                            Button(action: {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    isCustomSoundsExpanded.toggle()
                                }
                            }) {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.secondary)
                                    .rotationEffect(.degrees(isCustomSoundsExpanded ? 90 : 0))
                            }
                            .buttonStyle(.plain)
                        }

                        Toggle("", isOn: $soundManager.isEnabled)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    if soundManager.isEnabled && isCustomSoundsExpanded {
                        SettingsDivider()
                        CustomSoundSettingsView()
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    SettingsDivider()

                    SettingsRow(title: "Mute System Audio", description: "Automatically mute during recording") {
                        Toggle("", isOn: $mediaController.isSystemMuteEnabled)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }

                    SettingsDivider()

                    SettingsRow(title: "Preserve Clipboard", description: "Keep transcript in clipboard after pasting") {
                        Toggle("", isOn: Binding(
                            get: { UserDefaults.standard.bool(forKey: "preserveTranscriptInClipboard") },
                            set: { UserDefaults.standard.set($0, forKey: "preserveTranscriptInClipboard") }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                    }
                }

                // MARK: - Paste Method Section
                SettingsSectionHeader(title: "Paste Method")

                SettingsCard {
                    SettingsRow(title: "Use AppleScript Paste", description: "Enable if you have a non-standard keyboard layout") {
                        Toggle("", isOn: Binding(
                            get: { UserDefaults.standard.bool(forKey: "UseAppleScriptPaste") },
                            set: { UserDefaults.standard.set($0, forKey: "UseAppleScriptPaste") }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                    }
                }

                // MARK: - Power Mode Section
                SettingsSectionHeader(title: "Power Mode")

                SettingsCard {
                    SettingsRowWithTip(
                        title: "Enable Power Mode",
                        description: "Automatically apply custom configurations based on the active app or website",
                        tipTitle: "Power Mode",
                        tipMessage: "When enabled, SleekVoice can automatically switch enhancement prompts and transcription settings based on which app or website you're using."
                    ) {
                        Toggle("", isOn: powerModeToggleBinding)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }

                    if powerModeUIFlag {
                        SettingsDivider()

                        SettingsRowWithTip(
                            title: "Auto-Restore Preferences",
                            tipTitle: "Auto-Restore Preferences",
                            tipMessage: "After each recording session, revert enhancement and transcription preferences to whatever was configured before Power Mode was activated."
                        ) {
                            Toggle("", isOn: $powerModeAutoRestoreEnabled)
                                .toggleStyle(.switch)
                                .labelsHidden()
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                // MARK: - Experimental Features Section
                SettingsSectionHeader(title: "Experimental")

                SettingsCard {
                    SettingsRow(title: "Enable Experimental Features", description: "Features that might be unstable or buggy") {
                        Toggle("", isOn: $isExperimentalFeaturesEnabled)
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .onChange(of: isExperimentalFeaturesEnabled) { _, newValue in
                                if !newValue {
                                    playbackController.isPauseMediaEnabled = false
                                }
                            }
                    }

                    if isExperimentalFeaturesEnabled {
                        SettingsDivider()

                        SettingsRow(title: "Pause Media During Recording", description: "Automatically pause and resume media playback") {
                            Toggle("", isOn: $playbackController.isPauseMediaEnabled)
                                .toggleStyle(.switch)
                                .labelsHidden()
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                Spacer()
                    .frame(height: 32)
            }
            .animation(.easeInOut(duration: 0.25), value: powerModeUIFlag)
            .animation(.easeInOut(duration: 0.25), value: isExperimentalFeaturesEnabled)
            .animation(.easeInOut(duration: 0.25), value: isCustomSoundsExpanded)
        }
        .background(Color(NSColor.windowBackgroundColor))
        .alert("Reset Onboarding", isPresented: $showResetOnboardingAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                DispatchQueue.main.async {
                    hasCompletedOnboarding = false
                }
            }
        } message: {
            Text("Are you sure you want to reset the onboarding? You'll see the introduction screens again the next time you launch the app.")
        }
        .alert("Power Mode Still Active", isPresented: $showDisableAlert) {
            Button("Got it", role: .cancel) { }
        } message: {
            Text("Power Mode can't be disabled while any configuration is still enabled. Disable or remove your Power Modes first.")
        }
    }

    private var powerModeToggleBinding: Binding<Bool> {
        Binding(
            get: { powerModeUIFlag },
            set: { newValue in
                if newValue {
                    powerModeUIFlag = true
                } else if powerModeManager.configurations.allSatisfy({ !$0.isEnabled }) {
                    powerModeUIFlag = false
                } else {
                    showDisableAlert = true
                }
            }
        )
    }
}
