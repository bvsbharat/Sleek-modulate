import SwiftUI
import AppKit

/// Manages the app's appearance theme (light/dark mode)
class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    enum Theme: String, CaseIterable {
        case system = "System"
        case light = "Light"
        case dark = "Dark"

        var appearance: NSAppearance? {
            switch self {
            case .system: return nil
            case .light: return NSAppearance(named: .aqua)
            case .dark: return NSAppearance(named: .darkAqua)
            }
        }

        var icon: String {
            switch self {
            case .system: return "circle.lefthalf.filled"
            case .light: return "sun.max.fill"
            case .dark: return "moon.fill"
            }
        }
    }

    @AppStorage("appTheme") private var storedTheme: String = Theme.dark.rawValue

    @Published var currentTheme: Theme {
        didSet {
            storedTheme = currentTheme.rawValue
            applyTheme()
        }
    }

    private init() {
        // Load stored theme
        currentTheme = Theme(rawValue: UserDefaults.standard.string(forKey: "appTheme") ?? Theme.dark.rawValue) ?? .dark
        applyTheme()
    }

    func applyTheme() {
        DispatchQueue.main.async {
            NSApp.appearance = self.currentTheme.appearance
        }
    }

    /// Cycle through themes: dark -> light -> system -> dark
    func toggleTheme() {
        switch currentTheme {
        case .dark:
            currentTheme = .light
        case .light:
            currentTheme = .system
        case .system:
            currentTheme = .dark
        }
    }
}
