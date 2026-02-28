import SwiftUI
import AppKit

struct MetricsContent: View {
    let transcriptions: [Transcription]
    let licenseState: LicenseViewModel.LicenseState
    let hotkeyDisplayName: String
    @State private var showKeyboardShortcuts = false
    @State private var historySearchText = ""
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("userName") private var userName = "User"
    @State private var isEditingName = false
    @FocusState private var isNameFocused: Bool
    @ObservedObject private var globalStats = GlobalStatsCache.shared

    var body: some View {
        Group {
            if transcriptions.isEmpty {
                emptyStateView
            } else {
                GeometryReader { geometry in
                    ScrollView {
                        VStack(spacing: 24) {
                            headerSection
                            heroSection
                            historySection
                            DashboardPromotionsSection(licenseState: licenseState)

                            // Footer with all actions and resources
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    Spacer()
                                    
                                    // Resources
                                    ResourceTag(title: "Recommended Models", icon: "sparkles", url: "https://example.com/recommended-models")
                                    ResourceTag(title: "YouTube Guides", icon: "video.fill", url: "https://example.com/videos")
                                    ResourceTag(title: "Documentation", icon: "book.fill", url: "https://example.com/docs")
                                    
                                    // Divider or spacing? Just spacing.
                                    
                                    KeyboardShortcutsButton(showKeyboardShortcuts: $showKeyboardShortcuts)
                                    CopySystemInfoButton()
                                    FeedbackButton()
                                    
                                    Spacer()
                                }
                                .padding(.horizontal, 4)
                            }
                        }
                        .frame(minHeight: geometry.size.height - 56)
                        .padding(.top, 0)
                        .padding(.bottom, 28)
                        .padding(.horizontal, 32)
                    }
                    .background(Color.adaptiveContentBackground)
                }
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "waveform")
                .font(.system(size: 56, weight: .semibold))
                .foregroundColor(.secondary)
            Text("No Transcriptions Yet")
                .font(.title3.weight(.semibold))
            Text("Start your first recording to unlock value insights.")
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.adaptiveContentBackground)
    }
    
    // MARK: - Sections
    
    private var headerSection: some View {
        ViewThatFits(in: .horizontal) {
            // Wide layout
            HStack(alignment: .center) {
                welcomeView
                Spacer()
                metricsChipsView
            }
            
            // Narrow layout - Stacked
            VStack(alignment: .leading, spacing: 16) {
                welcomeView
                metricsChipsView
            }
        }
        .padding(.top, 0)
    }
    
    private var welcomeView: some View {
        HStack(spacing: 8) {
            Text("Welcome,")
                .font(.system(size: 28, weight: .bold))
            
            if isEditingName {
                TextField("Name", text: $userName)
                    .font(.system(size: 28, weight: .bold))
                    .textFieldStyle(.plain)
                    .focused($isNameFocused)
                    .onSubmit { isEditingName = false }
                    .frame(minWidth: 60, maxWidth: 200)
            } else {
                Text(userName)
                    .font(.system(size: 28, weight: .bold))
                    .onTapGesture {
                        isEditingName = true
                        isNameFocused = true
                    }
            }
            
            Button(action: {
                isEditingName.toggle()
                if isEditingName { isNameFocused = true }
            }) {
                Image(systemName: isEditingName ? "checkmark.circle.fill" : "pencil.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.secondary.opacity(0.5))
            }
            .buttonStyle(.plain)
        }
    }
    
    private var metricsChipsView: some View {
        HStack(spacing: 10) {
            metricChip(emoji: "🔥", text: "\(globalStats.totalSessions) session\(globalStats.totalSessions == 1 ? "" : "s")")
            metricChip(emoji: "🚀", text: "\(globalStats.formattedWords) words")
            metricChip(emoji: "🏆", text: "\(globalStats.averageWPM) WPM")
        }
    }

    private func metricChip(emoji: String, text: String) -> some View {
        HStack(spacing: 6) {
            Text(emoji)
                .font(.system(size: 14))
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(colorScheme == .dark ? .white.opacity(0.9) : .black.opacity(0.8))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
        .cornerRadius(20)
    }
    
    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Hold \(hotkeyShortSymbol) to dictate and let Sleek format for you")
                .font(.system(size: 32, weight: .medium, design: .serif))
                .foregroundColor(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text("Press and hold **\(hotkeyShortSymbol)** to dictate in any app. Sleek's **Smart Formatting** and **Backtrack** will handle punctuation, new lines, lists, and adjust when you change your mind mid-sentence.")
                .font(.body)
                .foregroundColor(.white.opacity(0.9))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: {
                // Action to show how
            }) {
                Text("Show me how")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.3))
                    .cornerRadius(8)
            }
            .buttonStyle(.plain)
        }
        .padding(32)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(hex: "A374FF"))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 30, x: 0, y: 16)
    }

    private var hotkeyShortSymbol: String {
        // Extract just the symbol from display name like "Right Command (⌘)" -> "⌘"
        if hotkeyDisplayName.contains("(") && hotkeyDisplayName.contains(")") {
            if let start = hotkeyDisplayName.firstIndex(of: "("),
               let end = hotkeyDisplayName.firstIndex(of: ")") {
                let symbolStart = hotkeyDisplayName.index(after: start)
                return String(hotkeyDisplayName[symbolStart..<end])
            }
        }
        // For "Fn" or "None" or other cases without symbols
        return hotkeyDisplayName
    }
    
    private func calculateWeeksActive() -> Int {
        guard let firstDate = transcriptions.map(\.timestamp).min() else { return 1 }
        let components = Calendar.current.dateComponents([.weekOfYear], from: firstDate, to: Date())
        return max(1, (components.weekOfYear ?? 0) + 1)
    }
    
    private func formatK(_ value: Int) -> String {
        let doubleValue = Double(value)
        if doubleValue >= 1000 {
            return String(format: "%.1fK", doubleValue / 1000)
        }
        return "\(value)"
    }
    
    private var filteredTranscriptions: [Transcription] {
        if historySearchText.isEmpty {
            return transcriptions
        }
        return transcriptions.filter {
            $0.text.localizedCaseInsensitiveContains(historySearchText)
        }
    }

    private var filteredGroupedTranscriptions: [Date: [Transcription]] {
        let calendar = Calendar.current
        return Dictionary(grouping: filteredTranscriptions) { transcription in
            calendar.startOfDay(for: transcription.timestamp)
        }
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("History")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.primary)

                Spacer()

                // Search field
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                    TextField("Search", text: $historySearchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .frame(width: 120)

                    if !historySearchText.isEmpty {
                        Button(action: {
                            historySearchText = ""
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
                .cornerRadius(8)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if filteredGroupedTranscriptions.isEmpty && !historySearchText.isEmpty {
                        Text("No results found")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    } else {
                        ForEach(filteredGroupedTranscriptions.keys.sorted(by: >), id: \.self) { date in
                            if let items = filteredGroupedTranscriptions[date] {
                                // Date header
                                Text(formatDateHeader(date))
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.secondary)
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 16)

                                // Transcriptions for this date - sorted by most recent first
                                ForEach(items.sorted(by: { $0.timestamp > $1.timestamp })) { transcription in
                                    TranscriptionRow(transcription: transcription, formatTime: formatTime, colorScheme: colorScheme)
                                }
                            }
                        }
                    }
                }
            }
            .frame(minHeight: 200, maxHeight: 300)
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

    private func copyAllTranscriptions() {
        let allText = groupedTranscriptions.keys.sorted(by: >).compactMap { date -> String? in
            guard let items = groupedTranscriptions[date] else { return nil }
            let dateHeader = formatDateHeader(date)
            // Sort by most recent first within each day
            let sortedItems = items.sorted(by: { $0.timestamp > $1.timestamp })
            let transcriptionsText = sortedItems.map { "\(formatTime($0.timestamp))  \($0.text)" }.joined(separator: "\n")
            return "\(dateHeader)\n\(transcriptionsText)"
        }.joined(separator: "\n\n")

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(allText, forType: .string)
    }
    
    private var groupedTranscriptions: [Date: [Transcription]] {
        let calendar = Calendar.current
        return Dictionary(grouping: transcriptions) { transcription in
            calendar.startOfDay(for: transcription.timestamp)
        }
    }
    
    private func formatDateHeader(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "EEEE, MMM d"
            return formatter.string(from: date)
        }
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }
    
    private var footerActionsView: some View {
        HStack(spacing: 12) {
            KeyboardShortcutsButton(showKeyboardShortcuts: $showKeyboardShortcuts)
            CopySystemInfoButton()
            FeedbackButton()
        }
    }
    
    private var formattedTimeSaved: String {
        let formatted = Formatters.formattedDuration(timeSaved, style: .full, fallback: "Time savings coming soon")
        return formatted
    }
    
    private var heroSubtitle: String {
        guard globalStats.totalSessions > 0 else {
            return "Your Slick journey starts with your first recording."
        }

        let wordsText = Formatters.formattedNumber(globalStats.totalWords)
        let sessionCount = globalStats.totalSessions
        let sessionText = sessionCount == 1 ? "session" : "sessions"

        return "Dictated \(wordsText) words across \(sessionCount) \(sessionText)."
    }
    
    private var heroGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [
                Color(hex: "A374FF"),
                Color(hex: "A374FF").opacity(0.85),
                Color(hex: "A374FF").opacity(0.7)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    // MARK: - Computed Metrics
    
    private var totalWordsTranscribed: Int {
        transcriptions.reduce(0) { $0 + $1.text.split(separator: " ").count }
    }
    
    private var totalRecordedTime: TimeInterval {
        transcriptions.reduce(0) { $0 + $1.duration }
    }
    
    private var estimatedTypingTime: TimeInterval {
        let averageTypingSpeed: Double = 35 // words per minute
        let totalWords = Double(totalWordsTranscribed)
        let estimatedTypingTimeInMinutes = totalWords / averageTypingSpeed
        return estimatedTypingTimeInMinutes * 60
    }
    
    private var timeSaved: TimeInterval {
        max(estimatedTypingTime - totalRecordedTime, 0)
    }
    
    private var averageWordsPerMinute: Double {
        guard totalRecordedTime > 0 else { return 0 }
        return Double(totalWordsTranscribed) / (totalRecordedTime / 60.0)
    }
    
    private var totalKeystrokesSaved: Int {
        Int(Double(totalWordsTranscribed) * 5.0)
    }
    
    private var firstTranscriptionDateText: String? {
        guard let firstDate = transcriptions.map(\.timestamp).min() else { return nil }
        return dateFormatter.string(from: firstDate)
    }
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }
}

private enum Formatters {
    static let numberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter
    }()
    
    static let durationFormatter: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.maximumUnitCount = 2
        return formatter
    }()
    
    static func formattedNumber(_ value: Int) -> String {
        return numberFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
    
    static func formattedDuration(_ interval: TimeInterval, style: DateComponentsFormatter.UnitsStyle, fallback: String = "–") -> String {
        guard interval > 0 else { return fallback }
        durationFormatter.unitsStyle = style
        durationFormatter.allowedUnits = interval >= 3600 ? [.hour, .minute] : [.minute, .second]
        return durationFormatter.string(from: interval) ?? fallback
    }
}

private struct FeedbackButton: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var isClicked: Bool = false

    var body: some View {
        Button(action: {
            openFeedback()
        }) {
            HStack(spacing: 8) {
                Image(systemName: isClicked ? "checkmark.circle.fill" : "exclamationmark.bubble.fill")
                    .rotationEffect(.degrees(isClicked ? 360 : 0))
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isClicked)

                Text(isClicked ? "Sending" : "Feedback or Issues?")
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isClicked)
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundColor(colorScheme == .dark ? .white.opacity(0.8) : .black.opacity(0.7))
            .background(Capsule().fill(colorScheme == .dark ? Color(hex: "2A2A2A") : Color(hex: "F0F0F0")))
            .overlay(Capsule().stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .scaleEffect(isClicked ? 1.05 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isClicked)
    }

    private func openFeedback() {
        EmailSupport.openSupportEmail()

        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            isClicked = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                isClicked = false
            }
        }
    }
}

private struct KeyboardShortcutsButton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var showKeyboardShortcuts: Bool

    var body: some View {
        Button(action: {
            showKeyboardShortcuts = true
        }) {
            HStack(spacing: 8) {
                Image(systemName: "command")
                    .font(.system(size: 13, weight: .medium))

                Text("Keyboard Shortcuts")
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundColor(colorScheme == .dark ? .white.opacity(0.8) : .black.opacity(0.7))
            .background(Capsule().fill(colorScheme == .dark ? Color(hex: "2A2A2A") : Color(hex: "F0F0F0")))
            .overlay(Capsule().stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showKeyboardShortcuts, arrowEdge: .bottom) {
            KeyboardShortcutsListView()
        }
    }
}

private struct CopySystemInfoButton: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var isCopied: Bool = false

    var body: some View {
        Button(action: {
            copySystemInfo()
        }) {
            HStack(spacing: 8) {
                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                    .rotationEffect(.degrees(isCopied ? 360 : 0))
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isCopied)

                Text(isCopied ? "Copied!" : "Copy System Info")
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isCopied)
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundColor(colorScheme == .dark ? .white.opacity(0.8) : .black.opacity(0.7))
            .background(Capsule().fill(colorScheme == .dark ? Color(hex: "2A2A2A") : Color(hex: "F0F0F0")))
            .overlay(Capsule().stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .scaleEffect(isCopied ? 1.05 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isCopied)
    }

    private func copySystemInfo() {
        SystemInfoService.shared.copySystemInfoToClipboard()

        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            isCopied = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                isCopied = false
            }
        }
    }
}

private struct ResourceTag: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let icon: String
    let url: String

    var body: some View {
        Button(action: {
            if let url = URL(string: url) {
                NSWorkspace.shared.open(url)
            }
        }) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Color(hex: "A374FF"))

                Text(title)
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundColor(colorScheme == .dark ? .white.opacity(0.8) : .black.opacity(0.7))
            .background(Capsule().fill(colorScheme == .dark ? Color(hex: "2A2A2A") : Color(hex: "F0F0F0")))
            .overlay(Capsule().stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

private struct TranscriptionRow: View {
    let transcription: Transcription
    let formatTime: (Date) -> String
    let colorScheme: ColorScheme
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Text(formatTime(transcription.timestamp))
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)
                    .frame(width: 75, alignment: .leading)

                Text(transcription.text)
                    .font(.system(size: 14))
                    .foregroundColor(.primary.opacity(0.9))
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // Copy button - always takes space, only visible on hover
                Button(action: {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(transcription.text, forType: .string)
                }) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                        .foregroundColor(colorScheme == .dark ? .white.opacity(0.6) : .black.opacity(0.5))
                        .frame(width: 24, height: 24)
                        .background(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.06))
                        .cornerRadius(5)
                }
                .buttonStyle(.plain)
                .opacity(isHovered ? 1 : 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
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
