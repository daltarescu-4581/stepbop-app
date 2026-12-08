import Foundation

/// The routine keys the app knows. `routines.key` on the server uses these raw values.
public enum RoutineKey: String, CaseIterable, Codable, Sendable, Hashable {
    case bath, bedtime, wake, hands, teeth, dressed, shoes, cleanup

    /// Launch set (decision 5). Cleanup is a stretch routine and stays off unless its song arrives.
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

    /// Bundled name-free song resource (without extension), or nil when the real file hasn't been delivered.
    public var bundledNameFreeResource: String? {
        switch self {
        case .bath, .bedtime, .wake, .hands: "namefree-\(rawValue)"
        case .teeth, .dressed, .shoes, .cleanup: nil
        }
    }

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

/// Which routines a build may show. Release builds hide any routine whose real song file is missing.
public enum RoutineAvailability {
    public static func visibleRoutines(isRelease: Bool, bundledResourceExists: (String) -> Bool) -> [RoutineKey] {
        RoutineKey.launchSet.filter { key in
            guard let resource = key.bundledNameFreeResource else { return !isRelease }
            return bundledResourceExists(resource) || !isRelease
        }
    }
}
