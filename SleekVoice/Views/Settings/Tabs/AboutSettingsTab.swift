import SwiftUI

struct AboutSettingsTab: View {
    let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                // App icon and name
                VStack(spacing: 16) {
                    if let appIcon = NSImage(named: "AppIcon") {
                        Image(nsImage: appIcon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 96, height: 96)
                            .cornerRadius(20)
                    }

                    VStack(spacing: 4) {
                        Text("SleekVoice")
                            .font(.system(size: 28, weight: .bold))

                        Text("Version \(appVersion) (\(buildNumber))")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.top, 32)

                // Description
                VStack(spacing: 12) {
                    Text("Voice-to-text transcription for macOS")
                        .font(.system(size: 16, weight: .medium))

                    Text("SleekVoice uses advanced AI models to transcribe your voice quickly and accurately. Works locally on your Mac or with cloud providers.")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 400)
                }

                Divider()
                    .padding(.horizontal, 56)

                // Links section
                VStack(spacing: 12) {
                    AboutLinkRow(
                        icon: "globe",
                        title: "Website",
                        subtitle: "Visit our website",
                        url: "https://sleekvoice.com"
                    )

                    AboutLinkRow(
                        icon: "doc.text",
                        title: "Documentation",
                        subtitle: "Learn how to use SleekVoice",
                        url: "https://sleekvoice.com/docs"
                    )

                    AboutLinkRow(
                        icon: "envelope",
                        title: "Contact Support",
                        subtitle: "Get help with issues",
                        url: "mailto:support@sleekvoice.com"
                    )

                    AboutLinkRow(
                        icon: "star",
                        title: "Rate on App Store",
                        subtitle: "Share your feedback",
                        url: "https://apps.apple.com/app/sleekvoice"
                    )
                }
                .padding(.horizontal, 40)

                Divider()
                    .padding(.horizontal, 56)

                // Credits
                VStack(spacing: 8) {
                    Text("Made with care")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)

                    Text("Copyright 2024 SleekVoice. All rights reserved.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary.opacity(0.7))
                }
                .padding(.bottom, 32)
            }
            .frame(maxWidth: .infinity)
        }
        .background(Color(NSColor.windowBackgroundColor))
    }
}

/// Link row for About tab - cleaner design matching the new settings style
private struct AboutLinkRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let url: String

    @State private var isHovered = false

    var body: some View {
        Button(action: {
            if let url = URL(string: url) {
                NSWorkspace.shared.open(url)
            }
        }) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(.accentColor)
                    .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.primary)

                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isHovered ? Color(NSColor.controlBackgroundColor).opacity(0.8) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}
