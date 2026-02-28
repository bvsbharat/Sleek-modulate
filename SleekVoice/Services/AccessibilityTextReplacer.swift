import Foundation
import AppKit
import OSLog

// MARK: - Accessibility Text Replacer
/// Direct text replacement using macOS Accessibility API (Grammarly-style)
/// This approach reads the actual text from the focused field, modifies it,
/// and writes it back - avoiding keystroke simulation issues.
class AccessibilityTextReplacer {
    private static let logger = Logger(subsystem: "com.bharatbvs.sleekvoice",
                                        category: "AccessibilityTextReplacer")

    /// Check if the current focused app supports accessibility text insertion
    /// Used to determine if realtime mode can work with the current app
    /// - Returns: true if the current focused element supports AX text reading/writing
    static func canInsertTextViaAccessibility() -> Bool {
        guard AXIsProcessTrusted() else { return false }
        guard let focusedElement = getFocusedElement() else { return false }

        // Check if we can read text value
        var textValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedElement,
              kAXValueAttribute as CFString, &textValue) == .success else {
            return false
        }

        // Check if we can read selection/cursor
        var selectedRange: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedElement,
              kAXSelectedTextRangeAttribute as CFString, &selectedRange) == .success else {
            return false
        }

        return true
    }

    /// Replace text at current cursor position using Accessibility API
    /// - Parameters:
    ///   - originalLength: Number of characters to replace (backwards from cursor)
    ///   - newText: The replacement text
    /// - Returns: true if successful, false if fallback needed
    static func replaceText(originalLength: Int, with newText: String) -> Bool {
        guard AXIsProcessTrusted() else {
            logger.warning("⚠️ Accessibility not trusted")
            return false
        }

        guard let focusedElement = getFocusedElement() else {
            logger.warning("⚠️ Could not get focused element")
            return false
        }

        // Get current text value from the focused element
        var textValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedElement,
              kAXValueAttribute as CFString, &textValue) == .success,
              let currentText = textValue as? String else {
            logger.warning("⚠️ Could not read text value from focused element")
            return false
        }

        // Get current selection/cursor position
        var selectedRange: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedElement,
              kAXSelectedTextRangeAttribute as CFString, &selectedRange) == .success else {
            logger.warning("⚠️ Could not read selection range")
            return false
        }

        var rangeValue = CFRange()
        guard AXValueGetValue(selectedRange as! AXValue, .cfRange, &rangeValue) else {
            logger.warning("⚠️ Could not parse range value")
            return false
        }

        let rawCursorPosition = rangeValue.location

        // Clamp cursor position to valid range (can be beyond text length in some apps)
        // This handles cases where cursor position reports higher than text length
        let cursorPosition = min(max(0, rawCursorPosition), currentText.count)

        if rawCursorPosition != cursorPosition {
            logger.notice("📝 Clamped cursor position from \(rawCursorPosition) to \(cursorPosition) (text length: \(currentText.count))")
        }

        // Calculate the range to replace (originalLength chars before cursor)
        // Also clamp originalLength to not exceed available characters before cursor
        let safeOriginalLength = min(originalLength, cursorPosition)
        let replaceStart = max(0, cursorPosition - safeOriginalLength)
        let replaceLength = cursorPosition - replaceStart

        logger.notice("📝 AX Replace: cursor=\(cursorPosition), replaceStart=\(replaceStart), replaceLength=\(replaceLength)")

        // Build new text: [text before replace range] + [new text] + [text after cursor]
        // Use safe index operations to prevent crashes
        guard let startIndex = currentText.index(currentText.startIndex,
                                                  offsetBy: replaceStart,
                                                  limitedBy: currentText.endIndex),
              let endIndex = currentText.index(currentText.startIndex,
                                               offsetBy: cursorPosition,
                                               limitedBy: currentText.endIndex) else {
            logger.warning("⚠️ Could not calculate string indices safely")
            return false
        }

        let beforeText = String(currentText[..<startIndex])
        let afterText = String(currentText[endIndex...])
        let updatedText = beforeText + newText + afterText

        logger.notice("📝 AX Replace: beforeLen=\(beforeText.count), newLen=\(newText.count), afterLen=\(afterText.count)")

        // Set the new text value
        let setResult = AXUIElementSetAttributeValue(focusedElement,
                                                     kAXValueAttribute as CFString,
                                                     updatedText as CFString)

        guard setResult == .success else {
            logger.warning("⚠️ Could not set text value: \(setResult.rawValue)")
            return false
        }

        // Update cursor position to end of inserted text
        let newCursorPosition = replaceStart + newText.count
        var newRange = CFRangeMake(newCursorPosition, 0)
        if let newRangeValue = AXValueCreate(.cfRange, &newRange) {
            let cursorResult = AXUIElementSetAttributeValue(focusedElement,
                                                            kAXSelectedTextRangeAttribute as CFString,
                                                            newRangeValue)
            if cursorResult != .success {
                logger.warning("⚠️ Could not set cursor position (non-critical)")
            }
        }

        logger.notice("✅ Successfully replaced \(replaceLength) chars with \(newText.count) chars via Accessibility API")
        return true
    }

    /// Get the currently focused UI element
    private static func getFocusedElement() -> AXUIElement? {
        let systemWideElement = AXUIElementCreateSystemWide()

        var focusedApp: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWideElement,
              kAXFocusedApplicationAttribute as CFString, &focusedApp) == .success else {
            logger.debug("Could not get focused application")
            return nil
        }

        var focusedElement: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedApp as! AXUIElement,
              kAXFocusedUIElementAttribute as CFString, &focusedElement) == .success else {
            logger.debug("Could not get focused UI element")
            return nil
        }

        return (focusedElement as! AXUIElement)
    }
}
