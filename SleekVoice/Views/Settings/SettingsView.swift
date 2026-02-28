import SwiftUI
import Cocoa
import KeyboardShortcuts
import LaunchAtLogin
import AVFoundation

struct SettingsView: View {
    @EnvironmentObject private var updaterViewModel: UpdaterViewModel
    @EnvironmentObject private var menuBarManager: MenuBarManager
    @EnvironmentObject private var hotkeyManager: HotkeyManager
    @EnvironmentObject private var whisperState: WhisperState
    @EnvironmentObject private var enhancementService: AIEnhancementService

    @State private var selectedTab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 0) {
            // Tab bar at top with gray backdrop
            SettingsTabBar(selectedTab: $selectedTab)

            // Tab content
            Group {
                switch selectedTab {
                case .general:
                    GeneralSettingsTab()
                        .environmentObject(updaterViewModel)
                        .environmentObject(menuBarManager)
                        .environmentObject(whisperState)
                case .shortcuts:
                    ShortcutsSettingsTab()
                        .environmentObject(hotkeyManager)
                case .privacy:
                    PrivacySettingsTab()
                        .environmentObject(whisperState)
                        .environmentObject(enhancementService)
                        .environmentObject(hotkeyManager)
                        .environmentObject(menuBarManager)
                case .about:
                    AboutSettingsTab()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(NSColor.windowBackgroundColor))
        .onReceive(NotificationCenter.default.publisher(for: .navigateToSettingsTab)) { notification in
            if let tabName = notification.userInfo?["tab"] as? String,
               let tab = SettingsTab(rawValue: tabName) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    selectedTab = tab
                }
            }
        }
    }
}

// Keep this extension for backward compatibility with other components that may use it
extension Text {
    func settingsDescription() -> some View {
        self
            .font(.system(size: 13))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
