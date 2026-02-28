import SwiftUI
import SwiftData

// MARK: - Note Trigger Keywords Manager
class NoteTriggerKeywordsManager: ObservableObject {
    static let shared = NoteTriggerKeywordsManager()

    // Default trigger keywords
    static let defaultKeywords = [
        "save to notes",
        "save the note",
        "save note",
        "add to notes",
        "note this"
    ]

    @Published var allKeywords: [String] {
        didSet {
            saveAllKeywords()
        }
    }

    @Published var enabledKeywords: Set<String> {
        didSet {
            saveEnabledKeywords()
        }
    }

    @Published var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: "NoteTriggerEnabled")
        }
    }

    @Published var defaultCategory: NoteCategory {
        didSet {
            UserDefaults.standard.set(defaultCategory.rawValue, forKey: "NoteTriggerDefaultCategory")
        }
    }

    @Published var defaultColor: NoteColor {
        didSet {
            UserDefaults.standard.set(defaultColor.rawValue, forKey: "NoteTriggerDefaultColor")
        }
    }

    private let allKeywordsKey = "NoteTriggerAllKeywords"
    private let enabledKeywordsKey = "NoteTriggerEnabledKeywords"

    init() {
        // Load all keywords (default + custom)
        if let data = UserDefaults.standard.data(forKey: allKeywordsKey),
           let savedKeywords = try? JSONDecoder().decode([String].self, from: data) {
            self.allKeywords = savedKeywords
        } else {
            self.allKeywords = NoteTriggerKeywordsManager.defaultKeywords
        }

        // Load enabled keywords (default: all enabled)
        if let data = UserDefaults.standard.data(forKey: enabledKeywordsKey),
           let savedKeywords = try? JSONDecoder().decode(Set<String>.self, from: data) {
            self.enabledKeywords = savedKeywords
        } else {
            self.enabledKeywords = Set(NoteTriggerKeywordsManager.defaultKeywords)
        }

        // Load enabled state (default: true)
        self.isEnabled = UserDefaults.standard.object(forKey: "NoteTriggerEnabled") as? Bool ?? true

        // Load default category
        if let categoryRaw = UserDefaults.standard.string(forKey: "NoteTriggerDefaultCategory"),
           let category = NoteCategory(rawValue: categoryRaw) {
            self.defaultCategory = category
        } else {
            self.defaultCategory = .working
        }

        // Load default color
        if let colorRaw = UserDefaults.standard.string(forKey: "NoteTriggerDefaultColor"),
           let color = NoteColor(rawValue: colorRaw) {
            self.defaultColor = color
        } else {
            self.defaultColor = .none
        }
    }

    private func saveAllKeywords() {
        if let encoded = try? JSONEncoder().encode(allKeywords) {
            UserDefaults.standard.set(encoded, forKey: allKeywordsKey)
        }
    }

    private func saveEnabledKeywords() {
        if let encoded = try? JSONEncoder().encode(enabledKeywords) {
            UserDefaults.standard.set(encoded, forKey: enabledKeywordsKey)
        }
    }

    func addKeyword(_ keyword: String) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty, !allKeywords.contains(where: { $0.lowercased() == trimmed }) else { return }
        allKeywords.append(trimmed)
        enabledKeywords.insert(trimmed)
    }

    func deleteKeyword(_ keyword: String) {
        allKeywords.removeAll { $0 == keyword }
        enabledKeywords.remove(keyword)
    }

    func toggleKeyword(_ keyword: String) {
        if enabledKeywords.contains(keyword) {
            enabledKeywords.remove(keyword)
        } else {
            enabledKeywords.insert(keyword)
        }
    }

    func isKeywordEnabled(_ keyword: String) -> Bool {
        enabledKeywords.contains(keyword)
    }

    /// Check if text contains any enabled trigger keyword and extract note content
    func detectAndExtractNote(from text: String) -> (shouldSave: Bool, noteContent: String, triggerUsed: String?) {
        guard isEnabled else { return (false, text, nil) }

        let lowercasedText = text.lowercased()

        for keyword in enabledKeywords {
            let lowercasedKeyword = keyword.lowercased()

            // Check if text contains the trigger keyword
            if lowercasedText.contains(lowercasedKeyword) {
                // Remove the trigger keyword from the text to get the note content
                var noteContent = text

                // Try to remove the trigger phrase (case-insensitive)
                if let range = noteContent.range(of: keyword, options: .caseInsensitive) {
                    noteContent.removeSubrange(range)
                }

                // Clean up the note content
                noteContent = noteContent.trimmingCharacters(in: .whitespacesAndNewlines)

                // Remove leading/trailing punctuation that might be left over
                noteContent = noteContent.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?"))
                noteContent = noteContent.trimmingCharacters(in: .whitespacesAndNewlines)

                if !noteContent.isEmpty {
                    return (true, noteContent, keyword)
                }
            }
        }

        return (false, text, nil)
    }
}

// MARK: - Note Color
enum NoteColor: String, Codable, CaseIterable {
    case none = "none"
    case yellow = "yellow"
    case blue = "blue"
    case green = "green"
    case red = "red"
    case orange = "orange"
    case purple = "purple"

    var color: Color {
        switch self {
        case .none: return Color.clear
        case .yellow: return Color(hex: "FEF3C7")
        case .blue: return Color(hex: "DBEAFE")
        case .green: return Color(hex: "D1FAE5")
        case .red: return Color(hex: "FEE2E2")
        case .orange: return Color(hex: "FFEDD5")
        case .purple: return Color(hex: "EDE9FE")
        }
    }

    var darkColor: Color {
        switch self {
        case .none: return Color(hex: "1E1E1E")
        case .yellow: return Color(hex: "854D0E").opacity(0.3)
        case .blue: return Color(hex: "1E40AF").opacity(0.3)
        case .green: return Color(hex: "166534").opacity(0.3)
        case .red: return Color(hex: "991B1B").opacity(0.3)
        case .orange: return Color(hex: "9A3412").opacity(0.3)
        case .purple: return Color(hex: "6B21A8").opacity(0.3)
        }
    }

    var accentColor: Color {
        switch self {
        case .none: return Color.primary
        case .yellow: return Color(hex: "CA8A04")
        case .blue: return Color(hex: "2563EB")
        case .green: return Color(hex: "16A34A")
        case .red: return Color(hex: "DC2626")
        case .orange: return Color(hex: "EA580C")
        case .purple: return Color(hex: "9333EA")
        }
    }
}

// MARK: - Note Category
enum NoteCategory: String, Codable, CaseIterable {
    case working = "Working"
    case learning = "Learning"
    case usefulLinks = "Useful Links"
    case other = "Other"

    var icon: String {
        switch self {
        case .working: return "briefcase"
        case .learning: return "book"
        case .usefulLinks: return "link"
        case .other: return "folder"
        }
    }
}

// MARK: - Note Model
struct Note: Identifiable, Codable, Hashable {
    var id: UUID
    var content: String
    var dateCreated: Date
    var dateModified: Date
    var color: NoteColor
    var category: NoteCategory

    init(id: UUID = UUID(), content: String, dateCreated: Date = Date(), dateModified: Date = Date(), color: NoteColor = .none, category: NoteCategory = .working) {
        self.id = id
        self.content = content
        self.dateCreated = dateCreated
        self.dateModified = dateModified
        self.color = color
        self.category = category
    }
}

// MARK: - Notes Manager
class NotesManager: ObservableObject {
    static let shared = NotesManager()

    @Published var notes: [Note] = []
    private let saveKey = "UserNotesV2"

    init() {
        loadNotes()
    }

    private func loadNotes() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            // Try to migrate old notes
            migrateOldNotes()
            return
        }
        if let savedNotes = try? JSONDecoder().decode([Note].self, from: data) {
            notes = savedNotes.sorted { $0.dateModified > $1.dateModified }
        }
    }

    private func migrateOldNotes() {
        // Try to load old format notes
        guard let data = UserDefaults.standard.data(forKey: "UserNotes") else { return }
        if let oldNotes = try? JSONDecoder().decode([OldNote].self, from: data) {
            notes = oldNotes.map { oldNote in
                Note(id: oldNote.id, content: oldNote.content, dateCreated: oldNote.dateCreated, dateModified: oldNote.dateModified, color: .none, category: .working)
            }
            saveNotes()
        }
    }

    private func saveNotes() {
        if let encoded = try? JSONEncoder().encode(notes) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }

    func addNote(_ note: Note) {
        notes.insert(note, at: 0)
        saveNotes()
    }

    func updateNote(_ note: Note) {
        if let index = notes.firstIndex(where: { $0.id == note.id }) {
            var updatedNote = note
            updatedNote.dateModified = Date()
            notes[index] = updatedNote
            notes.sort { $0.dateModified > $1.dateModified }
            saveNotes()
        }
    }

    func deleteNote(_ note: Note) {
        notes.removeAll { $0.id == note.id }
        saveNotes()
    }

    func notesForCategory(_ category: NoteCategory) -> [Note] {
        return notes.filter { $0.category == category }
    }
}

// Old note format for migration
private struct OldNote: Codable {
    var id: UUID
    var content: String
    var dateCreated: Date
    var dateModified: Date
}

// MARK: - Main Notes View
struct NotesView: View {
    @StateObject private var notesManager = NotesManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    @State private var noteToEdit: Note? = nil
    @State private var showDeleteConfirmation = false
    @State private var noteToDelete: Note? = nil

    private var filteredNotes: [Note] {
        if searchText.isEmpty {
            return notesManager.notes
        }
        return notesManager.notes.filter { $0.content.localizedCaseInsensitiveContains(searchText) }
    }

    // Get notes for a specific category
    private func notesForCategory(_ category: NoteCategory) -> [Note] {
        filteredNotes.filter { $0.category == category }
    }

    // Categories that have notes
    private var categoriesWithNotes: [NoteCategory] {
        NoteCategory.allCases.filter { !notesForCategory($0).isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Note Input Section
                noteInputSection

                // Search bar
                searchSection

                // Notes by Category (Notebook Style)
                notesByCategorySection
            }
            .padding(40)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: 500)
        .background(colorScheme == .dark ? Color(NSColor.controlBackgroundColor) : Color(hex: "FFFDF7"))
        .sheet(item: $noteToEdit) { note in
            EditNoteModal(notesManager: notesManager, note: note)
        }
        .alert("Delete Note", isPresented: $showDeleteConfirmation) {
            Button("Cancel", role: .cancel) {
                noteToDelete = nil
            }
            Button("Delete", role: .destructive) {
                if let note = noteToDelete {
                    notesManager.deleteNote(note)
                }
                noteToDelete = nil
            }
        } message: {
            Text("Are you sure you want to delete this note?")
        }
    }

    // MARK: - Note Input Section
    private var noteInputSection: some View {
        NoteInputView(notesManager: notesManager)
    }

    // MARK: - Search Section
    private var searchSection: some View {
        HStack {
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)

                TextField("Search notes...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .frame(width: 150)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.03))
            )
        }
    }

    // MARK: - Notes by Category Section (Notebook Style)
    private var notesByCategorySection: some View {
        LazyVGrid(columns: [
            GridItem(.adaptive(minimum: 280, maximum: 500), spacing: 0)
        ], alignment: .leading, spacing: 0) {
            ForEach(NoteCategory.allCases, id: \.self) { category in
                NotebookCategoryColumn(
                    category: category,
                    notes: notesForCategory(category),
                    onEdit: { note in noteToEdit = note },
                    onDelete: { note in
                        noteToDelete = note
                        showDeleteConfirmation = true
                    },
                    notesManager: notesManager
                )
            }
        }
        .frame(maxWidth: .infinity, minHeight: 400)
    }
}

// MARK: - Notebook Category Column
struct NotebookCategoryColumn: View {
    let category: NoteCategory
    let notes: [Note]
    let onEdit: (Note) -> Void
    let onDelete: (Note) -> Void
    @ObservedObject var notesManager: NotesManager
    @Environment(\.colorScheme) private var colorScheme

    // Transparent to show parent yellow background
    private var notebookBackground: Color {
        Color.clear
    }

    private var lineColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.06) : Color(hex: "E8E4D9")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Category Header - light gray color
            Text(category.rawValue)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(colorScheme == .dark ? Color.white.opacity(0.4) : Color.gray.opacity(0.8))
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

            // Notes with notebook lines
            VStack(alignment: .leading, spacing: 0) {
                ForEach(notes) { note in
                    NotebookNoteRow(
                        note: note,
                        onEdit: { onEdit(note) },
                        onDelete: { onDelete(note) },
                        notesManager: notesManager,
                        lineColor: lineColor
                    )
                }

                // Empty lines to fill space (notebook effect)
                ForEach(0..<max(0, 8 - notes.count), id: \.self) { _ in
                    Rectangle()
                        .fill(Color.clear)
                        .frame(height: 44)
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(lineColor)
                                .frame(height: 1)
                        }
                }
            }
            .padding(.horizontal, 16)

            Spacer()
        }
        .frame(minWidth: 260, maxWidth: .infinity)
        .background(notebookBackground)
    }
}

// MARK: - Notebook Note Row
struct NotebookNoteRow: View {
    let note: Note
    let onEdit: () -> Void
    let onDelete: () -> Void
    @ObservedObject var notesManager: NotesManager
    let lineColor: Color
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.text")
                .font(.system(size: 13))
                .foregroundColor(note.color == .none ? .secondary : note.color.accentColor)

            Text(note.content.components(separatedBy: .newlines).first ?? "")
                .font(.system(size: 14))
                .foregroundColor(note.color == .none ? .primary : note.color.accentColor)
                .lineLimit(1)

            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            note.color == .none
                ? Color.clear
                : note.color.color.opacity(colorScheme == .dark ? 0.3 : 0.6)
        )
        .cornerRadius(note.color == .none ? 0 : 6)
        .overlay(alignment: .bottom) {
            // Notebook line under each row
            Rectangle()
                .fill(lineColor)
                .frame(height: 1)
        }
        .overlay(alignment: .trailing) {
            if isHovered {
                HStack(spacing: 4) {
                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                            .font(.system(size: 11))
                            .foregroundColor(.white)
                            .padding(5)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)

                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundColor(.white)
                            .padding(5)
                            .background(Color.red.opacity(0.8))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.trailing, 8)
                .transition(.opacity)
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .onTapGesture {
            onEdit()
        }
    }
}

// MARK: - Note Card View (Calendar Style)
struct NoteCardView: View {
    let note: Note
    let onEdit: () -> Void
    let onDelete: () -> Void
    @ObservedObject var notesManager: NotesManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    private var cardBackground: Color {
        if note.color == .none {
            return colorScheme == .dark ? Color(hex: "2A2A2A") : Color.white
        } else {
            return note.color.color
        }
    }

    private var textColor: Color {
        if note.color == .none {
            return .primary
        } else {
            return note.color.accentColor
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.system(size: 12))
                .foregroundColor(textColor.opacity(0.7))

            Text(note.content.components(separatedBy: .newlines).first ?? "")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(textColor)
                .lineLimit(1)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(note.color == .none ? (colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08)) : Color.clear, lineWidth: 1)
        )
        .overlay(alignment: .topTrailing) {
            if isHovered {
                HStack(spacing: 2) {
                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                            .font(.system(size: 10))
                            .foregroundColor(.white)
                            .padding(4)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)

                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.system(size: 10))
                            .foregroundColor(.white)
                            .padding(4)
                            .background(Color.red.opacity(0.8))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(4)
                .transition(.opacity)
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .onTapGesture {
            onEdit()
        }
    }
}

// MARK: - Note Category Section
struct NoteCategorySection: View {
    let category: NoteCategory
    let notes: [Note]
    let onEdit: (Note) -> Void
    let onDelete: (Note) -> Void
    @ObservedObject var notesManager: NotesManager
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Category Header
            HStack(spacing: 8) {
                Image(systemName: category.icon)
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                Text(category.rawValue)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)
            }

            // Notes List
            VStack(alignment: .leading, spacing: 0) {
                ForEach(notes) { note in
                    NoteRowView(
                        note: note,
                        onEdit: { onEdit(note) },
                        onDelete: { onDelete(note) },
                        notesManager: notesManager
                    )
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(colorScheme == .dark ? Color(hex: "1E1E1E") : Color(hex: "FAFAFA"))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.05), lineWidth: 1)
            )
        }
    }
}

// MARK: - Note Row View
struct NoteRowView: View {
    let note: Note
    let onEdit: () -> Void
    let onDelete: () -> Void
    @ObservedObject var notesManager: NotesManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            // Color indicator / Icon
            Image(systemName: "doc.text")
                .font(.system(size: 14))
                .foregroundColor(note.color == .none ? .secondary : note.color.accentColor)

            // Content
            Text(note.content.components(separatedBy: .newlines).first ?? "")
                .font(.system(size: 14))
                .foregroundColor(.primary)
                .lineLimit(1)

            Spacer()

            // Color badge if colored - always use light pastel color for visibility
            if note.color != .none {
                RoundedRectangle(cornerRadius: 4)
                    .fill(note.color.color)
                    .frame(width: 60, height: 24)
                    .overlay(
                        Text(note.content.components(separatedBy: .newlines).first?.prefix(8) ?? "")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(note.color.accentColor)
                            .lineLimit(1)
                    )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            note.color == .none
                ? Color.clear
                : note.color.color.opacity(colorScheme == .dark ? 0.15 : 0.4)
        )
        .overlay(alignment: .trailing) {
            // Actions overlay on hover - positioned absolutely
            if isHovered {
                HStack(spacing: 4) {
                    // Color picker menu
                    Menu {
                        ForEach(NoteColor.allCases, id: \.self) { color in
                            Button(action: {
                                var updatedNote = note
                                updatedNote.color = color
                                notesManager.updateNote(updatedNote)
                            }) {
                                HStack {
                                    Circle()
                                        .fill(color == .none ? Color.gray : color.color)
                                        .frame(width: 12, height: 12)
                                    Text(color == .none ? "No Color" : color.rawValue.capitalized)
                                    if note.color == color {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "paintpalette")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .padding(4)
                            .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
                            .cornerRadius(4)
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 24)

                    // Category picker menu
                    Menu {
                        ForEach(NoteCategory.allCases, id: \.self) { category in
                            Button(action: {
                                var updatedNote = note
                                updatedNote.category = category
                                notesManager.updateNote(updatedNote)
                            }) {
                                HStack {
                                    Image(systemName: category.icon)
                                    Text(category.rawValue)
                                    if note.category == category {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .padding(4)
                            .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
                            .cornerRadius(4)
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 24)

                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .padding(4)
                            .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)

                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundColor(.red.opacity(0.8))
                            .padding(4)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(colorScheme == .dark ? Color(hex: "2A2A2A") : Color.white)
                        .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
                )
                .padding(.trailing, 12)
                .transition(.opacity)
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .onTapGesture {
            onEdit()
        }
    }
}

// MARK: - Note Input View
struct NoteInputView: View {
    @ObservedObject var notesManager: NotesManager
    @StateObject private var triggerManager = NoteTriggerKeywordsManager.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var noteText = ""
    @State private var selectedColor: NoteColor = .none
    @State private var selectedCategory: NoteCategory = .working
    @State private var showKeywordPicker = false
    @FocusState private var isTextFieldFocused: Bool

    private var isEmpty: Bool {
        noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var inputBackground: Color {
        colorScheme == .dark ? Color(hex: "1E1E1E") : Color.white
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Text Editor with placeholder
            ZStack(alignment: .topLeading) {
                // Text Editor
                TextEditor(text: $noteText)
                    .font(.system(size: 15))
                    .frame(minHeight: 100, maxHeight: 140)
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .focused($isTextFieldFocused)

                // Placeholder text - aligned with TextEditor cursor position
                if noteText.isEmpty && !isTextFieldFocused {
                    Text("For quick thoughts you want to come back to...")
                        .font(.system(size: 15))
                        .foregroundColor(.secondary.opacity(0.6))
                        .padding(.top, 24)
                        .padding(.leading, 21)
                        .allowsHitTesting(false)
                }
            }

            // Bottom toolbar - matching Edit Modal style
            Divider()
                .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08))

            HStack(spacing: 12) {
                // Color picker circles
                HStack(spacing: 4) {
                    ForEach(NoteColor.allCases, id: \.self) { color in
                        Button(action: { selectedColor = color }) {
                            Circle()
                                .fill(color == .none ? Color.gray.opacity(0.4) : color.color)
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle()
                                        .stroke(selectedColor == color ? Color(hex: "A374FF") : Color.clear, lineWidth: 2)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider()
                    .frame(height: 20)

                // Category picker
                Menu {
                    ForEach(NoteCategory.allCases, id: \.self) { category in
                        Button(action: { selectedCategory = category }) {
                            Label(category.rawValue, systemImage: category.icon)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: selectedCategory.icon)
                            .font(.system(size: 12))
                        Text(selectedCategory.rawValue)
                            .font(.system(size: 12))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9))
                    }
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.04))
                    .cornerRadius(5)
                }
                .menuStyle(.borderlessButton)

                // Trigger keywords picker
                Button(action: { showKeywordPicker = true }) {
                    HStack(spacing: 4) {
                        Image(systemName: "mic.badge.plus")
                            .font(.system(size: 12))
                        Text("Voice Triggers")
                            .font(.system(size: 12))
                        Circle()
                            .fill(triggerManager.isEnabled ? Color.green : Color.gray)
                            .frame(width: 6, height: 6)
                    }
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.04))
                    .cornerRadius(5)
                }
                .buttonStyle(.plain)

                Spacer()

                // Save button
                Button(action: saveNote) {
                    Text("Save")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(isEmpty ? Color.gray : Color(hex: "A374FF"))
                        )
                }
                .buttonStyle(.plain)
                .disabled(isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(inputBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.1), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $showKeywordPicker) {
            NoteTriggerKeywordsSheet(triggerManager: triggerManager)
        }
    }

    private func saveNote() {
        let trimmedText = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        let newNote = Note(content: trimmedText, color: selectedColor, category: selectedCategory)
        notesManager.addNote(newNote)
        noteText = ""
        selectedColor = .none
        isTextFieldFocused = false
    }
}

// MARK: - Note Trigger Keywords Sheet
struct NoteTriggerKeywordsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var triggerManager: NoteTriggerKeywordsManager
    @State private var newKeyword: String = ""
    @State private var showAddField: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Voice Triggers for Notes")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Say these phrases while recording to save notes automatically")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 16)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Enable/Disable toggle
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Enable Voice Triggers")
                                .font(.system(size: 14, weight: .medium))
                            Text("When enabled, saying trigger phrases will auto-save notes")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Toggle("", isOn: $triggerManager.isEnabled)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color(hex: "F5F5F5"))
                    )

                    // Default settings section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Default Settings for Voice Notes")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.secondary)

                        HStack(spacing: 16) {
                            // Default category
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Category")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)

                                Menu {
                                    ForEach(NoteCategory.allCases, id: \.self) { category in
                                        Button(action: { triggerManager.defaultCategory = category }) {
                                            Label(category.rawValue, systemImage: category.icon)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: triggerManager.defaultCategory.icon)
                                            .font(.system(size: 12))
                                        Text(triggerManager.defaultCategory.rawValue)
                                            .font(.system(size: 12))
                                        Image(systemName: "chevron.up.chevron.down")
                                            .font(.system(size: 9))
                                    }
                                    .foregroundColor(.primary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
                                    .cornerRadius(6)
                                }
                                .menuStyle(.borderlessButton)
                            }

                            // Default color
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Color")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)

                                HStack(spacing: 4) {
                                    ForEach(NoteColor.allCases, id: \.self) { color in
                                        Button(action: { triggerManager.defaultColor = color }) {
                                            Circle()
                                                .fill(color == .none ? Color.gray.opacity(0.4) : color.color)
                                                .frame(width: 20, height: 20)
                                                .overlay(
                                                    Circle()
                                                        .stroke(triggerManager.defaultColor == color ? Color(hex: "A374FF") : Color.clear, lineWidth: 2)
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color(hex: "F5F5F5"))
                    )

                    // Trigger keywords section
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Trigger Keywords")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.secondary)

                            Spacer()

                            Button(action: {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    showAddField.toggle()
                                    if !showAddField {
                                        newKeyword = ""
                                    }
                                }
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: showAddField ? "xmark" : "plus")
                                        .font(.system(size: 11, weight: .medium))
                                    Text(showAddField ? "Cancel" : "Add")
                                        .font(.system(size: 12, weight: .medium))
                                }
                                .foregroundColor(showAddField ? .secondary : Color(hex: "A374FF"))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(showAddField ? (colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05)) : Color(hex: "A374FF").opacity(0.15))
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        VStack(spacing: 0) {
                            // Add new keyword field
                            if showAddField {
                                HStack(spacing: 10) {
                                    TextField("Enter trigger phrase...", text: $newKeyword)
                                        .textFieldStyle(.plain)
                                        .font(.system(size: 14))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.04))
                                        )
                                        .onSubmit {
                                            addNewKeyword()
                                        }

                                    Button(action: addNewKeyword) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 22))
                                            .foregroundColor(newKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray : Color(hex: "A374FF"))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(newKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)

                                Divider()
                                    .padding(.leading, 16)
                            }

                            // Existing keywords
                            ForEach(triggerManager.allKeywords, id: \.self) { keyword in
                                TriggerKeywordRow(
                                    keyword: keyword,
                                    isEnabled: triggerManager.isKeywordEnabled(keyword),
                                    onToggle: { triggerManager.toggleKeyword(keyword) },
                                    onDelete: { triggerManager.deleteKeyword(keyword) }
                                )

                                if keyword != triggerManager.allKeywords.last {
                                    Divider()
                                        .padding(.leading, 16)
                                }
                            }
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(colorScheme == .dark ? Color(hex: "1E1E1E") : Color.white)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08), lineWidth: 1)
                        )
                    }

                    // How it works section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("How it works")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.secondary)

                        Text("When you finish recording, if your transcription contains any enabled trigger phrase, the note content will be automatically saved (without the trigger phrase itself).")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("Example: \"Save to notes buy groceries tomorrow\" → Saves \"buy groceries tomorrow\"")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(.secondary.opacity(0.8))
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.03))
                            )
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(hex: "FEF3C7").opacity(colorScheme == .dark ? 0.15 : 1))
                    )
                }
                .padding(24)
            }

            // Footer
            Divider()

            HStack {
                Spacer()

                Button(action: { dismiss() }) {
                    Text("Done")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color(hex: "A374FF"))
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(width: 480, height: 600)
        .background(colorScheme == .dark ? Color(hex: "1E1E1E") : Color.white)
    }

    private func addNewKeyword() {
        let trimmed = newKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        triggerManager.addKeyword(trimmed)
        newKeyword = ""
        showAddField = false
    }
}

// MARK: - Trigger Keyword Row
struct TriggerKeywordRow: View {
    let keyword: String
    let isEnabled: Bool
    let onToggle: () -> Void
    let onDelete: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered: Bool = false

    var body: some View {
        HStack {
            Text("\"\(keyword)\"")
                .font(.system(size: 14))
                .foregroundColor(.primary)

            Spacer()

            if isHovered {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .foregroundColor(.red.opacity(0.8))
                        .padding(6)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }

            Toggle("", isOn: Binding(
                get: { isEnabled },
                set: { _ in onToggle() }
            ))
            .toggleStyle(.switch)
            .labelsHidden()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(isHovered ? (colorScheme == .dark ? Color.white.opacity(0.03) : Color.black.opacity(0.02)) : Color.clear)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - Edit Note Modal
struct EditNoteModal: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var notesManager: NotesManager
    let note: Note

    @State private var content: String = ""
    @State private var selectedColor: NoteColor = .none
    @State private var selectedCategory: NoteCategory = .working

    private var pageBackground: Color {
        colorScheme == .dark ? Color(hex: "1E1E1E") : Color(hex: "FFFFFF")
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar with close button
            HStack {
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 28, height: 28)
                        .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            // Page content - Notion style
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Main text editor - large readable format
                    TextEditor(text: $content)
                        .font(.system(size: 16, weight: .regular, design: .default))
                        .lineSpacing(6)
                        .frame(minHeight: 300)
                        .scrollContentBackground(.hidden)
                        .background(Color.clear)

                    Spacer(minLength: 20)
                }
                .padding(.horizontal, 32)
                .padding(.top, 8)
            }

            // Bottom toolbar
            VStack(spacing: 0) {
                Divider()
                    .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.08))

                HStack(spacing: 12) {
                    // Color picker
                    HStack(spacing: 4) {
                        ForEach(NoteColor.allCases, id: \.self) { color in
                            Button(action: { selectedColor = color }) {
                                Circle()
                                    .fill(color == .none ? Color.gray.opacity(0.4) : color.color)
                                    .frame(width: 20, height: 20)
                                    .overlay(
                                        Circle()
                                            .stroke(selectedColor == color ? Color(hex: "A374FF") : Color.clear, lineWidth: 2)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Divider()
                        .frame(height: 20)

                    // Category picker
                    Menu {
                        ForEach(NoteCategory.allCases, id: \.self) { category in
                            Button(action: { selectedCategory = category }) {
                                Label(category.rawValue, systemImage: category.icon)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: selectedCategory.icon)
                                .font(.system(size: 12))
                            Text(selectedCategory.rawValue)
                                .font(.system(size: 12))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9))
                        }
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.04))
                        .cornerRadius(5)
                    }
                    .menuStyle(.borderlessButton)

                    Spacer()

                    // Created date
                    Text(formatFullDate(note.dateCreated))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary.opacity(0.7))

                    // Save button
                    Button(action: saveNote) {
                        Text("Save")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color(hex: "A374FF"))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .opacity(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1.0)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
        }
        .frame(width: 600, height: 500)
        .background(pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .onAppear {
            content = note.content
            selectedColor = note.color
            selectedCategory = note.category
        }
    }

    private func saveNote() {
        let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedContent.isEmpty else { return }

        var updatedNote = note
        updatedNote.content = trimmedContent
        updatedNote.color = selectedColor
        updatedNote.category = selectedCategory
        notesManager.updateNote(updatedNote)
        dismiss()
    }

    private func formatFullDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy 'at' h:mm a"
        return formatter.string(from: date)
    }
}

// MARK: - Preview
#Preview {
    NotesView()
}
