import SwiftUI

// Style Constants for consistent styling across components
struct StyleConstants {
    // Minimal design colors - flat, no shadows
    static func cardBackground(for colorScheme: ColorScheme) -> some ShapeStyle {
        if colorScheme == .dark {
            return Color.white.opacity(0.05)
        } else {
            return Color(hex: "F5F5F5")
        }
    }

    static func cardBackgroundSelected(for colorScheme: ColorScheme) -> some ShapeStyle {
        if colorScheme == .dark {
            return Color.accentColor.opacity(0.15)
        } else {
            return Color.accentColor.opacity(0.1)
        }
    }

    // Colors - Glassmorphism Style (legacy support)
    static let cardGradient = LinearGradient(
        gradient: Gradient(stops: [
            .init(color: Color(NSColor.windowBackgroundColor).opacity(0.6), location: 0.0),
            .init(color: Color(NSColor.windowBackgroundColor).opacity(0.55), location: 0.70),
            .init(color: Color(NSColor.windowBackgroundColor).opacity(0.3), location: 1.0)
        ]),
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let cardGradientSelected = LinearGradient(
        gradient: Gradient(stops: [
            .init(color: Color.accentColor.opacity(0.3), location: 0.0),
            .init(color: Color.accentColor.opacity(0.25), location: 0.70),
            .init(color: Color(NSColor.windowBackgroundColor).opacity(0.4), location: 1.0)
        ]),
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Border Colors - Minimal design
    static func cardBorder(for colorScheme: ColorScheme) -> Color {
        if colorScheme == .dark {
            return Color.white.opacity(0.1)
        } else {
            return Color.black.opacity(0.08)
        }
    }

    static func cardBorderSelected(for colorScheme: ColorScheme) -> Color {
        return Color.accentColor.opacity(colorScheme == .dark ? 0.4 : 0.3)
    }

    // Legacy border gradients
    static let cardBorder_legacy = LinearGradient(
        gradient: Gradient(colors: [
            Color(NSColor.quaternaryLabelColor).opacity(0.5),
            Color(NSColor.quaternaryLabelColor).opacity(0.3)
        ]),
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let cardBorderSelected_legacy = LinearGradient(
        gradient: Gradient(colors: [
            Color.accentColor.opacity(0.4),
            Color.accentColor.opacity(0.2)
        ]),
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // Shadows - Adaptive
    static func shadow(for colorScheme: ColorScheme, isSelected: Bool = false) -> Color {
        if colorScheme == .dark {
            return Color.black.opacity(isSelected ? 0.4 : 0.3)
        } else {
            return Color(NSColor.shadowColor).opacity(isSelected ? 0.15 : 0.1)
        }
    }

    static let shadowDefault = Color(NSColor.shadowColor).opacity(0.1)
    static let shadowSelected = Color(NSColor.shadowColor).opacity(0.15)

    // Corner Radius
    static let cornerRadius: CGFloat = 12

    // Button Style
    static let buttonGradient = LinearGradient(
        colors: [Color.accentColor, Color.accentColor.opacity(0.8)],
        startPoint: .leading,
        endPoint: .trailing
    )
}

// Reusable background component - now with dark mode optimization
struct CardBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    var isSelected: Bool
    var cornerRadius: CGFloat = StyleConstants.cornerRadius
    var useAccentGradientWhenSelected: Bool = false

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(backgroundColor)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(borderColor, lineWidth: 1)
            )
    }

    private var backgroundColor: Color {
        if colorScheme == .dark {
            if useAccentGradientWhenSelected && isSelected {
                return Color.accentColor.opacity(0.15)
            }
            return Color.white.opacity(0.05)
        } else {
            if useAccentGradientWhenSelected && isSelected {
                return Color.accentColor.opacity(0.08)
            }
            return Color(hex: "F5F5F5")
        }
    }

    private var borderColor: Color {
        if isSelected {
            return StyleConstants.cardBorderSelected(for: colorScheme)
        }
        return StyleConstants.cardBorder(for: colorScheme)
    }
}

// MARK: - Minimal Design Components

/// Minimal card with flat gray background, border, no shadow
struct MinimalCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 10
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color(hex: "F5F5F5"))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08), lineWidth: 1)
            )
    }
}

/// Section with optional title and description
struct MinimalSection<Content: View>: View {
    let title: String?
    let description: String?
    @ViewBuilder let content: () -> Content

    init(title: String? = nil, description: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.description = description
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title = title {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)

                    if let description = description {
                        Text(description)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary.opacity(0.8))
                    }
                }
            }

            content()
        }
    }
}

/// List container with white/dark background and border
struct MinimalListContainer<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 10
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(colorScheme == .dark ? Color(hex: "1E1E1E") : Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08), lineWidth: 1)
        )
    }
}

/// Indented divider for list items
struct MinimalDivider: View {
    var leadingPadding: CGFloat = 16

    var body: some View {
        Divider()
            .padding(.leading, leadingPadding)
    }
}

/// Standard row for minimal list items with toggle
struct MinimalToggleRow: View {
    let title: String
    let description: String?
    @Binding var isOn: Bool
    var disabled: Bool = false

    init(title: String, description: String? = nil, isOn: Binding<Bool>, disabled: Bool = false) {
        self.title = title
        self.description = description
        self._isOn = isOn
        self.disabled = disabled
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))

                if let description = description {
                    Text(description)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .disabled(disabled)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .opacity(disabled ? 0.5 : 1)
    }
} 