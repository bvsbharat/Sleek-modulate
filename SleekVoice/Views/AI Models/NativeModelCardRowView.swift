import SwiftUI
import AppKit

// MARK: - Native Apple Model Card View
struct NativeAppleModelCardView: View {
    let model: NativeAppleModel
    let isCurrent: Bool
    var setDefaultAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Compact main row
            HStack(spacing: 12) {
                // Provider icon
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.15))
                        .frame(width: 36, height: 36)
                    Image(systemName: "apple.logo")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.blue)
                }

                // Model info
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(model.displayName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color(.labelColor))

                        Text("Built-in")
                            .font(.system(size: 9, weight: .semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.green))
                            .foregroundColor(.white)

                        if isCurrent {
                            Text("Default")
                                .font(.system(size: 9, weight: .semibold))
                                .padding(.horizontal, 5)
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
                if !isCurrent {
                    Button(action: setDefaultAction) {
                        Text("Set as Default")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            // Compact metadata row
            HStack(spacing: 16) {
                metadataItem(icon: "globe", text: model.language)
                metadataItem(icon: "checkmark.shield", text: "On-Device")
                metadataItem(icon: "macbook", text: "macOS 26+")
                metadataItem(icon: "checkmark.circle.fill", text: "Ready", color: .green)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
        .background(CardBackground(isSelected: isCurrent, useAccentGradientWhenSelected: isCurrent))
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
} 
