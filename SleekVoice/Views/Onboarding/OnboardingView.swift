import SwiftUI

struct OnboardingView: View {
    @Binding var hasCompletedOnboarding: Bool
    @State private var textOpacity: CGFloat = 0
    @State private var showSecondaryElements = false
    @State private var showPermissions = false
    @State private var typingText = ""
    @State private var showCursor = true

    // Animation timing
    private let animationDelay = 0.2
    private let textAnimationDuration = 0.6
    private let fullTypingText = "Just speak naturally..."
    
    var body: some View {
        ZStack {
            GeometryReader { geometry in
                ZStack {
                    // Reusable background
                    OnboardingBackgroundView()
                    
                    // App Icon centered at the top
                    VStack {
                        if let appIcon = NSImage(named: "AppIcon") {
                            Image(nsImage: appIcon)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 80, height: 80)
                                .cornerRadius(20)
                                .padding(.top, 60)
                        }
                        Spacer()
                    }
                    .zIndex(1)
                    
                    // Content container - Use VStack instead of ScrollView for better layout control
                    VStack(spacing: 0) {
                        // Top content area - pushed down more
                        VStack(spacing: 24) {
                            Spacer()
                                .frame(height: 100) // Space for icon

                            // Title and subtitle - Flow style
                            VStack(spacing: 20) {
                                HStack(spacing: 12) {
                                    Text("Still Typing?")
                                        .font(.system(size: min(geometry.size.width * 0.065, 52), weight: .light, design: .serif))
                                        .italic()
                                        .foregroundColor(.white)
                                    Text("Try Whispering")
                                        .font(.system(size: min(geometry.size.width * 0.065, 52), weight: .bold, design: .serif))
                                        .foregroundColor(.white)
                                }
                                .opacity(textOpacity)
                                .multilineTextAlignment(.center)

                                Text("The voice-to-text AI that turns speech\ninto clear, polished writing in every app.")
                                    .font(.system(size: min(geometry.size.width * 0.022, 18), weight: .regular))
                                    .foregroundColor(.white.opacity(0.8))
                                    .opacity(textOpacity)
                                    .multilineTextAlignment(.center)
                                    .lineSpacing(4)
                            }
                        }
                        .padding(.top, geometry.size.height * 0.15)

                        Spacer()

                        // Bottom section with typing animation and button
                        if showSecondaryElements {
                            VStack(spacing: 32) {
                                // Typing animation
                                HStack(spacing: 0) {
                                    Text(typingText)
                                        .font(.system(size: 18, weight: .regular, design: .monospaced))
                                        .foregroundColor(.white.opacity(0.9))

                                    // Blinking cursor
                                    Text("|")
                                        .font(.system(size: 18, weight: .regular, design: .monospaced))
                                        .foregroundColor(.white)
                                        .opacity(showCursor ? 1 : 0)
                                }
                                .frame(height: 24)

                                // Get Started button
                                VStack(spacing: 16) {
                                    Button(action: {
                                        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                                            showPermissions = true
                                        }
                                    }) {
                                        HStack(spacing: 8) {
                                            Image(systemName: "apple.logo")
                                                .font(.system(size: 16))
                                            Text("Get Started")
                                                .font(.system(size: 16, weight: .medium))
                                        }
                                        .foregroundColor(.black)
                                        .frame(width: min(geometry.size.width * 0.35, 240), height: 52)
                                        .background(Color(hex: "F5C846"))
                                        .cornerRadius(26)
                                    }
                                    .buttonStyle(ScaleButtonStyle())

                                    SkipButton(text: "Skip Tour", darkText: false) {
                                        hasCompletedOnboarding = true
                                    }
                                }
                            }
                            .padding(.bottom, geometry.size.height * 0.2) // 20% spacing from bottom
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                }
            }
            
            if showPermissions {
                OnboardingPermissionsView(hasCompletedOnboarding: $hasCompletedOnboarding)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .onAppear {
            startAnimations()
        }
    }
    
    private func startAnimations() {
        // Text fade in
        withAnimation(.easeOut(duration: textAnimationDuration).delay(animationDelay)) {
            textOpacity = 1
        }

        // Show secondary elements
        DispatchQueue.main.asyncAfter(deadline: .now() + animationDelay * 3) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                showSecondaryElements = true
            }

            // Start typing animation after elements appear
            startTypingAnimation()
        }

        // Start cursor blinking
        startCursorBlinking()
    }

    private func startTypingAnimation() {
        typingText = ""
        var charIndex = 0

        Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { timer in
            if charIndex < fullTypingText.count {
                let index = fullTypingText.index(fullTypingText.startIndex, offsetBy: charIndex)
                typingText += String(fullTypingText[index])
                charIndex += 1
            } else {
                timer.invalidate()
                // Reset and restart after a pause
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    startTypingAnimation()
                }
            }
        }
    }

    private func startCursorBlinking() {
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.1)) {
                showCursor.toggle()
            }
        }
    }
}

// MARK: - Supporting Views
struct SkipButton: View {
    let text: String
    var darkText: Bool = false
    let action: () -> Void

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .regular))
            .foregroundColor(darkText ? .black.opacity(0.4) : .white.opacity(0.6))
            .onTapGesture(perform: action)
    }
}

struct OnboardingBackgroundView: View {
    var body: some View {
        GeometryReader { geometry in
            if let bgImage = NSImage(named: "bg") {
                Image(nsImage: bgImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
            } else {
                Color(hex: "F9F7F1")
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Button Style
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Preview
#Preview {
    OnboardingView(hasCompletedOnboarding: .constant(false))
} 

