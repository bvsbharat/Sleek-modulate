import SwiftUI
import SwiftData
import KeyboardShortcuts

// ViewType enum with all cases - Settings and About are now separate top-right icons
enum ViewType: String, CaseIterable, Identifiable {
    case metrics = "Dashboard"
    case chat = "AI Chat"
    case notes = "Notes"
    case history = "History"
    case models = "AI Models"
    case enhancement = "Enhancement"
    case memory = "Memory"
    case powerMode = "Power Mode"
    case permissions = "Permissions"
    case audioInput = "Audio Input"
    case snippets = "Snippets"
    case settings = "Settings"
    case license = "SleekVoice Pro"
    case about = "About"

    var id: String { rawValue }

    // Minimal outline-style icons matching modern dark mode design
    var icon: String {
        switch self {
        case .metrics: return "house"
        case .chat: return "bubble.left.and.bubble.right"
        case .notes: return "doc.text"
        case .history: return "doc.text"
        case .models: return "cpu"
        case .enhancement: return "wand.and.stars"
        case .memory: return "magnifyingglass"
        case .powerMode: return "bolt"
        case .permissions: return "shield"
        case .audioInput: return "mic"
        case .snippets: return "scissors"
        case .settings: return "gearshape"
        case .license: return "diamond"
        case .about: return "questionmark.circle"
        }
    }

    // Items to show in the main sidebar (excluding settings, about, permissions, audio input, license, memory, history, snippets, and metrics/dashboard)
    static var sidebarItems: [ViewType] {
        [.chat, .notes, .models, .enhancement, .powerMode]
    }
}

struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let visualEffectView = NSVisualEffectView()
        visualEffectView.material = material
        visualEffectView.blendingMode = blendingMode
        visualEffectView.state = .active
        return visualEffectView
    }

    func updateNSView(_ visualEffectView: NSVisualEffectView, context: Context) {
        visualEffectView.material = material
        visualEffectView.blendingMode = blendingMode
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var whisperState: WhisperState
    @EnvironmentObject private var hotkeyManager: HotkeyManager
    @AppStorage("powerModeUIFlag") private var powerModeUIFlag = false
    @State private var selectedView: ViewType? = .metrics
    @State private var isSidebarExpanded = false
    @State private var isHoveringExpandArea = false
    @StateObject private var themeManager = ThemeManager.shared
    let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    @StateObject private var licenseViewModel = LicenseViewModel()

    private var visibleViewTypes: [ViewType] {
        ViewType.sidebarItems.filter { viewType in
            if viewType == .powerMode {
                return powerModeUIFlag
            }
            return true
        }
    }

    var body: some View {
        NavigationSplitView {
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    // App Header with logo
                    Group {
                    if isSidebarExpanded {
                        // Expanded mode - app icon and name with collapse button on the right
                        HStack(spacing: 12) {
                            Button(action: { selectedView = .metrics }) {
                                if let appIcon = NSImage(named: "AppIcon") {
                                    Image(nsImage: appIcon)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 36, height: 36)
                                        .cornerRadius(9)
                                }
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text("SleekVoice")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                        .fixedSize()

                                    if case .licensed = licenseViewModel.licenseState {
                                        Text("PRO")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundStyle(.black)
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 2)
                                            .background(Color(hex: "A374FF"))
                                            .cornerRadius(3)
                                    }
                                }
                            }

                            Spacer()
                        }
                        .padding(.horizontal, 16)
                    } else {
                        // Compact mode - app icon centered
                        Button(action: { selectedView = .metrics }) {
                            if let appIcon = NSImage(named: "AppIcon") {
                                Image(nsImage: appIcon)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 48, height: 48)
                                    .cornerRadius(12)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 52) // Account for traffic lights area
                .padding(.bottom, 16)

                // Sidebar Items
                List(selection: $selectedView) {
                    ForEach(visibleViewTypes) { viewType in
                        NavigationLink(value: viewType) {
                            Group {
                                if isSidebarExpanded {
                                    HStack(spacing: 16) {
                                        Image(systemName: viewType.icon)
                                            .font(.system(size: 18, weight: .regular))
                                            .frame(width: 24)
                                        Text(viewType.rawValue)
                                            .font(.system(size: 14, weight: .medium))
                                        Spacer()
                                    }
                                    .padding(.vertical, 8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                } else {
                                    Image(systemName: viewType.icon)
                                        .font(.system(size: 20, weight: .regular))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 44)
                                }
                            }
                            .foregroundColor(selectedView == viewType ? .white : .white.opacity(0.6))
                        }
                        .listRowInsets(EdgeInsets(top: 2, leading: isSidebarExpanded ? 16 : 4, bottom: 2, trailing: isSidebarExpanded ? 16 : 4))
                        .listRowBackground(
                            selectedView == viewType ?
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color(hex: "A374FF").opacity(0.3))
                                    .padding(.horizontal, isSidebarExpanded ? 8 : -4)
                                : nil
                        )
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .frame(maxWidth: .infinity)
                
                // Bottom Section
                VStack(spacing: 4) {
                    // Try Pro Card
                    if isSidebarExpanded {
                        if case .trial(_) = licenseViewModel.licenseState {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Try SleekVoice Pro")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.primary)
                                
                                Text("Upgrade for unlimited words and Pro features")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                
                                Button(action: {
                                    selectedView = .license
                                }) {
                                    Text("Upgrade to Pro")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(.primary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.white.opacity(0.1))
                                        .cornerRadius(6)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(12)
                            .background(Color.white.opacity(0.05))
                            .cornerRadius(12)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 8)
                        }
                    }
                    
                    // Bottom Actions
                    Group {
                        SidebarBottomButton(icon: "mic", title: "Audio Input", isExpanded: isSidebarExpanded) { selectedView = .audioInput }
                        SidebarPermissionButton(isExpanded: isSidebarExpanded) { selectedView = .permissions }
                        SidebarBottomButton(icon: "gearshape", title: "Settings", isExpanded: isSidebarExpanded) { selectedView = .settings }
                    }
                }
                .padding(.bottom, 16)
                } // End of main sidebar VStack

                // Hover overlay for expand/collapse button
                Color.clear
                    .frame(width: isSidebarExpanded ? 260 : 82, height: 52)
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isHoveringExpandArea = hovering
                        }
                    }
                    .overlay(alignment: .center) {
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                isSidebarExpanded.toggle()
                            }
                        }) {
                            Image(systemName: "sidebar.leading")
                                .font(.system(size: 14))
                                .foregroundColor(.white.opacity(0.7))
                                .padding(8)
                                .background(Color.white.opacity(0.1))
                                .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                        .opacity(isHoveringExpandArea ? 1 : 0)
                    }
            }
            .frame(maxHeight: .infinity)
            .background(Color(hex: "2D2D2D"))
            .ignoresSafeArea(.all)
            .navigationSplitViewColumnWidth(isSidebarExpanded ? 260 : 82)
            .tint(.white) // White sidebar toggle icon
        } detail: {
            if let selectedView = selectedView {
                detailView(for: selectedView)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Select a view")
                    .foregroundColor(.secondary)
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar(.hidden)
        .frame(minWidth: 940, minHeight: 730)
        .onReceive(NotificationCenter.default.publisher(for: .navigateToDestination)) { notification in
            if let destination = notification.userInfo?["destination"] as? String {
                switch destination {
                case "Settings":
                    selectedView = .settings
                case "AI Models":
                    selectedView = .models
                case "SleekVoice Pro":
                    selectedView = .license
                case "History":
                    selectedView = .history
                case "Permissions":
                    selectedView = .permissions
                case "Enhancement":
                    selectedView = .enhancement
                case "Notes":
                    selectedView = .notes
                case "Power Mode":
                    selectedView = .powerMode
                case "Memory":
                    selectedView = .memory
                case "About":
                    selectedView = .about
                default:
                    break
                }
            }
        }
    }
    
    @ViewBuilder
    private func detailView(for viewType: ViewType) -> some View {
        switch viewType {
        case .metrics:
            MetricsView()
        case .models:
            ModelManagementView(whisperState: whisperState)
        case .chat:
            ChatView()
        case .enhancement:
            EnhancementSettingsView()
        case .memory:
            MemoryView()
        case .notes:
            NotesView()
        case .history:
            TranscriptionHistoryView()
        case .audioInput:
            AudioInputSettingsView()
        case .snippets:
            SnippetsView()
        case .powerMode:
            PowerModeView()
        case .settings:
            SettingsView()
                .environmentObject(whisperState)
        case .license:
            LicenseManagementView()
        case .permissions:
            PermissionsView()
        case .about:
            // About is now integrated into Settings as a tab
            SettingsView()
                .environmentObject(whisperState)
                .onAppear {
                    // Switch to About tab when navigating to .about
                    NotificationCenter.default.post(name: .navigateToSettingsTab, object: nil, userInfo: ["tab": "About"])
                }
        }
    }
}

struct SidebarBottomButton: View {
    let icon: String
    let title: String
    let isExpanded: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isExpanded {
                    HStack(spacing: 16) {
                        Image(systemName: icon)
                            .font(.system(size: 18, weight: .regular))
                            .frame(width: 24)
                            .foregroundColor(.white.opacity(0.7))
                        Text(title)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                        Spacer()
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 16)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .regular))
                        .foregroundColor(.white.opacity(0.7))
                        .frame(width: 44, height: 44)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct SidebarPermissionButton: View {
    let isExpanded: Bool
    let action: () -> Void
    @ObservedObject private var permissionManager = PermissionManager.shared

    var body: some View {
        Button(action: action) {
            Group {
                if isExpanded {
                    HStack(spacing: 16) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: permissionManager.allPermissionsGranted ? "checkmark.shield.fill" : "shield")
                                .font(.system(size: 18, weight: .regular))
                                .frame(width: 24)
                                .foregroundColor(permissionManager.allPermissionsGranted ? .green : .white.opacity(0.7))

                            if !permissionManager.allPermissionsGranted {
                                Text("\(permissionManager.missingPermissionsCount)")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 14, height: 14)
                                    .background(Color.red)
                                    .clipShape(Circle())
                                    .offset(x: 6, y: -4)
                            }
                        }
                        Text("Permissions")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(permissionManager.allPermissionsGranted ? .green : .white.opacity(0.7))
                        Spacer()

                        if permissionManager.allPermissionsGranted {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 14))
                                .foregroundColor(.green)
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 16)
                } else {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: permissionManager.allPermissionsGranted ? "checkmark.shield.fill" : "shield")
                            .font(.system(size: 18, weight: .regular))
                            .foregroundColor(permissionManager.allPermissionsGranted ? .green : .white.opacity(0.7))
                            .frame(width: 44, height: 44)

                        if !permissionManager.allPermissionsGranted {
                            Text("\(permissionManager.missingPermissionsCount)")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 14, height: 14)
                                .background(Color.red)
                                .clipShape(Circle())
                                .offset(x: -8, y: 8)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

 
