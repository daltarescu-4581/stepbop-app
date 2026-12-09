#if DEBUG
import Foundation
import UserNotifications

/// Debug-only stand-in for the notification center, used when a UI test launches with
/// `-uiTestNotificationsAuthorized YES`. It reports `.authorized`, records every request that is added,
/// and "delivers and taps" a time-interval reminder once its interval has passed by opening the same
/// deep link a real tap opens. Release builds do not contain it.
@MainActor
final class UITestNotificationCenter: NotificationCentering {
    private(set) var requests: [UNNotificationRequest] = []
    private var deliveries: [String: Task<Void, Never>] = [:]

    func authorizationStatus() async -> UNAuthorizationStatus { .authorized }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool { true }

    func pendingIdentifiers() async -> [String] { requests.map(\.identifier) }

    func add(_ request: UNNotificationRequest) async throws {
        let id = request.identifier
        deliveries[id]?.cancel()
        requests.removeAll { $0.identifier == id }
        requests.append(request)
        guard let trigger = request.trigger as? UNTimeIntervalNotificationTrigger,
              let link = AppDelegate.deepLink(from: request.content.userInfo) else { return }
        deliveries[id] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(trigger.timeInterval))
            guard !Task.isCancelled else { return }
            self?.requests.removeAll { $0.identifier == id }
            AppModel.shared.open(link)
        }
    }

    func removePending(withIdentifiers identifiers: [String]) {
        for id in identifiers { deliveries[id]?.cancel() }
        requests.removeAll { identifiers.contains($0.identifier) }
    }

    func removeAllPending() { removePending(withIdentifiers: requests.map(\.identifier)) }

    func removeAllDelivered() {}

    /// One line per recorded request: `identifier|title|delay=N` or `identifier|title|calendar`.
    var summary: String {
        requests.map { r in
            let when = (r.trigger as? UNTimeIntervalNotificationTrigger).map { trigger in "delay=\(Int(trigger.timeInterval))" } ?? "calendar"
            return "\(r.identifier)|\(r.content.title)|\(when)"
        }.joined(separator: ";")
    }
}
#endif
