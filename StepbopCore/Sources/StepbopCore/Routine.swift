import Foundation

/// The routine keys the app knows. `routines.key` on the server uses these raw values.
public enum RoutineKey: String, CaseIterable, Codable, Sendable, Hashable {
    case bath, bedtime, wake, hands, teeth, dressed, shoes, cleanup

    /// Launch set (decision 5, Dave Dec 8). Cleanup is cut from launch.
    public static let launchSet: [RoutineKey] = [.bath, .bedtime, .wake, .hands, .teeth, .dressed, .shoes]

    /// Row label on Today and in the routine list.
    public var label: String {
        switch self {
        case .bath: "Bath"
        case .bedtime: "Bedtime"
        case .wake: "Wake-up"
        case .hands: "Washing hands"
        case .teeth: "Brushing teeth"
        case .dressed: "Getting dressed"
        case .shoes: "Shoes on, out the door"
        case .cleanup: "Cleanup"
        }
    }

    /// The routine word inside sentences: "Time for Theo's {noun}", "The {noun} song is ready when you are."
    public var noun: String {
        switch self {
        case .bath: "bath"
        case .bedtime: "bedtime"
        case .wake: "wake-up"
        case .hands: "handwashing"
        case .teeth: "teeth"
        case .dressed: "clothes"
        case .shoes: "shoes"
        case .cleanup: "cleanup"
        }
    }

    /// Default reminder time, 24h "HH:MM". Bath, bedtime and wake-up are fixed by the spec;
    /// the rest are proposals for Dave to confirm at M4.
    public var defaultTime: String {
        switch self {
        case .bath: "18:30"
        case .bedtime: "19:30"
        case .wake: "07:00"
        case .hands: "17:30"
        case .teeth: "19:15"
        case .dressed: "07:30"
        case .shoes: "08:00"
        case .cleanup: "17:00"
        }
    }

    /// Routines that have name songs in the 200-name catalog (decision 4).
    public var hasNameSongs: Bool {
        switch self {
        case .bath, .bedtime, .hands, .teeth: true
        default: false
        }
    }

    /// Bundled name-free song resource (without extension), or nil when no approved file ships.
    /// Hands uses an unapproved candidate that Dave hasn't heard, so it is behind a flag that is off.
    public func bundledNameFreeResource(flags: FeatureFlags = .current) -> String? {
        switch self {
        case .bath, .bedtime, .wake, .teeth, .dressed, .shoes: "namefree-\(rawValue)"
        case .hands: flags.handsCandidateSong ? FeatureFlags.handsCandidateResource : nil
        case .cleanup: nil
        }
    }

    /// Back-compat shorthand using the current flags.
    public var bundledNameFreeResource: String? { bundledNameFreeResource() }

    /// Hummi's tempo in the player (motion spec).
    public var bpm: Double {
        switch self {
        case .bedtime: 72
        case .bath: 96
        default: 108
        }
    }

    /// Bedtime always uses the night look.
    public var alwaysNight: Bool { self == .bedtime }

    /// Prop tile and sticker art names (asset catalog).
    public var artKey: String { rawValue }

    /// Server emoji for the `routines.emoji` column.
    public var emoji: String {
        switch self {
        case .bath: "🛁"
        case .bedtime: "🌙"
        case .wake: "☀️"
        case .hands: "🧼"
        case .teeth: "🪥"
        case .dressed: "👕"
        case .shoes: "👟"
        case .cleanup: "🧸"
        }
    }

    /// Sort order in the routine list.
    public var sort: Int { RoutineKey.allCases.firstIndex(of: self) ?? 0 }
}

/// Which routines a build may show. A routine shows only when its approved song file ships.
/// Debug builds behave the same, so what Dave sees in the simulator is what ships.
public enum RoutineAvailability {
    public static func visibleRoutines(
        isRelease: Bool,
        flags: FeatureFlags = .current,
        bundledResourceExists: (String) -> Bool
    ) -> [RoutineKey] {
        RoutineKey.launchSet.filter { key in
            guard let resource = key.bundledNameFreeResource(flags: flags) else { return false }
            return bundledResourceExists(resource)
        }
    }
}

/// Switches for things Dave hasn't approved yet. All off in what ships.
public struct FeatureFlags: Equatable, Sendable {
    /// The hands name-free candidate (`hands_namefree_v1_CANDIDATE.mp3`). Dave hasn't heard it. Keep OFF until he approves.
    public var handsCandidateSong: Bool

    public static let handsCandidateResource = "candidate-hands-v1"

    public init(handsCandidateSong: Bool = false) {
        self.handsCandidateSong = handsCandidateSong
    }

    /// Shipping values. Debug builds may override with `-StepbopHandsCandidate YES` to listen.
    public static let shipping = FeatureFlags()

    nonisolated(unsafe) public static var current = FeatureFlags.shipping
}
