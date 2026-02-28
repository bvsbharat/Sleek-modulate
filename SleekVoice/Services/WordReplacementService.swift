import Foundation

class WordReplacementService {
    static let shared = WordReplacementService()

    private init() {}

    func applyReplacements(to text: String) -> String {
        var modifiedText = text

        // First, apply user snippets from SnippetsManager
        modifiedText = applySnippets(to: modifiedText)

        // Then, apply word replacements
        guard let replacements = UserDefaults.standard.dictionary(forKey: "wordReplacements") as? [String: String],
              !replacements.isEmpty else {
            return modifiedText
        }
        
        // Apply replacements (case-insensitive)
        for (originalGroup, replacement) in replacements {
            // Split comma-separated originals at apply time only
            let variants = originalGroup
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

            for original in variants {
                let usesBoundaries = usesWordBoundaries(for: original)

                if usesBoundaries {
                    // Word-boundary regex for full original string
                    let pattern = "\\b\(NSRegularExpression.escapedPattern(for: original))\\b"
                    if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
                        let range = NSRange(modifiedText.startIndex..., in: modifiedText)
                        modifiedText = regex.stringByReplacingMatches(
                            in: modifiedText,
                            options: [],
                            range: range,
                            withTemplate: replacement
                        )
                    }
                } else {
                    // Fallback substring replace for non-spaced scripts
                    modifiedText = modifiedText.replacingOccurrences(of: original, with: replacement, options: .caseInsensitive)
                }
            }
        }
        
        return modifiedText
    }

    private func usesWordBoundaries(for text: String) -> Bool {
        // Returns false for languages without spaces (CJK, Thai), true for spaced languages
        let nonSpacedScripts: [ClosedRange<UInt32>] = [
            0x3040...0x309F, // Hiragana
            0x30A0...0x30FF, // Katakana
            0x4E00...0x9FFF, // CJK Unified Ideographs
            0xAC00...0xD7AF, // Hangul Syllables
            0x0E00...0x0E7F, // Thai
        ]

        for scalar in text.unicodeScalars {
            for range in nonSpacedScripts {
                if range.contains(scalar.value) {
                    return false
                }
            }
        }

        return true
    }

    private func applySnippets(to text: String) -> String {
        guard let data = UserDefaults.standard.data(forKey: "UserSnippets"),
              let snippets = try? JSONDecoder().decode([SnippetData].self, from: data),
              !snippets.isEmpty else {
            return text
        }

        var modifiedText = text

        for snippet in snippets {
            let trigger = snippet.trigger
            let replacement = snippet.replacement
            let usesBoundaries = usesWordBoundaries(for: trigger)

            if usesBoundaries {
                // Word-boundary regex for the trigger (case-insensitive)
                let pattern = "\\b\(NSRegularExpression.escapedPattern(for: trigger))\\b"
                if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
                    let range = NSRange(modifiedText.startIndex..., in: modifiedText)
                    modifiedText = regex.stringByReplacingMatches(
                        in: modifiedText,
                        options: [],
                        range: range,
                        withTemplate: replacement
                    )
                }
            } else {
                modifiedText = modifiedText.replacingOccurrences(of: trigger, with: replacement, options: .caseInsensitive)
            }
        }

        return modifiedText
    }
}

// Local struct to decode snippets (mirrors Snippet from SnippetsView)
private struct SnippetData: Codable {
    let id: UUID
    let trigger: String
    let replacement: String
    let dateAdded: Date
}
