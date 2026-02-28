import SwiftUI

struct FastinoMemoryConfigurationView: View {
    @ObservedObject var fastinoService: FastinoMemoryService

    @State private var apiKey: String = ""
    @State private var userId: String = ""
    @State private var isVerifying: Bool = false
    @State private var verificationStatus: VerificationStatus = .none
    @State private var verificationError: String?
    @State private var showClearConfirmation: Bool = false

    // Manual ingest states
    @State private var manualIngestText: String = ""
    @State private var isIngesting: Bool = false
    @State private var ingestStatus: IngestStatus = .none
    @State private var ingestMessage: String?

    enum VerificationStatus {
        case none, verifying, success, failure
    }

    enum IngestStatus {
        case none, ingesting, success, failure
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header with status
            headerSection

            // Configuration card
            configurationCard

            // Settings toggles
            if fastinoService.isConfigured {
                settingsSection

                // Manual ingest section
                manualIngestSection
            }

            Spacer()
        }
    }

    // MARK: - Header Section
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "cpu")
                    .font(.system(size: 24))
                    .foregroundColor(.accentColor)

                Text("Memory Integration")
                    .font(.title2)
                    .fontWeight(.semibold)

                Spacer()

                statusBadge
            }

            Text("Connect to Fastino to store and retrieve contextual memories from your transcriptions.")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.bottom, 8)
    }

    private var statusBadge: some View {
        Group {
            if fastinoService.isConfigured {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12))
                    Text("Configured")
                        .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.green.opacity(0.2)))
                .foregroundColor(.green)
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 12))
                    Text("Setup Required")
                        .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.orange.opacity(0.2)))
                .foregroundColor(.orange)
            }
        }
    }

    // MARK: - Configuration Card
    private var configurationCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("API Configuration")
                .font(.headline)

            // API Key field
            VStack(alignment: .leading, spacing: 6) {
                Text("API Key")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                HStack(spacing: 8) {
                    SecureField("Enter your Fastino API key", text: $apiKey)
                        .textFieldStyle(.roundedBorder)
                        .disabled(isVerifying)

                    Button(action: verifyAndSave) {
                        HStack(spacing: 4) {
                            if isVerifying {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .frame(width: 12, height: 12)
                            } else {
                                Image(systemName: verificationStatus == .success ? "checkmark" : "checkmark.shield")
                                    .font(.system(size: 12, weight: .medium))
                            }
                            Text(isVerifying ? "Verifying..." : "Verify")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(verificationStatus == .success ? Color.green : Color.accentColor)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(apiKey.isEmpty || userId.isEmpty || isVerifying)
                }
            }

            // User ID field
            VStack(alignment: .leading, spacing: 6) {
                Text("User ID")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                TextField("Enter your Fastino User ID", text: $userId)
                    .textFieldStyle(.roundedBorder)
                    .disabled(isVerifying)
            }

            // Verification status message
            if verificationStatus == .failure {
                HStack(spacing: 4) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.red)
                    Text(verificationError ?? "Verification failed")
                        .font(.caption)
                        .foregroundColor(.red)
                }
            } else if verificationStatus == .success {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text("Connection verified successfully!")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }

            // Action buttons
            if fastinoService.isConfigured {
                HStack {
                    Button(action: testConnection) {
                        HStack(spacing: 4) {
                            Image(systemName: "network")
                            Text("Test Connection")
                        }
                        .font(.system(size: 12))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()

                    Button(action: { showClearConfirmation = true }) {
                        HStack(spacing: 4) {
                            Image(systemName: "trash")
                            Text("Clear Configuration")
                        }
                        .font(.system(size: 12))
                        .foregroundColor(.red)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
        .padding(16)
        .background(CardBackground(isSelected: false))
        .cornerRadius(10)
        .alert("Clear Configuration", isPresented: $showClearConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Clear", role: .destructive) {
                clearConfiguration()
            }
        } message: {
            Text("This will remove your Fastino API key and User ID. You will need to reconfigure to use memory features.")
        }
    }

    // MARK: - Settings Section
    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Memory Settings")
                .font(.headline)

            VStack(spacing: 12) {
                // Auto-ingest toggle
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Auto-ingest Transcriptions")
                            .font(.subheadline)
                        Text("Automatically save completed transcriptions to memory")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: $fastinoService.isAutoIngestEnabled)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                .padding(12)
                .background(CardBackground(isSelected: false))
                .cornerRadius(8)

                // Use memory context toggle
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Use Memory Context")
                            .font(.subheadline)
                        Text("Include relevant memories in AI enhancement prompts")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: $fastinoService.useMemoryContext)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                .padding(12)
                .background(CardBackground(isSelected: false))
                .cornerRadius(8)
            }
        }
        .padding(16)
        .background(CardBackground(isSelected: false))
        .cornerRadius(10)
    }

    // MARK: - Manual Ingest Section
    private var manualIngestSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Add to Memory")
                    .font(.headline)

                Spacer()

                if ingestStatus == .success {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("Saved!")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                    .transition(.opacity)
                }
            }

            Text("Manually add information to your memory. This can include personal details, preferences, or any context you want the AI to remember.")
                .font(.caption)
                .foregroundColor(.secondary)

            // Text input area
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .topLeading) {
                    if manualIngestText.isEmpty {
                        Text("Enter information to remember (e.g., \"My email is john@example.com\" or \"I prefer formal language in emails\")")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary.opacity(0.6))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 10)
                    }

                    TextEditor(text: $manualIngestText)
                        .font(.system(size: 13))
                        .frame(minHeight: 80, maxHeight: 120)
                        .scrollContentBackground(.hidden)
                        .padding(4)
                }
                .background(Color(NSColor.textBackgroundColor))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                )

                // Character count and submit button
                HStack {
                    Text("\(manualIngestText.count) characters")
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    Spacer()

                    if ingestStatus == .failure {
                        Text(ingestMessage ?? "Failed to save")
                            .font(.caption)
                            .foregroundColor(.red)
                    }

                    Button(action: ingestManualMemory) {
                        HStack(spacing: 4) {
                            if isIngesting {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .frame(width: 12, height: 12)
                            } else {
                                Image(systemName: "arrow.up.circle.fill")
                                    .font(.system(size: 12))
                            }
                            Text(isIngesting ? "Saving..." : "Save to Memory")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(manualIngestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isIngesting
                                      ? Color.gray
                                      : Color.accentColor)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(manualIngestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isIngesting)
                    .keyboardShortcut(.return, modifiers: .command)
                }
            }

            // Tips section
            VStack(alignment: .leading, spacing: 6) {
                Text("Tips:")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)

                VStack(alignment: .leading, spacing: 4) {
                    tipRow(icon: "person.fill", text: "Add personal info: name, email, preferences")
                    tipRow(icon: "building.2.fill", text: "Add work context: company, role, projects")
                    tipRow(icon: "star.fill", text: "Add preferences: writing style, common phrases")
                }
            }
            .padding(10)
            .background(Color.secondary.opacity(0.1))
            .cornerRadius(8)
        }
        .padding(16)
        .background(CardBackground(isSelected: false))
        .cornerRadius(10)
    }

    private func tipRow(icon: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundColor(.accentColor)
                .frame(width: 14)
            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Actions
    private func verifyAndSave() {
        guard !apiKey.isEmpty, !userId.isEmpty else { return }

        isVerifying = true
        verificationStatus = .verifying
        verificationError = nil

        // Save credentials first
        fastinoService.apiKey = apiKey
        fastinoService.userId = userId

        Task {
            do {
                _ = try await fastinoService.testConnection()
                await MainActor.run {
                    isVerifying = false
                    verificationStatus = .success
                }
            } catch {
                await MainActor.run {
                    isVerifying = false
                    verificationStatus = .failure
                    verificationError = error.localizedDescription
                    // Clear credentials on failure
                    fastinoService.apiKey = nil
                    fastinoService.userId = nil
                }
            }
        }
    }

    private func testConnection() {
        isVerifying = true
        verificationStatus = .verifying
        verificationError = nil

        Task {
            do {
                _ = try await fastinoService.testConnection()
                await MainActor.run {
                    isVerifying = false
                    verificationStatus = .success
                }
            } catch {
                await MainActor.run {
                    isVerifying = false
                    verificationStatus = .failure
                    verificationError = error.localizedDescription
                }
            }
        }
    }

    private func clearConfiguration() {
        fastinoService.clearConfiguration()
        apiKey = ""
        userId = ""
        verificationStatus = .none
        verificationError = nil
    }

    private func ingestManualMemory() {
        let textToIngest = manualIngestText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !textToIngest.isEmpty else { return }

        isIngesting = true
        ingestStatus = .ingesting
        ingestMessage = nil

        Task {
            do {
                try await fastinoService.ingestTranscription(
                    text: textToIngest,
                    transcriptionId: UUID()
                )
                await MainActor.run {
                    isIngesting = false
                    ingestStatus = .success
                    manualIngestText = ""

                    // Reset success status after 3 seconds
                    Task {
                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                        await MainActor.run {
                            if ingestStatus == .success {
                                ingestStatus = .none
                            }
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    isIngesting = false
                    ingestStatus = .failure
                    ingestMessage = error.localizedDescription
                }
            }
        }
    }
}

// MARK: - Preview
#Preview {
    FastinoMemoryConfigurationView(fastinoService: FastinoMemoryService())
        .frame(width: 600, height: 500)
        .padding()
}
