import Foundation

/// One local notification to schedule. The app turns this into a `UNNotificationRequest`.
public struct ReminderSpec: Equatable, Sendable {
    public let identifier: String
    public let routineId: String
    public let title: String
    public let body: String
    public let hour: Int
    public let minute: Int
    /// 1 to 7, Sunday first. Empty means every day.
    public let weekdays: [Int]
    public let deepLink: URL

    public init(identifier: String, routineId: String, title: String, body: String, hour: Int, minute: Int, weekdays: [Int], deepLink: URL) {
        self.identifier = identifier
        self.routineId = routineId
        self.title = title
        self.body = body
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
        self.deepLink = deepLink
    }
}

public struct ReminderInput: Equatable, Sendable {
    public let routineId: String
    public let key: RoutineKey
    public let kidName: String?
    public let time: String
    public let enabled: Bool
    public let weekdays: [Int]

    public init(routineId: String, key: RoutineKey, kidName: String?, time: String, enabled: Bool = true, weekdays: [Int] = []) {
        self.routineId = routineId
        self.key = key
        self.kidName = kidName
        self.time = time
        self.enabled = enabled
        self.weekdays = weekdays
    }
}

public enum ReminderPlan {
    /// iOS keeps 64 pending; Stepbop keeps at most 9.
    public static let maxPending = 9

    public static func deepLink(routineId: String) -> URL {
        URL(string: "stepbop://routine/\(routineId)")!
    }

    /// Parses `stepbop://routine/<routineId>`.
    public static func routineId(from url: URL) -> String? {
        guard url.scheme == "stepbop", url.host == "routine" else { return nil }
        let id = url.pathComponents.filter { $0 != "/" }.first
        return (id?.isEmpty == false) ? id : nil
    }

    public static func spec(for input: ReminderInput) -> ReminderSpec {
        let m = TodayRules.minutes(input.time)
        return ReminderSpec(
            identifier: "reminder.\(input.routineId)",
            routineId: input.routineId,
            title: ReminderCopy.title(name: input.kidName, routine: input.key),
            body: ReminderCopy.body(routine: input.key),
            hour: m / 60,
            minute: m % 60,
            weekdays: input.weekdays.filter { (1...7).contains($0) }.sorted(),
            deepLink: deepLink(routineId: input.routineId)
        )
    }

    /// Enabled reminders in time order, capped at `maxPending`.
    public static func specs(for inputs: [ReminderInput]) -> [ReminderSpec] {
        inputs.filter(\.enabled)
            .sorted { TodayRules.minutes($0.time) < TodayRules.minutes($1.time) }
            .prefix(maxPending)
            .map(spec(for:))
    }
}
