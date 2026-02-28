import Foundation
import AppKit
import OSLog

// MARK: - Realtime Text Inserter
/// Handles inserting text at cursor position in real-time.
/// Uses Accessibility API (Grammarly-style) for reliable text replacement.
class RealtimeTextInserter {
    private let logger = Logger(subsystem: "com.bharatbvs.sleekvoice", category: "RealtimeTextInserter")

    // Track only what we've inserted in this session
    private var sessionInsertedLength = 0 // How many chars we've inserted
    private var lastInsertedText = ""
    private var isFirstInsertion = true
    private var needsSpaceBeforeNext = false
    private var isStopping = false
    private var totalTypedCharacterCount = 0

    // Track the cursor position at start of session for safety
    private var sessionStartCursorPosition: Int?

    init() {}

    // MARK: - Public Methods

    /// Handle a new partial transcript and insert the delta
    func handlePartialTranscript(_ newText: String) {
        processPartialTranscript(newText)
    }

    /// Handle committed transcript (final segment)
    func handleCommittedTranscript(_ text: String) {
        logger.notice("📝 Committed transcript received: \(text)")

        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else {
            lastInsertedText = ""
            isFirstInsertion = false
            needsSpaceBeforeNext = true
            logger.notice("📝 Empty commit - reset state for next segment")
            return
        }

        // Reset for next segment
        lastInsertedText = ""
        isFirstInsertion = false
        needsSpaceBeforeNext = true
        // Keep sessionInsertedLength as it tracks total chars we've added
        logger.notice("📝 Reset state for next segment after commit")
    }

    /// Mark that we're stopping - no more processing
    func stop() {
        isStopping = true
        logger.notice("📝 RealtimeTextInserter stopped")
    }

    /// Reset state for new session
    func reset() {
        sessionInsertedLength = 0
        lastInsertedText = ""
        isFirstInsertion = true
        needsSpaceBeforeNext = false
        isStopping = false
        totalTypedCharacterCount = 0
        sessionStartCursorPosition = nil
        logger.notice("📝 RealtimeTextInserter reset")
    }

    func getCurrentInsertedText() -> String {
        return lastInsertedText
    }

    func getTotalTypedCharacterCount() -> Int {
        return totalTypedCharacterCount
    }

    // MARK: - Text Processing with Accessibility API

    private func processPartialTranscript(_ newText: String) {
        guard !isStopping else {
            logger.debug("📝 Skipping - stopping")
            return
        }

        let cleanedText = newText.trimmingCharacters(in: .whitespaces)

        if cleanedText.isEmpty {
            logger.debug("📝 Skipping - empty text")
            return
        }

        if cleanedText == lastInsertedText {
            logger.debug("📝 Skipping - text unchanged")
            return
        }

        logger.notice("📝 Processing: '\(cleanedText)' (last: '\(self.lastInsertedText)', sessionLen: \(self.sessionInsertedLength))")

        if isFirstInsertion {
            // First insertion - just insert the text
            logger.notice("📝 First insertion: '\(cleanedText)'")
            if insertTextAtCursor(cleanedText) {
                sessionInsertedLength = cleanedText.count
                totalTypedCharacterCount = cleanedText.count
                lastInsertedText = cleanedText
                isFirstInsertion = false
            }

        } else if needsSpaceBeforeNext {
            // After commit - add space and new text
            let textWithSpace = " " + cleanedText
            logger.notice("📝 After commit - inserting with space: '\(textWithSpace)'")
            if insertTextAtCursor(textWithSpace) {
                sessionInsertedLength += textWithSpace.count
                totalTypedCharacterCount += textWithSpace.count
                lastInsertedText = cleanedText
                needsSpaceBeforeNext = false
            }

        } else {
            // Update existing text - replace what we previously inserted with new text
            let oldLength = lastInsertedText.count
            logger.notice("📝 Replacing \(oldLength) chars with '\(cleanedText)'")

            if replaceLastInsertedText(oldLength: oldLength, newText: cleanedText) {
                let lengthDiff = cleanedText.count - oldLength
                sessionInsertedLength += lengthDiff
                totalTypedCharacterCount = max(0, totalTypedCharacterCount + lengthDiff)
                lastInsertedText = cleanedText
            }
        }
    }

    // MARK: - Accessibility API Methods

    /// Insert text at current cursor position
    private func insertTextAtCursor(_ text: String) -> Bool {
        guard !text.isEmpty else { return true }
        guard AXIsProcessTrusted() else {
            logger.warning("⚠️ Accessibility not trusted")
            return false
        }

        // Try Accessibility API first (Grammarly-style)
        if insertViaAccessibility(text) {
            return true
        }

        // Fallback to paste
        logger.notice("📝 Falling back to paste for insertion")
        pasteText(text)
        return true
    }

    /// Replace the last inserted text with new text using Accessibility API
    private func replaceLastInsertedText(oldLength: Int, newText: String) -> Bool {
        guard AXIsProcessTrusted() else {
            logger.warning("⚠️ Accessibility not trusted")
            return false
        }

        // Try Accessibility API replacement (Grammarly-style)
        if AccessibilityTextReplacer.replaceText(originalLength: oldLength, with: newText) {
            return true
        }

        // Fallback: delete old text with backspaces, then type/paste new
        logger.notice("📝 AX replace failed, using keyboard fallback")
        deleteCharacters(count: oldLength)
        Thread.sleep(forTimeInterval: 0.01) // Small delay for reliability
        pasteText(newText)
        return true
    }

    /// Insert text using Accessibility API by appending at cursor
    private func insertViaAccessibility(_ text: String) -> Bool {
        guard let focusedElement = getFocusedElement() else {
            logger.debug("📝 Could not get focused element for insert")
            return false
        }

        // Get current text
        var textValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedElement,
              kAXValueAttribute as CFString, &textValue) == .success,
              let currentText = textValue as? String else {
            logger.debug("📝 Could not read text value")
            return false
        }

        // Get cursor position
        var selectedRange: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedElement,
              kAXSelectedTextRangeAttribute as CFString, &selectedRange) == .success else {
            logger.debug("📝 Could not read selection range")
            return false
        }

        var rangeValue = CFRange()
        guard AXValueGetValue(selectedRange as! AXValue, .cfRange, &rangeValue) else {
            logger.debug("📝 Could not parse range value")
            return false
        }

        let cursorPosition = min(max(0, rangeValue.location), currentText.count)

        // Insert text at cursor position
        guard let insertIndex = currentText.index(currentText.startIndex,
                                                   offsetBy: cursorPosition,
                                                   limitedBy: currentText.endIndex) else {
            return false
        }

        let beforeText = String(currentText[..<insertIndex])
        let afterText = String(currentText[insertIndex...])
        let updatedText = beforeText + text + afterText

        // Set the new text
        let setResult = AXUIElementSetAttributeValue(focusedElement,
                                                     kAXValueAttribute as CFString,
                                                     updatedText as CFString)

        guard setResult == .success else {
            logger.debug("📝 Could not set text value: \(setResult.rawValue)")
            return false
        }

        // Move cursor to end of inserted text
        let newCursorPosition = cursorPosition + text.count
        var newRange = CFRangeMake(newCursorPosition, 0)
        if let newRangeValue = AXValueCreate(.cfRange, &newRange) {
            AXUIElementSetAttributeValue(focusedElement,
                                         kAXSelectedTextRangeAttribute as CFString,
                                         newRangeValue)
        }

        logger.notice("✅ Inserted \(text.count) chars via Accessibility API")
        return true
    }

    private func getFocusedElement() -> AXUIElement? {
        let systemWideElement = AXUIElementCreateSystemWide()

        var focusedApp: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWideElement,
              kAXFocusedApplicationAttribute as CFString, &focusedApp) == .success else {
            return nil
        }

        var focusedElement: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedApp as! AXUIElement,
              kAXFocusedUIElementAttribute as CFString, &focusedElement) == .success else {
            return nil
        }

        return (focusedElement as! AXUIElement)
    }

    // MARK: - Fallback Methods

    private func pasteText(_ text: String) {
        guard !text.isEmpty else { return }

        ClipboardManager.setClipboard(text, transient: true)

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

    private func deleteCharacters(count: Int) {
        guard count > 0 else { return }

        let source = CGEventSource(stateID: .hidSystemState)
        let backspaceKeyCode: CGKeyCode = 0x33

        for i in 0..<count {
            if let keyDown = CGEvent(keyboardEventSource: source, virtualKey: backspaceKeyCode, keyDown: true) {
                keyDown.post(tap: .cghidEventTap)
            }
            if let keyUp = CGEvent(keyboardEventSource: source, virtualKey: backspaceKeyCode, keyDown: false) {
                keyUp.post(tap: .cghidEventTap)
            }
            if i < count - 1 {
                Thread.sleep(forTimeInterval: 0.003)
            }
        }
    }
}
