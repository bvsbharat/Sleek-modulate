import SwiftUI

/// Reusable settings row component with consistent styling
struct SettingsRow<Control: View>: View {
    let title: String
    var description: String? = nil
    var icon: String? = nil
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack(alignment: description != nil ? .top : .center, spacing: 12) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                    .frame(width: 20)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.primary)

                if let desc = description {
                    Text(desc)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer()

            control()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Settings row with InfoTip support
struct SettingsRowWithTip<Control: View>: View {
    let title: String
    var description: String? = nil
    let tipTitle: String
    let tipMessage: String
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack(alignment: description != nil ? .top : .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.primary)

                    InfoTip(title: tipTitle, message: tipMessage)
                }

                if let desc = description {
                    Text(desc)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer()

            control()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Section header for settings groups - bold title style like Voice Triggers
struct SettingsSectionHeader: View {
    let title: String
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundColor(.primary)
            }
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.primary)
            Spacer()
        }
        .padding(.horizontal, 40)
        .padding(.top, 24)
        .padding(.bottom, 12)
    }
}

/// Card container for settings sections - gray background like Voice Triggers
struct SettingsCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color(hex: "F5F5F5"))
        )
        .padding(.horizontal, 40)
    }
}

/// Gray background card for toggle sections - matches Voice Triggers style
struct SettingsGrayCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color(hex: "F5F5F5"))
        )
        .padding(.horizontal, 40)
    }
}

/// Divider with consistent horizontal padding
struct SettingsDivider: View {
    var body: some View {
        Divider()
            .padding(.leading, 16)
    }
}

/// Button styled for settings rows
struct SettingsButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 11))
                }
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
}

/// Primary action button for settings - purple accent
struct SettingsPrimaryButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 11))
                }
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(hex: "A374FF"))
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
}
