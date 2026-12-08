import Foundation

public struct TodayRoutine: Equatable, Sendable, Identifiable {
    public let id: String
    public let key: RoutineKey
    /// 24h "HH:MM"
    public let time: String
    public let enabled: Bool
    public let kidName: String?
    public let kidOrder: Int

    public init(id: String, key: RoutineKey, time: String, enabled: Bool = true, kidName: String? = nil, kidOrder: Int = 0) {
        self.id = id
        self.key = key
        self.time = time
        self.enabled = enabled
        self.kidName = kidName
        self.kidOrder = kidOrder
    }
}

public enum TodayStatus: String, Equatable, Sendable {
    case done, now, next, upcoming, notStarted, tomorrow
}

public struct TodayRow: Equatable, Sendable, Identifiable {
    public let routine: TodayRoutine
    public let status: TodayStatus
    public let statusLabel: String
    /// The single open row (Now, or Next when nothing is Now). It carries the one Start button.
    public let expanded: Bool
    public var id: String { routine.id }
}

/// Today rules (spec): one list sorted by time; Now from 15 minutes before to 60 after; Next is the soonest
/// ahead; a wake-up earlier than now shows "Tomorrow"; one open row, one Start; no counts; night look after 6 PM.
public enum TodayRules {
    public static let nowBeforeMinutes = 15
    public static let nowAfterMinutes = 60
    public static let nightStartsHour = 18
    public static let nightEndsHour = 5

    public static func minutes(_ hhmm: String) -> Int {
        let parts = hhmm.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return 0 }
        return parts[0] * 60 + parts[1]
    }

    public static func minutes(of date: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    public static func inNowWindow(_ time: String, nowMinutes: Int) -> Bool {
        let t = minutes(time)
        return nowMinutes >= t - nowBeforeMinutes && nowMinutes <= t + nowAfterMinutes
    }

    public static func isNight(nowMinutes: Int) -> Bool {
        nowMinutes >= nightStartsHour * 60 || nowMinutes < nightEndsHour * 60
    }

    /// "6:30 PM"
    public static func formatTime(_ hhmm: String) -> String {
        formatMinutes(minutes(hhmm))
    }

    public static func formatMinutes(_ mins: Int) -> String {
        let m = ((mins % 1440) + 1440) % 1440
        let h24 = m / 60
        let h12 = h24 % 12 == 0 ? 12 : h24 % 12
        return String(format: "%d:%02d %@", h12, m % 60, h24 < 12 ? "AM" : "PM")
    }

    public static func rows(routines: [TodayRoutine], nowMinutes: Int, doneIds: Set<String>) -> [TodayRow] {
        let sorted = routines.filter(\.enabled).sorted {
            let a = minutes($0.time), b = minutes($1.time)
            return a != b ? a < b : $0.kidOrder < $1.kidOrder
        }

        enum Raw { case done, inWindow, upcoming, notStarted, tomorrow }
        let raws: [Raw] = sorted.map { r in
            if doneIds.contains(r.id) { return .done }
            if inNowWindow(r.time, nowMinutes: nowMinutes) { return .inWindow }
            if nowMinutes < minutes(r.time) - nowBeforeMinutes { return .upcoming }
            return r.key == .wake ? .tomorrow : .notStarted
        }

        let nowIndex = raws.firstIndex { if case .inWindow = $0 { return true }; return false }
        var nextAssigned = false
        return zip(sorted, raws).enumerated().map { index, pair in
            let (routine, raw) = pair
            let status: TodayStatus
            switch raw {
            case .done: status = .done
            case .notStarted: status = .notStarted
            case .tomorrow: status = .tomorrow
            case .inWindow: status = index == nowIndex ? .now : .upcoming
            case .upcoming:
                if nowIndex == nil && !nextAssigned {
                    status = .next
                    nextAssigned = true
                } else {
                    status = .upcoming
                }
            }
            return TodayRow(
                routine: routine,
                status: status,
                statusLabel: label(status, routine: routine),
                expanded: status == .now || status == .next
            )
        }
    }

    /// The row with the one Start button, if any.
    public static func openRow(_ rows: [TodayRow]) -> TodayRow? {
        rows.first(where: \.expanded)
    }

    static func label(_ status: TodayStatus, routine: TodayRoutine) -> String {
        switch status {
        case .done: Copy.routineIsDone(routine.key)
        case .now: "Now"
        case .next: "Next"
        case .tomorrow: "Tomorrow"
        case .notStarted: "Not started · Start anyway"
        case .upcoming: formatTime(routine.time)
        }
    }
}
