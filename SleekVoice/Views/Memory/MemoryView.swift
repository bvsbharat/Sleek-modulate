import SwiftUI

struct MemoryView: View {
    @EnvironmentObject private var fastinoService: FastinoMemoryService

    @State private var searchText: String = ""
    @State private var isRefreshing: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerSection

            Divider()

            // Content
            if !fastinoService.isConfigured {
                notConfiguredView
            } else if fastinoService.isLoading {
                loadingView
            } else if fastinoService.cachedMemories.isEmpty {
                emptyStateView
            } else {
                memoryListView
            }
        }
        .frame(minWidth: 400)
        .background(Color(NSColor.controlBackgroundColor))
        .onAppear {
            if fastinoService.isConfigured && fastinoService.cachedMemories.isEmpty {
                refreshMemories()
            }
        }
    }

    // MARK: - Header Section
    private var headerSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Memory Browser")
                    .font(.title2)
                    .fontWeight(.semibold)

                Spacer()

                if fastinoService.isConfigured {
                    Button(action: refreshMemories) {
                        HStack(spacing: 4) {
                            if isRefreshing {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .frame(width: 14, height: 14)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text("Refresh")
                        }
                        .font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(isRefreshing)
                }
            }

            if fastinoService.isConfigured {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)

                    TextField("Search memories...", text: $searchText)
                        .textFieldStyle(.plain)
                        .onSubmit {
                            searchMemories()
                        }

                    if !searchText.isEmpty {
                        Button(action: {
                            searchText = ""
                            refreshMemories()
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
                .background(Color(NSColor.textBackgroundColor))
                .cornerRadius(8)
            }
        }
        .padding(20)
    }

    // MARK: - Not Configured View
    private var notConfiguredView: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "cpu")
                .font(.system(size: 48))
                .foregroundColor(.secondary)

            Text("Memory Not Configured")
                .font(.headline)

            Text("Configure your Fastino API credentials in the AI Models → Memory tab to start using memory features.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)

            Button(action: navigateToMemorySettings) {
                HStack {
                    Image(systemName: "gear")
                    Text("Configure Memory")
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Spacer()
        }
        .padding(40)
    }

    // MARK: - Loading View
    private var loadingView: some View {
        VStack(spacing: 16) {
            Spacer()

            ProgressView()
                .scaleEffect(1.2)

            Text("Loading memories...")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()
        }
    }

    // MARK: - Empty State View
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "tray")
                .font(.system(size: 48))
                .foregroundColor(.secondary)

            Text("No Memories Yet")
                .font(.headline)

            if searchText.isEmpty {
                Text("Your transcriptions will appear here once you start recording with auto-ingest enabled.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 300)
            } else {
                Text("No memories match your search query.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Button(action: {
                    searchText = ""
                    refreshMemories()
                }) {
                    Text("Clear Search")
                }
                .buttonStyle(.bordered)
            }

            if let error = fastinoService.lastError {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(8)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(8)
            }

            Spacer()
        }
        .padding(40)
    }

    // MARK: - Memory List View
    private var memoryListView: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(filteredMemories) { memory in
                    MemoryCardView(memory: memory)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Computed Properties
    private var filteredMemories: [MemoryResult] {
        if searchText.isEmpty {
            return fastinoService.cachedMemories
        }
        return fastinoService.cachedMemories.filter { memory in
            memory.content.localizedCaseInsensitiveContains(searchText)
        }
    }

    // MARK: - Actions
    private func refreshMemories() {
        isRefreshing = true
        Task {
            await fastinoService.fetchMemories(searchText: "", limit: 50)
            await MainActor.run {
                isRefreshing = false
            }
        }
    }

    private func searchMemories() {
        isRefreshing = true
        Task {
            await fastinoService.fetchMemories(searchText: searchText, limit: 50)
            await MainActor.run {
                isRefreshing = false
            }
        }
    }

    private func navigateToMemorySettings() {
        NotificationCenter.default.post(
            name: .navigateToDestination,
            object: nil,
            userInfo: ["destination": "AI Models", "tab": "Memory"]
        )
    }
}

// MARK: - Memory Card View
struct MemoryCardView: View {
    let memory: MemoryResult

    @State private var isExpanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Content preview or full content
            Text(memory.content)
                .font(.system(size: 13))
                .foregroundColor(.primary)
                .lineLimit(isExpanded ? nil : 3)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Metadata row
            HStack(spacing: 12) {
                // Timestamp
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.system(size: 10))
                    Text(formattedDate)
                        .font(.system(size: 11))
                }
                .foregroundColor(.secondary)

                // Relevance score if available
                if let score = memory.relevanceScore {
                    HStack(spacing: 4) {
                        Image(systemName: "chart.bar.fill")
                            .font(.system(size: 10))
                        Text("\(Int(score * 100))%")
                            .font(.system(size: 11))
                    }
                    .foregroundColor(.secondary)
                }

                Spacer()

                // Expand/collapse button
                if memory.content.count > 150 {
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isExpanded.toggle()
                        }
                    }) {
                        HStack(spacing: 2) {
                            Text(isExpanded ? "Show Less" : "Show More")
                                .font(.system(size: 11, weight: .medium))
                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10))
                        }
                        .foregroundColor(.accentColor)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(CardBackground(isSelected: false))
        .cornerRadius(10)
    }

    private var formattedDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: memory.timestamp, relativeTo: Date())
    }
}

// MARK: - Preview
#Preview {
    MemoryView()
        .environmentObject(FastinoMemoryService())
        .frame(width: 600, height: 500)
}
