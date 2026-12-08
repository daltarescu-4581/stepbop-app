import SwiftUI
import StepbopCore

/// App-wide state for the signed-out first run (M1). Later milestones add setup, Today, sign-in and purchases.
@MainActor
final class AppModel: ObservableObject {
    enum Screen: Equatable {
        case splash
        case landing
        case player
        case setup
    }

    @Published var screen: Screen = .splash
    @Published private(set) var nowMinutes: Int = TodayRules.minutes(of: Date())
    let player = SongPlayer()
    let launch = LaunchOptions.current

    private var clockTimer: Timer?

    init() {
        if let screen = launch.screen { self.screen = screen }
        refreshClock()
        clockTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshClock() }
        }
        if launch.screen == .player { hearIt(startAt: launch.seek ?? 0) }
    }

    func refreshClock() {
        nowMinutes = launch.clockMinutes ?? TodayRules.minutes(of: Date())
    }

    /// Night look after 6 PM (and bedtime always, inside the player).
    var isNight: Bool { TodayRules.isNight(nowMinutes: nowMinutes) }
    var palette: Palette { isNight ? .night : .day }

    func palette(for routine: RoutineKey) -> Palette {
        (routine.alwaysNight || isNight) ? .night : .day
    }

    /// Screen 1, "Hear it": the bath reminder is tapped and the bundled name-free bath song plays in place.
    /// Signed out, so bundled audio only, no network.
    func hearIt(startAt: TimeInterval = 0) {
        let routine = RoutineKey.bath
        let choice = AudioPicker.pick(routine: routine, generated: nil, cachedNameSongFile: nil, isRelease: BuildInfo.isRelease)
        player.play(choice, routine: routine, title: routine.label, startAt: startAt)
        withAnimation(.easeOut(duration: 0.28)) { screen = .player }
    }

    func closePlayer() {
        player.stop()
        withAnimation(.easeOut(duration: 0.25)) { screen = .landing }
    }

    func startSetup() {
        player.stop()
        withAnimation(.easeOut(duration: 0.25)) { screen = .setup }
    }

    func finishSplash() {
        guard screen == .splash else { return }
        withAnimation(.easeInOut(duration: 0.35)) { screen = .landing }
    }
}

enum BuildInfo {
    static var isRelease: Bool {
        #if DEBUG
        false
        #else
        true
        #endif
    }
}

/// Developer-only launch arguments for screenshots and tests. Ignored in release builds.
/// `-StepbopScreen landing|player|setup`, `-StepbopSeek 84`, `-StepbopClock 18:24`, `-StepbopReduceMotion YES`.
struct LaunchOptions {
    var screen: AppModel.Screen?
    var seek: TimeInterval?
    var clockMinutes: Int?
    var reduceMotion = false
    var endCardFreeze: TimeInterval?

    static let current: LaunchOptions = {
        #if DEBUG
        let d = UserDefaults.standard
        var o = LaunchOptions()
        switch d.string(forKey: "StepbopScreen") {
        case "landing": o.screen = .landing
        case "player": o.screen = .player
        case "setup": o.screen = .setup
        default: break
        }
        if d.object(forKey: "StepbopSeek") != nil { o.seek = d.double(forKey: "StepbopSeek") }
        if let clock = d.string(forKey: "StepbopClock") { o.clockMinutes = TodayRules.minutes(clock) }
        o.reduceMotion = d.bool(forKey: "StepbopReduceMotion")
        if d.object(forKey: "StepbopEndCardFreeze") != nil { o.endCardFreeze = d.double(forKey: "StepbopEndCardFreeze") }
        return o
        #else
        return LaunchOptions()
        #endif
    }()
}
