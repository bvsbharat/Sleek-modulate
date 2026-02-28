import SwiftUI
import Combine
import AppKit

struct ParakeetModelCardRowView: View {
    let model: ParakeetModel
    @ObservedObject var whisperState: WhisperState

    var isCurrent: Bool {
        whisperState.currentTranscriptionModel?.name == model.name
    }

    var isDownloaded: Bool {
        whisperState.isParakeetModelDownloaded(model)
    }

    var isDownloading: Bool {
        whisperState.isParakeetModelDownloading(model)
    }

    private var accuracyScore: String {
        String(format: "%.1f/10", model.accuracy * 10)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Compact main row
            HStack(spacing: 12) {
                // Provider icon
                ZStack {
                    Circle()
                        .fill(Color.orange.opacity(0.15))
                        .frame(width: 36, height: 36)
                    Image(systemName: "bird.fill")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.orange)
                }

                // Model info
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(model.displayName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color(.labelColor))

                        Text("Experimental")
                            .font(.system(size: 9, weight: .semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.orange))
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
                if isDownloaded && !isCurrent {
                    Button(action: {
                        Task { await whisperState.setDefaultTranscriptionModel(model) }
                    }) {
                        Text("Set as Default")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                } else if !isDownloaded {
                    Button(action: {
                        Task { await whisperState.downloadParakeetModel(model) }
                    }) {
                        HStack(spacing: 4) {
                            Text(isDownloading ? "..." : "Download")
                            Image(systemName: "arrow.down.circle")
                                .font(.system(size: 10))
                        }
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.accentColor))
                    }
                    .buttonStyle(.plain)
                    .disabled(isDownloading)
                }

                // More menu
                if isDownloaded {
                    Menu {
                        Button(action: { whisperState.deleteParakeetModel(model) }) {
                            Label("Delete Model", systemImage: "trash")
                        }
                        Button { whisperState.showParakeetModelInFinder(model) } label: {
                            Label("Show in Finder", systemImage: "folder")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 16))
                            .foregroundColor(Color(.secondaryLabelColor))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 24, height: 24)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            // Compact metadata row
            HStack(spacing: 16) {
                metadataItem(icon: "globe", text: model.language)
                metadataItem(icon: "internaldrive", text: model.size)
                metadataItem(icon: "star.fill", text: accuracyScore, color: .orange)
                if isDownloaded {
                    metadataItem(icon: "checkmark.circle.fill", text: "Ready", color: .green)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)

            // Download progress
            if isDownloading {
                ProgressView(value: whisperState.downloadProgress[model.name] ?? 0.0)
                    .progressViewStyle(LinearProgressViewStyle())
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
            }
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
