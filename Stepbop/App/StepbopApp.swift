import SwiftUI
import StepbopCore

@main
struct StepbopApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(model.player)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    var body: some View {
        let palette = model.palette
        ZStack {
            // During the splash, match the system launch screen exactly, then ease into the time-of-day look.
            (model.screen == .splash ? Color("LaunchBackground") : palette.background)
                .ignoresSafeArea()
            switch model.screen {
            case .splash:
                SplashView()
                    .transition(.opacity)
            case .landing:
                LandingView()
                    .transition(.opacity)
            case .player:
                PlayerView()
                    .environment(\.palette, model.palette(for: model.player.routine))
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)), removal: .opacity))
            case .setup:
                SetupPlaceholderView()
                    .transition(.opacity)
            }
        }
        .environment(\.palette, palette)
        .environment(\.stepbopReduceMotion, systemReduceMotion || model.launch.reduceMotion)
        .preferredColorScheme(palette.isNight ? .dark : .light)
        .animation(.easeInOut(duration: 0.3), value: palette)
    }
}

private struct ReduceMotionKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// System Reduce Motion, or the developer launch flag.
    var stepbopReduceMotion: Bool {
        get { self[ReduceMotionKey.self] }
        set { self[ReduceMotionKey.self] = newValue }
    }
}

/// Picks up where the system launch screen leaves off (same Hummi, same spot), then fades to the landing.
struct SplashView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Image("LaunchHummi")
            .accessibilityLabel(Copy.appName)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .task {
                try? await Task.sleep(for: .milliseconds(450))
                model.finishSplash()
            }
    }
}

/// Setup (consent and one-screen setup) arrives in M2.
struct SetupPlaceholderView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Text(Copy.setupComingNext)
                .font(BrandFont.display(26))
                .foregroundStyle(palette.ink)
            Text("Developer build: consent and setup are milestone M2.")
                .font(BrandFont.body(15))
                .foregroundStyle(palette.inkSoft)
                .multilineTextAlignment(.center)
            Spacer()
            Button(Copy.close) { withAnimation { model.screen = .landing } }
                .buttonStyle(QuietButtonStyle())
        }
        .padding(24)
    }
}
