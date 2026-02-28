import SwiftUI

// MARK: - Snippet Model
struct Snippet: Identifiable, Codable, Hashable {
    var id: UUID
    var trigger: String
    var replacement: String
    var dateAdded: Date

    init(id: UUID = UUID(), trigger: String, replacement: String, dateAdded: Date = Date()) {
        self.id = id
        self.trigger = trigger
        self.replacement = replacement
        self.dateAdded = dateAdded
    }
}

// MARK: - Snippets Manager
class SnippetsManager: ObservableObject {
    static let shared = SnippetsManager()

    @Published var snippets: [Snippet] = []
    private let saveKey = "UserSnippets"

    init() {
        loadSnippets()
    }

    private func loadSnippets() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else { return }
        if let savedSnippets = try? JSONDecoder().decode([Snippet].self, from: data) {
            snippets = savedSnippets
        }
    }

    private func saveSnippets() {
        if let encoded = try? JSONEncoder().encode(snippets) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }

    func addSnippet(_ snippet: Snippet) {
        // Check for duplicate trigger
        guard !snippets.contains(where: { $0.trigger.lowercased() == snippet.trigger.lowercased() }) else {
            return
        }
        snippets.insert(snippet, at: 0)
        saveSnippets()
    }

    func updateSnippet(_ snippet: Snippet) {
        if let index = snippets.firstIndex(where: { $0.id == snippet.id }) {
            snippets[index] = snippet
            saveSnippets()
        }
    }

    func deleteSnippet(_ snippet: Snippet) {
        snippets.removeAll { $0.id == snippet.id }
        saveSnippets()
    }

    func deleteSnippet(at offsets: IndexSet) {
        snippets.remove(atOffsets: offsets)
        saveSnippets()
    }
}

// MARK: - Main Snippets View
struct SnippetsView: View {
    @StateObject private var snippetsManager = SnippetsManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddSnippetModal = false
    @State private var snippetToEdit: Snippet? = nil
    @State private var searchText = ""

    // Sample snippets for the landing page
    private let sampleSnippets: [(trigger: String, replacement: String)] = [
        ("Linkedin", "https://www.linkedin.com/in/john-doe-9b0139134/"),
        ("intro email", "Hey, would love to find some time to chat later..."),
        ("my calendly link", "calendly.com/you/invite-name")
    ]

    private var filteredSnippets: [Snippet] {
        if searchText.isEmpty {
            return snippetsManager.snippets
        }
        return snippetsManager.snippets.filter {
            $0.trigger.localizedCaseInsensitiveContains(searchText) ||
            $0.replacement.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                headerSection

                // Landing/Promo Card
                snippetPromoCard

                // Existing Snippets List
                if !snippetsManager.snippets.isEmpty {
                    existingSnippetsSection
                }
            }
            .padding(40)
        }
        .frame(minWidth: 600, minHeight: 500)
        .background(Color(NSColor.controlBackgroundColor))
        .sheet(isPresented: $showAddSnippetModal) {
            AddEditSnippetModal(
                snippetsManager: snippetsManager,
                snippetToEdit: nil,
                prefilledTrigger: nil,
                prefilledReplacement: nil
            )
        }
        .sheet(item: $snippetToEdit) { snippet in
            AddEditSnippetModal(
                snippetsManager: snippetsManager,
                snippetToEdit: snippet,
                prefilledTrigger: nil,
                prefilledReplacement: nil
            )
        }
    }

    // MARK: - Header Section
    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Snippets")
                    .font(.title2)
                    .fontWeight(.bold)
            }

            Spacer()

            Button(action: {
                showAddSnippetModal = true
            }) {
                Text("Add new")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color(hex: "1A1A1A"))
                    .cornerRadius(8)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 8)
    }

    // MARK: - Promo Card
    private var snippetPromoCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Spacer()
                Button(action: {
                    // Dismiss/hide promo card - could add @AppStorage for this
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            Text("The stuff you shouldn't have to re-type.")
                .font(.system(size: 28, weight: .medium, design: .serif))
                .foregroundColor(.primary)

            VStack(alignment: .leading, spacing: 4) {
                Text("Save shortcuts to speak the things you type all the time—emails, links, addresses, bios—anything.")
                    .font(.system(size: 15))
                    .foregroundColor(.secondary)

                HStack(spacing: 0) {
                    Text("Just speak and SleekVoice expands them instantly")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                    Text(", without retyping or hunting through old messages.")
                        .font(.system(size: 15))
                        .foregroundColor(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            // Sample Snippets
            VStack(alignment: .leading, spacing: 12) {
                ForEach(sampleSnippets, id: \.trigger) { sample in
                    SampleSnippetRow(
                        trigger: sample.trigger,
                        replacement: sample.replacement,
                        onTap: {
                            // Open add modal with pre-filled values
                            snippetToEdit = nil
                            showAddSnippetModal = false
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                openAddModalWithPrefill(trigger: sample.trigger, replacement: sample.replacement)
                            }
                        }
                    )
                }
            }
            .padding(.top, 8)
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(hex: "FFFBEB"))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color(hex: "F5C846").opacity(0.3), lineWidth: 1)
        )
    }

    private func openAddModalWithPrefill(trigger: String, replacement: String) {
        let prefilledSnippet = Snippet(trigger: trigger, replacement: replacement)
        snippetToEdit = prefilledSnippet
    }

    // MARK: - Existing Snippets Section
    private var existingSnippetsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(filteredSnippets) { snippet in
                SnippetListRow(
                    snippet: snippet,
                    onEdit: {
                        snippetToEdit = snippet
                    },
                    onDelete: {
                        snippetsManager.deleteSnippet(snippet)
                    }
                )
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(colorScheme == .dark ? Color(hex: "1E1E1E") : Color(hex: "F5F5F5"))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.08), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Sample Snippet Row (for promo card)
struct SampleSnippetRow: View {
    let trigger: String
    let replacement: String
    let onTap: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Trigger pill
                Text(trigger)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.white)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.black.opacity(0.1), lineWidth: 1)
                    )

                Image(systemName: "arrow.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)

                // Replacement pill
                Text(replacement)
                    .font(.system(size: 14))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(hex: "3D3D3D"))
                    )

                Spacer()
            }
        }
        .buttonStyle(.plain)
        .opacity(isHovered ? 0.8 : 1.0)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - Snippet List Row (for existing snippets)
struct SnippetListRow: View {
    let snippet: Snippet
    let onEdit: () -> Void
    let onDelete: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(snippet.trigger)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.primary)

                Image(systemName: "arrow.right")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)

                Text(snippet.replacement)
                    .font(.system(size: 14))
                    .foregroundColor(.primary.opacity(0.8))
                    .lineLimit(1)

                Spacer()

                if isHovered {
                    HStack(spacing: 8) {
                        Button(action: onEdit) {
                            Image(systemName: "pencil")
                                .font(.system(size: 12))
                                .foregroundColor(colorScheme == .dark ? .white.opacity(0.6) : .black.opacity(0.5))
                                .padding(6)
                                .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08))
                                .cornerRadius(6)
                        }
                        .buttonStyle(.plain)

                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.system(size: 12))
                                .foregroundColor(.red.opacity(0.8))
                                .padding(6)
                                .background(Color.red.opacity(0.1))
                                .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(isHovered ? (colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.03)) : Color.clear)
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.15)) {
                    isHovered = hovering
                }
            }

            Divider()
                .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08))
        }
    }
}

// MARK: - Add/Edit Snippet Modal
struct AddEditSnippetModal: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var snippetsManager: SnippetsManager

    let snippetToEdit: Snippet?
    let prefilledTrigger: String?
    let prefilledReplacement: String?

    @State private var trigger: String = ""
    @State private var replacement: String = ""
    @State private var showError = false
    @State private var errorMessage = ""

    private var isEditing: Bool {
        snippetToEdit != nil && snippetsManager.snippets.contains(where: { $0.id == snippetToEdit?.id })
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(isEditing ? "Edit Snippet" : "Add New Snippet")
                    .font(.system(size: 18, weight: .semibold))

                Spacer()

                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 20)

            // Form Content
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Trigger Word/Phrase")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)

                    TextField("e.g., my email, linkedin, calendly link", text: $trigger)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color(hex: "F5F5F5"))
                        )
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Replacement Text")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)

                    TextEditor(text: $replacement)
                        .font(.system(size: 15))
                        .frame(height: 120)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color(hex: "F5F5F5"))
                        )
                        .scrollContentBackground(.hidden)
                }

                if showError {
                    Text(errorMessage)
                        .font(.system(size: 13))
                        .foregroundColor(.red)
                }

                Text("When you say the trigger word or phrase during dictation, SleekVoice will automatically replace it with your custom text.")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 28)

            Spacer()

            // Footer Buttons
            HStack {
                Button(action: { dismiss() }) {
                    Text("Cancel")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(colorScheme == .dark ? Color.white.opacity(0.1) : Color(hex: "F0F0F0"))
                        )
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: saveSnippet) {
                    Text(isEditing ? "Save Changes" : "Add Snippet")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color(hex: "A374FF"))
                        )
                }
                .buttonStyle(.plain)
                .disabled(trigger.isEmpty || replacement.isEmpty)
                .opacity(trigger.isEmpty || replacement.isEmpty ? 0.5 : 1.0)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
        .frame(width: 520, height: 480)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(colorScheme == .dark ? Color(hex: "1E1E1E") : Color.white)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .onAppear {
            if let snippet = snippetToEdit {
                trigger = snippet.trigger
                replacement = snippet.replacement
            } else if let prefillTrigger = prefilledTrigger {
                trigger = prefillTrigger
            }
            if let prefillReplacement = prefilledReplacement {
                replacement = prefillReplacement
            }
        }
    }

    private func saveSnippet() {
        let trimmedTrigger = trigger.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedReplacement = replacement.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedTrigger.isEmpty && !trimmedReplacement.isEmpty else {
            errorMessage = "Please fill in both fields"
            showError = true
            return
        }

        // Check for duplicate trigger (except when editing the same snippet)
        if let existing = snippetsManager.snippets.first(where: { $0.trigger.lowercased() == trimmedTrigger.lowercased() }),
           existing.id != snippetToEdit?.id {
            errorMessage = "A snippet with this trigger already exists"
            showError = true
            return
        }

        if isEditing, let existingSnippet = snippetToEdit {
            var updatedSnippet = existingSnippet
            updatedSnippet.trigger = trimmedTrigger
            updatedSnippet.replacement = trimmedReplacement
            snippetsManager.updateSnippet(updatedSnippet)
        } else {
            let newSnippet = Snippet(trigger: trimmedTrigger, replacement: trimmedReplacement)
            snippetsManager.addSnippet(newSnippet)
        }

        dismiss()
    }
}

// MARK: - Preview
#Preview {
    SnippetsView()
}
