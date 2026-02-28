import Foundation
import AppKit

class CursorPaster {

    static func pasteAtCursor(_ text: String) {
        let pasteboard = NSPasteboard.general
        let preserveTranscript = UserDefaults.standard.bool(forKey: "preserveTranscriptInClipboard")

        let context = TextInsertionFormatter.getInsertionContext()
        let textToInsert = TextInsertionFormatter.formatTextForInsertion(text, context: context)

        var savedContents: [(NSPasteboard.PasteboardType, Data)] = []

        // Only save clipboard contents if we plan to restore them
        if !preserveTranscript {
            let currentItems = pasteboard.pasteboardItems ?? []

            for item in currentItems {
                for type in item.types {
                    if let data = item.data(forType: type) {
                        savedContents.append((type, data))
                    }
                }
            }
        }

        ClipboardManager.setClipboard(textToInsert, transient: !preserveTranscript)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            if UserDefaults.standard.bool(forKey: "UseAppleScriptPaste") {
                _ = pasteUsingAppleScript()
            } else {
                pasteUsingCommandV()
            }
        }

        if !preserveTranscript {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                if !savedContents.isEmpty {
                    pasteboard.clearContents()
                    for (type, data) in savedContents {
                        pasteboard.setData(data, forType: type)
                    }
                }
            }
        }
    }
    
    private static func pasteUsingAppleScript() -> Bool {
        guard AXIsProcessTrusted() else {
            return false
        }
        
        let script = """
        tell application "System Events"
            keystroke "v" using command down
        end tell
        """
        
        var error: NSDictionary?
        if let scriptObject = NSAppleScript(source: script) {
            _ = scriptObject.executeAndReturnError(&error)
            return error == nil
        }
        return false
    }
    
    private static func pasteUsingCommandV() {
        guard AXIsProcessTrusted() else {
            return
        }
        
        let source = CGEventSource(stateID: .hidSystemState)
        
        let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: true)
        let vDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true)
        let vUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false)
        let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: false)
        
        cmdDown?.flags = .maskCommand
        vDown?.flags = .maskCommand
        vUp?.flags = .maskCommand
        
        cmdDown?.post(tap: .cghidEventTap)
        vDown?.post(tap: .cghidEventTap)
        vUp?.post(tap: .cghidEventTap)
        cmdUp?.post(tap: .cghidEventTap)
    }

    // Simulate pressing the Return / Enter key
    static func pressEnter() {
        guard AXIsProcessTrusted() else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        let enterDown = CGEvent(keyboardEventSource: source, virtualKey: 0x24, keyDown: true)
        let enterUp = CGEvent(keyboardEventSource: source, virtualKey: 0x24, keyDown: false)
        enterDown?.post(tap: .cghidEventTap)
        enterUp?.post(tap: .cghidEventTap)
    }

    // Simulate pressing the Tab key
    static func pressTab() {
        guard AXIsProcessTrusted() else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        // 0x30 is the virtual key code for Tab
        let tabDown = CGEvent(keyboardEventSource: source, virtualKey: 0x30, keyDown: true)
        let tabUp = CGEvent(keyboardEventSource: source, virtualKey: 0x30, keyDown: false)
        tabDown?.post(tap: .cghidEventTap)
        tabUp?.post(tap: .cghidEventTap)
    }

    // Simulate pressing Tab key multiple times with delay between each press
    static func pressTabs(count: Int, delay: TimeInterval = 0.1) {
        guard count > 0 else { return }
        guard AXIsProcessTrusted() else { return }

        for i in 0..<count {
            DispatchQueue.main.asyncAfter(deadline: .now() + (delay * Double(i))) {
                pressTab()
            }
        }
    }

    // MARK: - Auto File Tagging

    /// Regex pattern to match @filename references (e.g., @Dashboard.tsx, @login.ts, @README.md)
    private static let fileTagPattern = #"@[\w\-\.]+\.\w+"#

    /// Parse text and split into segments around @filename tags
    /// Returns array of (text, isFileTag) tuples
    static func parseFileTagSegments(_ text: String) -> [(text: String, isFileTag: Bool)] {
        var segments: [(text: String, isFileTag: Bool)] = []

        guard let regex = try? NSRegularExpression(pattern: fileTagPattern, options: []) else {
            return [(text, false)]
        }

        let nsText = text as NSString
        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))

        if matches.isEmpty {
            return [(text, false)]
        }

        var lastEnd = 0
        for match in matches {
            // Add text before the match
            if match.range.location > lastEnd {
                let beforeRange = NSRange(location: lastEnd, length: match.range.location - lastEnd)
                let beforeText = nsText.substring(with: beforeRange)
                if !beforeText.isEmpty {
                    segments.append((beforeText, false))
                }
            }

            // Add the @filename match
            let matchText = nsText.substring(with: match.range)
            segments.append((matchText, true))

            lastEnd = match.range.location + match.range.length
        }

        // Add remaining text after last match
        if lastEnd < nsText.length {
            let afterText = nsText.substring(from: lastEnd)
            if !afterText.isEmpty {
                segments.append((afterText, false))
            }
        }

        return segments
    }

    /// Paste text with automatic Tab presses after each @filename tag to select from dropdown
    /// This enables file tagging in code editors like VS Code and Cursor
    /// Note: Tab is used to accept/select the file suggestion from the dropdown
    static func pasteWithFileTagging(_ text: String, completion: (() -> Void)? = nil) {
        let pasteboard = NSPasteboard.general
        let preserveTranscript = UserDefaults.standard.bool(forKey: "preserveTranscriptInClipboard")

        let context = TextInsertionFormatter.getInsertionContext()
        let textToInsert = TextInsertionFormatter.formatTextForInsertion(text, context: context)

        // Parse text into segments
        let segments = parseFileTagSegments(textToInsert)

        // If no file tags found, use regular paste
        let hasFileTags = segments.contains { $0.isFileTag }
        if !hasFileTags {
            pasteAtCursor(text)
            completion?()
            return
        }

        // Save clipboard contents if needed
        var savedContents: [(NSPasteboard.PasteboardType, Data)] = []
        if !preserveTranscript {
            let currentItems = pasteboard.pasteboardItems ?? []
            for item in currentItems {
                for type in item.types {
                    if let data = item.data(forType: type) {
                        savedContents.append((type, data))
                    }
                }
            }
        }

        // Calculate total time needed for all operations
        var currentDelay: TimeInterval = 0
        let pasteDelay: TimeInterval = 0.2   // Delay after each paste
        let dropdownWaitDelay: TimeInterval = 0.5  // Wait for dropdown to appear after @filename
        let afterSelectDelay: TimeInterval = 0.3   // Wait after selecting from dropdown

        // Schedule paste operations for each segment
        for segment in segments {
            let segmentText = segment.text
            let isFileTag = segment.isFileTag
            let delay = currentDelay

            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                ClipboardManager.setClipboard(segmentText, transient: true)

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    if UserDefaults.standard.bool(forKey: "UseAppleScriptPaste") {
                        _ = pasteUsingAppleScript()
                    } else {
                        pasteUsingCommandV()
                    }
                }
            }

            currentDelay += pasteDelay

            // If this is a file tag, wait for dropdown then press Tab to select
            if isFileTag {
                // Wait for dropdown to appear
                currentDelay += dropdownWaitDelay

                let tabPressDelay = currentDelay
                DispatchQueue.main.asyncAfter(deadline: .now() + tabPressDelay) {
                    // Press Tab to select/accept the file from dropdown
                    pressTab()
                }

                // Wait after selection for the file to be attached
                currentDelay += afterSelectDelay
            }
        }

        // Restore clipboard after all operations complete
        if !preserveTranscript && !savedContents.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + currentDelay + 0.5) {
                pasteboard.clearContents()
                for (type, data) in savedContents {
                    pasteboard.setData(data, forType: type)
                }
            }
        }

        // Call completion after ALL file tagging operations are done
        // This is when Auto Send (Enter) should be triggered - not during tagging
        DispatchQueue.main.asyncAfter(deadline: .now() + currentDelay + 0.2) {
            completion?()
        }
    }

    /// Get the count of file tags in text
    static func countFileTags(in text: String) -> Int {
        guard let regex = try? NSRegularExpression(pattern: fileTagPattern, options: []) else {
            return 0
        }
        let nsText = text as NSString
        return regex.numberOfMatches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
    }
}
