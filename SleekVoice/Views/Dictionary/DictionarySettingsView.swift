import SwiftUI

struct DictionarySettingsView: View {
    @State private var selectedSection: DictionarySection = .replacements
    let whisperPrompt: WhisperPrompt
    
    enum DictionarySection: String, CaseIterable {
        case replacements = "Word Replacements"
        case spellings = "Correct Spellings"
        
        var description: String {
            switch self {
            case .spellings:
                return "Add words to help Slick recognize them properly"
            case .replacements:
                return "Automatically replace specific words/phrases with custom formatted text "
            }
        }
        
        var icon: String {
            switch self {
            case .spellings:
                return "character.book.closed.fill"
            case .replacements:
                return "arrow.2.squarepath"
            }
        }
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                headerSection
                sectionSelector
                selectedSectionContent
            }
            .padding(40)
        }
        .frame(minWidth: 600, minHeight: 500)
        .background(Color(NSColor.controlBackgroundColor))
    }

    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Dictionary")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Text(selectedSection.rawValue)
                    .font(.title2)
                    .fontWeight(.bold)
            }

            Spacer()

            HStack(spacing: 12) {
                Button(action: {
                    DictionaryImportExportService.shared.importDictionary()
                }) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 16))
                        .foregroundColor(.primary.opacity(0.7))
                        .padding(10)
                        .background(Color.primary.opacity(0.05))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Import dictionary items and word replacements")

                Button(action: {
                    DictionaryImportExportService.shared.exportDictionary()
                }) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16))
                        .foregroundColor(.primary.opacity(0.7))
                        .padding(10)
                        .background(Color.primary.opacity(0.05))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Export dictionary items and word replacements")
            }
        }
        .padding(.vertical, 8)
    }

    private var sectionSelector: some View {
        HStack(spacing: 12) {
            ForEach(DictionarySection.allCases, id: \.self) { section in
                Button(action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        selectedSection = section
                    }
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: section.icon)
                            .font(.system(size: 14))
                        Text(section.rawValue)
                            .font(.system(size: 14, weight: selectedSection == section ? .semibold : .medium))
                    }
                    .foregroundColor(selectedSection == section ? .primary : .primary.opacity(0.7))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        CardBackground(isSelected: selectedSection == section, cornerRadius: 22)
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }

            Spacer()
        }
        .padding(.bottom, 8)
    }
    
    private var selectedSectionContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            switch selectedSection {
            case .spellings:
                DictionaryView(whisperPrompt: whisperPrompt)
                    .background(CardBackground(isSelected: false))
            case .replacements:
                WordReplacementView()
                    .background(CardBackground(isSelected: false))
            }
        }
    }
}

