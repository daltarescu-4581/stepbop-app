import UIKit
import UserNotifications
import StepbopCore

/// Local notifications only, no push. Weekly repeating; every day when no weekdays are set. At most 9 pending.
@MainActor
final class ReminderScheduler: ObservableObject {
    static let reminderPrefix = "reminder."
    static let tryPrefix = "try."

    @Published private(set) var status: UNAuthorizationStatus = .notDetermined
    private let center = UNUserNotificationCenter.current()

    func refreshStatus() async {
        status = await center.notificationSettings().authorizationStatus
    }

    /// Asked only at the first "Try a reminder in 10 seconds" or Save (brief §6).
    @discardableResult
    func requestPermissionIfNeeded() async -> Bool {
        await refreshStatus()
        if status == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshStatus()
        }
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    var isAllowed: Bool { status == .authorized || status == .provisional || status == .ephemeral }

    static func content(for spec: ReminderSpec) -> UNMutableNotificationContent {
        let c = UNMutableNotificationContent()
        c.title = spec.title
        c.body = spec.body
        c.sound = .default
        c.userInfo = ["routineId": spec.routineId, "deepLink": spec.deepLink.absoluteString]
        return c
    }

    private var syncChain: Task<Void, Never>?

    /// Replaces every scheduled routine reminder with `specs`. Calls run one after another, so the last
    /// snapshot always wins.
    func sync(_ specs: [ReminderSpec]) async {
        let previous = syncChain
        let next = Task { @MainActor in
            await previous?.value
            await self.apply(specs)
        }
        syncChain = next
        await next.value
    }

    private func apply(_ specs: [ReminderSpec]) async {
        await refreshStatus()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.reminderPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard isAllowed else { return }
        var requests: [UNNotificationRequest] = []
        for spec in specs {
            if spec.weekdays.isEmpty {
                var comps = DateComponents()
                comps.hour = spec.hour
                comps.minute = spec.minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
                requests.append(UNNotificationRequest(identifier: spec.identifier, content: Self.content(for: spec), trigger: trigger))
            } else {
                for day in spec.weekdays {
                    var comps = DateComponents()
                    comps.weekday = day
                    comps.hour = spec.hour
                    comps.minute = spec.minute
                    let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
                    requests.append(UNNotificationRequest(identifier: "\(spec.identifier).\(day)", content: Self.content(for: spec), trigger: trigger))
                }
            }
        }
        for request in requests.prefix(ReminderPlan.maxPending) {
            try? await center.add(request)
        }
    }

    /// The real 10-second reminder on the evening screen.
    func scheduleTry(_ spec: ReminderSpec, seconds: TimeInterval = 10) async -> Bool {
        guard await requestPermissionIfNeeded() else { return false }
        let id = Self.tryPrefix + spec.routineId
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: Self.content(for: spec), trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    func pendingReminderIdentifiers() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    func openSystemSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

/// Notification taps open `stepbop://routine/<routineId>`; reminders also show while Stepbop is open.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let link = (info["deepLink"] as? String).flatMap(URL.init(string:))
            ?? (info["routineId"] as? String).map { ReminderPlan.deepLink(routineId: $0) }
        guard let link else { return }
        await MainActor.run { AppModel.shared.open(link) }
    }
}
