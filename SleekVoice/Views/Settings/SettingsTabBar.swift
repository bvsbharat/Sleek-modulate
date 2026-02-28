import SwiftUI

/// Tab enum for settings navigation
enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "General"
    case shortcuts = "Shortcuts"
    case privacy = "Privacy"
    case about = "About"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .shortcuts: return "command"
        case .privacy: return "lock.shield"
        case .about: return "info.circle"
        }
    }
}

/// Custom tab bar with gray backdrop and clean styling
struct SettingsTabBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var selectedTab: SettingsTab
    @Namespace private var animation

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(SettingsTab.allCases) { tab in
                    TabButton(
                        tab: tab,
                        isSelected: selectedTab == tab,
                        namespace: animation
                    ) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedTab = tab
                        }
                    }
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 16)
        }
        .background(Color(NSColor.windowBackgroundColor))
    }
}

/// Individual tab button with pill-style selection
private struct TabButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let tab: SettingsTab
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: tab.icon)
                    .font(.system(size: 12, weight: .medium))
                Text(tab.rawValue)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
            }
            .foregroundColor(isSelected ? .primary : .secondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                Group {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color(hex: "F0F0F0"))
                            .matchedGeometryEffect(id: "tabBackground", in: namespace)
                    }
                }
            )
        }
        .buttonStyle(.plain)
    }
}
