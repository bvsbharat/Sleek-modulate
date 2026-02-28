import SwiftUI

struct MessageBubble: View {
    let message: ChatMessage
    var isStreaming: Bool = false

    private var isUser: Bool {
        message.role == .user
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Avatar for assistant
            if !isUser {
                AssistantAvatar(isStreaming: isStreaming)
            }

            VStack(alignment: isUser ? .trailing : .leading, spacing: 6) {
                // Message content
                if isUser {
                    UserMessageView(message: message)
                } else {
                    AssistantMessageView(message: message, isStreaming: isStreaming)
                }

                // Timestamp
                Text(message.timestamp, style: .time)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary.opacity(0.7))
            }
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)

            // Avatar for user
            if isUser {
                UserAvatar()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }
}

// MARK: - User Message View
struct UserMessageView: View {
    let message: ChatMessage

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            if let imageData = message.imageData,
               let nsImage = NSImage(data: imageData) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 280, maxHeight: 280)
                    .cornerRadius(16)
            }
            if !message.content.isEmpty {
                Text(message.content)
                    .font(.system(size: 14))
                    .textSelection(.enabled)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(hex: "A374FF").opacity(0.15))
                    .cornerRadius(18)
            }
        }
    }
}

// MARK: - Assistant Message View
struct AssistantMessageView: View {
    let message: ChatMessage
    var isStreaming: Bool = false
    @State private var showActions = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Generated image
            if let imageData = message.imageData,
               let nsImage = NSImage(data: imageData) {
                GeneratedImageView(nsImage: nsImage, imageData: imageData)
            }

            // Text content with backdrop
            if !message.content.isEmpty {
                StreamingMarkdownView(content: message.content, isStreaming: isStreaming)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Color(hex: "A374FF").opacity(0.08))
                    .cornerRadius(16)
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.15)) {
                            showActions = hovering
                        }
                    }
            }

            // Action buttons (show on hover or always for images)
            if showActions || message.imageData != nil {
                MessageActions(content: message.content)
            }
        }
    }
}

// MARK: - Generated Image View
struct GeneratedImageView: View {
    let nsImage: NSImage
    let imageData: Data

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(nsImage: nsImage)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 500)
                .cornerRadius(12)
                .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 2)

            // Image action buttons
            HStack(spacing: 8) {
                ActionButton(icon: "doc.on.doc", label: "Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.writeObjects([nsImage])
                }

                ActionButton(icon: "arrow.down.circle", label: "Save") {
                    saveImageToDownloads(imageData: imageData)
                }
            }
        }
    }

    private func saveImageToDownloads(imageData: Data) {
        let fileName = "sleekvoice_image_\(Date().timeIntervalSince1970).png"
        let downloadsURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
        let fileURL = downloadsURL.appendingPathComponent(fileName)

        do {
            try imageData.write(to: fileURL)
            NSWorkspace.shared.selectFile(fileURL.path, inFileViewerRootedAtPath: downloadsURL.path)
        } catch {
            print("Failed to save image: \(error.localizedDescription)")
        }
    }
}

// MARK: - Message Actions
struct MessageActions: View {
    let content: String

    var body: some View {
        HStack(spacing: 8) {
            if !content.isEmpty {
                ActionButton(icon: "doc.on.doc", label: "Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(content, forType: .string)
                }
            }
        }
    }
}

// MARK: - Action Button
struct ActionButton: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                Text(label)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.primary.opacity(0.04))
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Avatars
struct AssistantAvatar: View {
    var isStreaming: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(hex: "A374FF").opacity(0.1))
                .frame(width: 32, height: 32)

            Image(systemName: "cpu")
                .font(.system(size: 16))
                .foregroundColor(Color(hex: "A374FF"))
        }
        .overlay(
            Circle()
                .stroke(Color(hex: "A374FF").opacity(isStreaming ? 0.5 : 0), lineWidth: 2)
                .scaleEffect(isStreaming ? 1.2 : 1.0)
                .opacity(isStreaming ? 0 : 1)
                .animation(isStreaming ? .easeOut(duration: 1).repeatForever(autoreverses: false) : .default, value: isStreaming)
        )
    }
}

struct UserAvatar: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.blue.opacity(0.1))
                .frame(width: 32, height: 32)

            Image(systemName: "person.fill")
                .font(.system(size: 14))
                .foregroundColor(.blue)
        }
    }
}

// MARK: - Streaming Markdown View
struct StreamingMarkdownView: View {
    let content: String
    var isStreaming: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(parseMarkdownBlocks(), id: \.id) { block in
                switch block.type {
                case .text:
                    Text(parseInlineMarkdown(block.content))
                        .font(.system(size: 14, weight: .regular))
                        .lineSpacing(4)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                case .code:
                    ModernCodeBlock(code: block.content, language: block.language)
                case .heading:
                    Text(block.content)
                        .font(.system(size: 16, weight: .semibold))
                        .textSelection(.enabled)
                        .padding(.top, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                case .listItem:
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .foregroundColor(Color(hex: "A374FF"))
                            .font(.system(size: 14))
                        Text(parseInlineMarkdown(block.content))
                            .font(.system(size: 14))
                            .lineSpacing(4)
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                case .numberedItem:
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(block.number).")
                            .foregroundColor(Color(hex: "A374FF"))
                            .font(.system(size: 14, weight: .medium))
                            .frame(width: 20, alignment: .trailing)
                        Text(parseInlineMarkdown(block.content))
                            .font(.system(size: 14))
                            .lineSpacing(4)
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            // Streaming cursor
            if isStreaming {
                StreamingCursor()
            }
        }
    }

    private func parseMarkdownBlocks() -> [RichMarkdownBlock] {
        var blocks: [RichMarkdownBlock] = []
        let lines = content.components(separatedBy: .newlines)
        var i = 0
        var blockId = 0
        var currentNumber = 1

        while i < lines.count {
            let line = lines[i]

            if line.hasPrefix("```") {
                let language = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                i += 1
                var codeLines: [String] = []

                while i < lines.count && !lines[i].hasPrefix("```") {
                    codeLines.append(lines[i])
                    i += 1
                }

                blocks.append(RichMarkdownBlock(
                    id: blockId,
                    type: .code,
                    content: codeLines.joined(separator: "\n"),
                    language: language.isEmpty ? "plaintext" : language
                ))
                blockId += 1
                i += 1
                currentNumber = 1
            }
            else if let match = line.range(of: "^\\d+\\.\\s+", options: .regularExpression) {
                let itemContent = String(line[match.upperBound...])
                blocks.append(RichMarkdownBlock(id: blockId, type: .numberedItem, content: itemContent, number: currentNumber))
                blockId += 1
                currentNumber += 1
                i += 1
            }
            else if line.hasPrefix("* ") || line.hasPrefix("- ") {
                let itemContent = String(line.dropFirst(2))
                blocks.append(RichMarkdownBlock(id: blockId, type: .listItem, content: itemContent))
                blockId += 1
                currentNumber = 1
                i += 1
            }
            else if line.hasPrefix("###") {
                let heading = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                blocks.append(RichMarkdownBlock(id: blockId, type: .heading, content: heading))
                blockId += 1
                currentNumber = 1
                i += 1
            }
            else if line.hasPrefix("##") {
                let heading = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                blocks.append(RichMarkdownBlock(id: blockId, type: .heading, content: heading))
                blockId += 1
                currentNumber = 1
                i += 1
            }
            else if line.hasPrefix("#") {
                let heading = String(line.dropFirst(1)).trimmingCharacters(in: .whitespaces)
                blocks.append(RichMarkdownBlock(id: blockId, type: .heading, content: heading))
                blockId += 1
                currentNumber = 1
                i += 1
            }
            else {
                var textLines: [String] = []
                while i < lines.count &&
                      !lines[i].hasPrefix("```") &&
                      !lines[i].hasPrefix("#") &&
                      !lines[i].hasPrefix("* ") &&
                      !lines[i].hasPrefix("- ") &&
                      lines[i].range(of: "^\\d+\\.\\s+", options: .regularExpression) == nil {
                    textLines.append(lines[i])
                    i += 1
                }

                let text = textLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    blocks.append(RichMarkdownBlock(id: blockId, type: .text, content: text))
                    blockId += 1
                }
                currentNumber = 1
            }
        }

        return blocks
    }

    private func parseInlineMarkdown(_ text: String) -> AttributedString {
        var attributed = AttributedString(text)

        // Process bold: **text**
        if let regex = try? NSRegularExpression(pattern: "\\*\\*([^*]+)\\*\\*", options: []) {
            let nsString = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsString.length))

            for match in matches.reversed() {
                if match.numberOfRanges >= 2 {
                    let fullRange = Range(match.range, in: text)!
                    let contentRange = Range(match.range(at: 1), in: text)!
                    let boldText = String(text[contentRange])

                    if let attrRange = attributed.range(of: String(text[fullRange])) {
                        var boldAttr = AttributedString(boldText)
                        boldAttr.font = .system(size: 14, weight: .semibold)
                        attributed.replaceSubrange(attrRange, with: boldAttr)
                    }
                }
            }
        }

        // Process inline code: `code`
        if let regex = try? NSRegularExpression(pattern: "`([^`]+)`", options: []) {
            let currentText = String(attributed.characters)
            let nsString = currentText as NSString
            let matches = regex.matches(in: currentText, options: [], range: NSRange(location: 0, length: nsString.length))

            for match in matches.reversed() {
                if match.numberOfRanges >= 2 {
                    let fullRange = Range(match.range, in: currentText)!
                    let contentRange = Range(match.range(at: 1), in: currentText)!
                    let codeText = String(currentText[contentRange])

                    if let attrRange = attributed.range(of: String(currentText[fullRange])) {
                        var codeAttr = AttributedString(codeText)
                        codeAttr.font = .system(size: 13, design: .monospaced)
                        codeAttr.backgroundColor = Color(NSColor.controlBackgroundColor)
                        attributed.replaceSubrange(attrRange, with: codeAttr)
                    }
                }
            }
        }

        return attributed
    }
}

// MARK: - Streaming Cursor
struct StreamingCursor: View {
    @State private var isVisible = true

    var body: some View {
        Rectangle()
            .fill(Color(hex: "A374FF"))
            .frame(width: 2, height: 16)
            .opacity(isVisible ? 1 : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                    isVisible.toggle()
                }
            }
    }
}

// MARK: - Modern Code Block
struct ModernCodeBlock: View {
    let code: String
    let language: String
    @State private var isCopied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text(language.uppercased())
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)

                Spacer()

                Button(action: {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                    isCopied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        isCopied = false
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        Text(isCopied ? "Copied" : "Copy")
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(isCopied ? .green : .secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(NSColor.controlBackgroundColor).opacity(0.5))

            // Code content
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 13, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(12)
            }
            .background(Color(NSColor.textBackgroundColor))
        }
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

// MARK: - Rich Markdown Block Model
struct RichMarkdownBlock: Identifiable {
    let id: Int
    let type: BlockType
    let content: String
    var language: String = ""
    var number: Int = 0

    enum BlockType {
        case text
        case code
        case heading
        case listItem
        case numberedItem
    }
}
