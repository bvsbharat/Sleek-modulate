import SwiftUI

struct EnhancedChatInput: View {
    @Binding var messageText: String
    let isLoading: Bool
    let currentProvider: AIProvider
    let currentModel: String
    let onSend: () -> Void
    let onModelChange: () -> Void
    let onImageAttached: ((Data) -> Void)?
    let onClearChat: (() -> Void)?

    @State private var showAttachmentMenu = false
    @State private var showImagePicker = false
    @State private var attachedImage: NSImage?
    
    var body: some View {
        VStack(spacing: 0) {
            // Text input area with dark background
            ZStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    // Model selector bar at top left
                    Button(action: onModelChange) {
                        HStack(spacing: 6) {
                            Image(systemName: "brain")
                                .font(.system(size: 12))
                            Text("\(currentProvider.rawValue)")
                                .font(.system(size: 12, weight: .medium))
                            Text("•")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                            Text(currentModel)
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 8)

                    // Text editor - open area with bottom padding for floating buttons
                    ZStack(alignment: .topLeading) {
                        if messageText.isEmpty {
                            Text("Ask anything (⌘L)")
                                .font(.system(size: 14))
                                .foregroundColor(.secondary.opacity(0.5))
                                .padding(.top, 1)
                                .padding(.leading, 6)
                                .allowsHitTesting(false)
                        }
                        TextEditor(text: $messageText)
                            .font(.system(size: 14))
                            .frame(minHeight: 28, maxHeight: 72)
                            .scrollContentBackground(.hidden)
                            .background(Color.clear)
                            .onChange(of: messageText) { oldValue, newValue in
                                // Detect Enter key (newline added without Shift)
                                if newValue.hasSuffix("\n") && !NSEvent.modifierFlags.contains(.shift) {
                                    // Remove the newline and submit
                                    messageText = String(newValue.dropLast())
                                    if canSend && !isLoading {
                                        onSend()
                                    }
                                }
                            }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 28) // Space for floating buttons
                }

                // Floating buttons at bottom right
                HStack(spacing: 12) {
                    // Clear chat button on left
                    if let onClearChat = onClearChat {
                        Button(action: onClearChat) {
                            Image(systemName: "trash")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 28, height: 28)
                                .background(Color.primary.opacity(0.05))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Clear chat history")
                    }

                    Spacer()

                    // Attachment button
                    Button(action: { showImagePicker = true }) {
                        Image(systemName: attachedImage != nil ? "photo.fill" : "plus")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(attachedImage != nil ? Color(hex: "A374FF") : .secondary)
                            .frame(width: 28, height: 28)
                            .background(Color.primary.opacity(0.05))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .fileImporter(
                        isPresented: $showImagePicker,
                        allowedContentTypes: [.image],
                        allowsMultipleSelection: false
                    ) { result in
                        handleImageSelection(result)
                    }

                    // Send button
                    Button(action: onSend) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 28))
                            .foregroundColor(canSend ? Color(hex: "A374FF") : .secondary.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend || isLoading)
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 4)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.primary.opacity(0.1), lineWidth: 1)
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }
    
    private var canSend: Bool {
        !messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attachedImage != nil
    }
    
    private func handleImageSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            if let imageData = try? Data(contentsOf: url),
               let image = NSImage(data: imageData) {
                attachedImage = image
                onImageAttached?(imageData)
            }
        case .failure(let error):
            print("Image selection failed: \(error)")
        }
    }
}
