import SwiftUI
import KeyboardShortcuts

struct ShortcutsSettingsTab: View {
    @EnvironmentObject private var hotkeyManager: HotkeyManager

    @State private var isCustomCancelEnabled = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // MARK: - Recording Shortcuts Section
                SettingsSectionHeader(title: "Recording Shortcuts")

                SettingsCard {
                    hotkeyRow(
                        title: "Hotkey 1",
                        binding: $hotkeyManager.selectedHotkey1,
                        shortcutName: .toggleMiniRecorder
                    )

                    if hotkeyManager.selectedHotkey2 != .none {
                        SettingsDivider()

                        hotkeyRow(
                            title: "Hotkey 2",
                            binding: $hotkeyManager.selectedHotkey2,
                            shortcutName: .toggleMiniRecorder2,
                            isRemovable: true,
                            onRemove: {
                                withAnimation { hotkeyManager.selectedHotkey2 = .none }
                            }
                        )
                    }

                    if hotkeyManager.selectedHotkey1 != .none && hotkeyManager.selectedHotkey2 == .none {
                        HStack {
                            Spacer()
                            Button(action: {
                                withAnimation { hotkeyManager.selectedHotkey2 = .rightOption }
                            }) {
                                Label("Add another hotkey", systemImage: "plus.circle.fill")
                                    .font(.system(size: 12))
                            }
                            .buttonStyle(.plain)
                            .foregroundColor(.accentColor)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                    }
                }

                Text("Quick tap to start hands-free recording (tap again to stop). Press and hold for push-to-talk (release to stop recording).")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 40)
                    .padding(.top, 8)
                    .padding(.bottom, 4)

                // MARK: - Transcript Shortcuts Section
                SettingsSectionHeader(title: "Transcript Shortcuts")

                SettingsCard {
                    shortcutRecorderRow(
                        title: "Paste Last Transcript (Original)",
                        shortcutName: .pasteLastTranscription,
                        tipTitle: "Paste Last Transcript (Original)",
                        tipMessage: "Shortcut for pasting the most recent transcription."
                    )

                    SettingsDivider()

                    shortcutRecorderRow(
                        title: "Paste Last Transcript (Enhanced)",
                        shortcutName: .pasteLastEnhancement,
                        tipTitle: "Paste Last Transcript (Enhanced)",
                        tipMessage: "Pastes the enhanced transcript if available, otherwise falls back to the original."
                    )

                    SettingsDivider()

                    shortcutRecorderRow(
                        title: "Retry Last Transcription",
                        shortcutName: .retryLastTranscription,
                        tipTitle: "Retry Last Transcription",
                        tipMessage: "Re-transcribe the last recorded audio using the current model and copy the result."
                    )
                }

                // MARK: - Cancel Recording Section
                SettingsSectionHeader(title: "Cancel Recording")

                SettingsCard {
                    SettingsRowWithTip(
                        title: "Custom Cancel Shortcut",
                        description: "Default: double-tap Escape",
                        tipTitle: "Dismiss Recording",
                        tipMessage: "Shortcut for cancelling the current recording session. Default: double-tap Escape."
                    ) {
                        Toggle("", isOn: $isCustomCancelEnabled.animation())
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .onChange(of: isCustomCancelEnabled) { _, newValue in
                                if !newValue {
                                    KeyboardShortcuts.setShortcut(nil, for: .cancelRecorder)
                                }
                            }
                    }

                    if isCustomCancelEnabled {
                        SettingsDivider()

                        HStack {
                            Text("Cancel Shortcut")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.secondary)

                            Spacer()

                            KeyboardShortcuts.Recorder(for: .cancelRecorder)
                                .controlSize(.small)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                // MARK: - Mouse Controls Section
                SettingsSectionHeader(title: "Mouse Controls")

                SettingsCard {
                    SettingsRowWithTip(
                        title: "Enable Middle-Click Toggle",
                        tipTitle: "Middle-Click Toggle",
                        tipMessage: "Use middle mouse button to toggle SleekVoice recording."
                    ) {
                        Toggle("", isOn: $hotkeyManager.isMiddleClickToggleEnabled.animation())
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }

                    if hotkeyManager.isMiddleClickToggleEnabled {
                        SettingsDivider()

                        HStack {
                            Text("Activation Delay")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.secondary)

                            Spacer()

                            TextField("", value: $hotkeyManager.middleClickActivationDelay, formatter: {
                                let formatter = NumberFormatter()
                                formatter.numberStyle = .none
                                formatter.minimum = 0
                                return formatter
                            }())
                            .textFieldStyle(PlainTextFieldStyle())
                            .padding(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                            .background(Color(NSColor.textBackgroundColor))
                            .cornerRadius(6)
                            .frame(width: 70)

                            Text("ms")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                Spacer()
                    .frame(height: 32)
            }
            .animation(.easeInOut(duration: 0.25), value: isCustomCancelEnabled)
            .animation(.easeInOut(duration: 0.25), value: hotkeyManager.isMiddleClickToggleEnabled)
        }
        .background(Color(NSColor.windowBackgroundColor))
        .onAppear {
            isCustomCancelEnabled = KeyboardShortcuts.getShortcut(for: .cancelRecorder) != nil
        }
    }

    @ViewBuilder
    private func hotkeyRow(
        title: String,
        binding: Binding<HotkeyManager.HotkeyOption>,
        shortcutName: KeyboardShortcuts.Name,
        isRemovable: Bool = false,
        onRemove: (() -> Void)? = nil
    ) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(.primary)

            Spacer()

            Menu {
                ForEach(HotkeyManager.HotkeyOption.allCases, id: \.self) { option in
                    Button(action: {
                        binding.wrappedValue = option
                    }) {
                        HStack {
                            Text(option.displayName)
                            if binding.wrappedValue == option {
                                Spacer()
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(binding.wrappedValue.displayName)
                        .font(.system(size: 12))
                        .foregroundColor(.primary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                )
            }
            .menuStyle(.borderlessButton)

            if binding.wrappedValue == .custom {
                KeyboardShortcuts.Recorder(for: shortcutName)
                    .controlSize(.small)
            }

            if isRemovable {
                Button(action: {
                    onRemove?()
                }) {
                    Image(systemName: "minus.circle.fill")
                        .foregroundColor(.red)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func shortcutRecorderRow(
        title: String,
        shortcutName: KeyboardShortcuts.Name,
        tipTitle: String,
        tipMessage: String
    ) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(.primary)

                InfoTip(title: tipTitle, message: tipMessage)
            }

            Spacer()

            KeyboardShortcuts.Recorder(for: shortcutName)
                .controlSize(.small)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
    }
}
