import Foundation

/// Product and entitlement identifiers on record (iOS Build Bot, Dec 7). Prices are never written here.
public enum StoreIDs {
    public static let monthly = "stepbop_family_monthly"
    public static let annual = "stepbop_family_annual"
    public static let all: [String] = [annual, monthly]
    public static let group = "stepbop"
    public static let entitlement = "premium"
    public static let offering = "default"
    public static let introDays = 7
}

public enum PurchaseRules {
    /// Paid only when the `premium` entitlement is active. Never by product id alone.
    public static func isPaid(activeEntitlements: Set<String>) -> Bool {
        activeEntitlements.contains(StoreIDs.entitlement)
    }

    /// StoreKit-only path (no RevenueCat key yet): a current transaction for one of our products grants `premium`.
    public static func entitlements(fromActiveProductIDs ids: Set<String>) -> Set<String> {
        ids.isDisjoint(with: StoreIDs.all) ? [] : [StoreIDs.entitlement]
    }
}

public enum Plan: String, CaseIterable, Sendable {
    case annual, monthly

    public var productID: String { self == .annual ? StoreIDs.annual : StoreIDs.monthly }
    public var displayName: String { self == .annual ? "Stepbop Annual" : "Stepbop Monthly" }
    public var periodWord: String { self == .annual ? "year" : "month" }
}

/// Paywall words. Prices come in as StoreKit's display strings; this file never contains a price.
public enum PaywallCopy {
    public static let headline = "Every step gets a song."
    public static let proof = "The song ends. The step is done."
    public static let features = [
        "A song and a reminder for every routine",
        "Songs that sing your child's name, for 200 common names",
        "Up to four children, with Family Sharing",
    ]
    public static let cta = "Start 7-day free trial"
    public static let subscribe = "Subscribe"
    public static let notNow = "Not now"
    public static let restore = "Restore Purchases"
    public static let privacy = "Privacy"
    public static let terms = "Terms"
    public static let purchasing = "One moment."
    public static let failed = "That didn't go through. Nothing was charged."
    public static let pending = "Waiting for approval. Stepbop turns on when the purchase is confirmed."
    public static let nothingToRestore = "No subscription found for this Apple Account."
    public static let restored = "Your subscription is active."
    public static let bestValue = "Best value"

    public static func trialEndDate(from start: Date, days: Int = StoreIDs.introDays, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: days, to: start) ?? start
    }

    public static func priceLine(price: String, plan: Plan) -> String {
        "\(price) a \(plan.periodWord)"
    }

    /// "Free for 7 days, then $49.99 a year. Your trial ends December 15."
    public static func trialLine(price: String, plan: Plan, trialEnds: Date, locale: Locale = .current) -> String {
        let date = trialEnds.formatted(Date.FormatStyle(date: .long, time: .omitted).locale(locale))
        return "Free for 7 days, then \(price) a \(plan.periodWord). Your trial ends \(date)."
    }

    public static let renewal = "Renews automatically until you cancel. Cancel anytime in Settings on your iPhone at least 24 hours before it renews."
    public static let noKeyNote = "Developer build: purchases are off because no RevenueCat key is set. The paywall is hidden."
}
