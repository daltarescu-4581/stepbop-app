import SwiftUI
import StepbopCore

@main
struct StepbopApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(model.player)
                .environmentObject(model.purchases)
                .onOpenURL { model.open($0) }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let palette = model.palette
        ZStack {
            // During the splash, match the system launch screen exactly, then ease into the time-of-day look.
            (model.screen == .splash ? Color("LaunchBackground") : screenPalette.background)
                .ignoresSafeArea()
            switch model.screen {
            case .splash:
                SplashView().transition(.opacity)
            case .landing:
                LandingView().transition(.opacity)
            case .player:
                PlayerView()
                    .environment(\.palette, screenPalette)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)), removal: .opacity))
            case .consent:
                ConsentView().transition(.opacity)
            case .setup:
                SetupView().transition(.opacity)
            case .evening:
                EveningView().transition(.opacity)
            case .today:
                TodayView().transition(.opacity)
            }
        }
        .environment(\.palette, palette)
        .environment(\.stepbopReduceMotion, systemReduceMotion || model.launch.reduceMotion)
        .preferredColorScheme(screenPalette.isNight ? .dark : .light)
        .animation(.easeInOut(duration: 0.3), value: palette)
        .sheet(item: $model.sheet) { sheet in
            SheetHost(sheet: sheet)
                .environmentObject(model)
                .environmentObject(model.player)
                .environmentObject(model.purchases)
                .environment(\.palette, palette)
                .environment(\.stepbopReduceMotion, systemReduceMotion || model.launch.reduceMotion)
                .preferredColorScheme(palette.isNight ? .dark : .light)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.refreshClock()
                // Back from iOS Settings with notifications turned on: schedule now.
                Task { await model.syncReminders() }
            }
        }
    }

    private var screenPalette: Palette {
        if model.screen == .player, let key = model.nowPlaying?.key { return model.palette(for: key) }
        return model.palette
    }
}

/// Every sheet, in one place.
struct SheetHost: View {
    let sheet: AppModel.Sheet
    @EnvironmentObject private var model: AppModel
    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            switch sheet {
            case .save:
                SaveSheet()
            case .paywall:
                PaywallSheet()
            case .addRoutine:
                AddRoutineSheet()
            case .editRoutine(let id):
                RoutineEditSheet(routineId: id)
            case .gate:
                GrownUpGateSheet()
            case .settings:
                SettingsView()
            case .deleteAccount:
                DeleteAccountSheet()
            }
        }
        .background(palette.background.ignoresSafeArea())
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

/// Picks up where the system launch screen leaves off (same Hummi, same spot), then fades on.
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

/// Shared pieces for the setup screens.
struct ScreenTitle: View {
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        Text(text)
            .font(BrandFont.display(30))
            .foregroundStyle(palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

struct BodyText: View {
    let text: String
    var soft = true
    var size: CGFloat = 16
    @Environment(\.palette) private var palette

    init(_ text: String, soft: Bool = true, size: CGFloat = 16) {
        self.text = text
        self.soft = soft
        self.size = size
    }

    var body: some View {
        Text(text)
            .font(BrandFont.body(size))
            .foregroundStyle(soft ? palette.inkSoft : palette.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Simulated-backend badge for developer screenshots, so nobody mistakes them for staging.
struct DevBadge: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color(hex: 0x6B6177).opacity(0.85), in: Capsule())
            .accessibilityHidden(true)
    }
}
