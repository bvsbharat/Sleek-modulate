import SwiftUI

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
    
    // Semantic Colors
    static let appPurple = Color(hex: "A374FF")
    static let appAccent = Color(hex: "A374FF") // Use this instead of .blue or .accentColor
    static let darkBlack = Color.black
    static let cardBackground = Color(hex: "1E1E1E")
    static let sidebarBackground = Color(hex: "1A1A1A")
    static let contentBackground = Color(hex: "1A1A1A")
    
    // Adaptive colors for light/dark mode
    static var adaptiveContentBackground: Color {
        Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
            switch appearance.bestMatch(from: [.aqua, .darkAqua]) {
            case .darkAqua:
                return NSColor(Color(hex: "1A1A1A"))
            default:
                return NSColor.white
            }
        }))
    }
    
    static var adaptiveCardBackground: Color {
        Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
            switch appearance.bestMatch(from: [.aqua, .darkAqua]) {
            case .darkAqua:
                return NSColor(Color(hex: "1E1E1E"))
            default:
                return NSColor(Color(hex: "F5F5F5"))
            }
        }))
    }
    
    static var adaptiveCardBorder: Color {
        Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
            switch appearance.bestMatch(from: [.aqua, .darkAqua]) {
            case .darkAqua:
                return NSColor.white.withAlphaComponent(0.1)
            default:
                return NSColor.black.withAlphaComponent(0.1)
            }
        }))
    }
}
