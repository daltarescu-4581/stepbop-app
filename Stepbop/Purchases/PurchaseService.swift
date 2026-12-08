import Foundation
import StoreKit
import RevenueCat
import StepbopCore

struct PlanOffer: Equatable {
    let plan: Plan
    /// StoreKit's localized display price. Never typed by hand.
    let displayPrice: String
    let freeTrial: Bool
}

enum PurchaseOutcome: Equatable {
    case paid, cancelled, pending, failed
}

/// RevenueCat when an `appl_` key is configured. Developer builds without a key use StoreKit 2 directly
/// against `Stepbop.storekit`. A release build without a key hides the paywall and locks nothing.
/// Purchase, restore and a missing key never crash.
@MainActor
final class PurchaseService: ObservableObject {
    enum Mode: Equatable { case revenueCat, storeKit, off }

    let mode: Mode
    private let apiKey: String?
    @Published private(set) var offers: [Plan: PlanOffer] = [:]
    @Published private(set) var isPaid = false {
        didSet { if oldValue != isPaid { onEntitlementChange?() } }
    }
    /// The app re-syncs reminders and gates when this changes.
    var onEntitlementChange: (() -> Void)?
    /// A purchase or restore happened: remember it so a signed-out buyer is checked at launch.
    var onTouched: (() -> Void)?
    /// Developer screenshots: prices were read from the bundled StoreKit configuration file, not the store.
    @Published private(set) var previewPrices = false

    private var packages: [Plan: Package] = [:]
    private var products: [Plan: StoreKit.Product] = [:]
    private var updates: Task<Void, Never>?
    private var infoStream: Task<Void, Never>?

    init(config: AppConfig, allowStoreKitWithoutKey: Bool) {
        if let key = config.revenueCatAPIKey {
            mode = .revenueCat
            apiKey = key
        } else if allowStoreKitWithoutKey {
            mode = .storeKit
            apiKey = nil
        } else {
            mode = .off
            apiKey = nil
        }
        if mode == .storeKit { listenForTransactions() }
    }

    var available: Bool { mode != .off }

    #if DEBUG
    /// `-StepbopPaid YES` for screenshots of the paid state.
    func debugSetPaid(_ paid: Bool) { isPaid = paid }
    #endif

    // MARK: RevenueCat set-up

    /// Configured lazily: after sign-in (with the Supabase user id) or when a parent opens the paywall.
    private func configureIfNeeded(userId: String?) {
        guard mode == .revenueCat, let apiKey else { return }
        if !Purchases.isConfigured {
            #if DEBUG
            Purchases.logLevel = .warn
            #endif
            if let userId {
                Purchases.configure(withAPIKey: apiKey, appUserID: userId)
            } else {
                Purchases.configure(withAPIKey: apiKey)
            }
        }
        guard infoStream == nil else { return }
        infoStream = Task { [weak self] in
            for await info in Purchases.shared.customerInfoStream {
                await MainActor.run { self?.apply(info) }
            }
        }
    }

    /// Launch, signed out: only a phone that has bought or restored before talks to RevenueCat.
    func resumeIfTouched() async {
        guard mode == .revenueCat else { return }
        configureIfNeeded(userId: nil)
        await refresh()
    }

    func signedIn(userId: String) async {
        switch mode {
        case .revenueCat:
            if Purchases.isConfigured {
                if let result = try? await Purchases.shared.logIn(userId) { apply(result.customerInfo) }
            } else {
                configureIfNeeded(userId: userId)
                await refresh()
            }
        case .storeKit, .off:
            break
        }
    }

    func signedOut() async {
        guard mode == .revenueCat, Purchases.isConfigured else { return }
        _ = try? await Purchases.shared.logOut()
        isPaid = false
    }

    // MARK: Entitlement

    func refresh() async {
        switch mode {
        case .revenueCat:
            guard Purchases.isConfigured, let info = try? await Purchases.shared.customerInfo() else { return }
            apply(info)
        case .storeKit:
            var active: Set<String> = []
            for await result in StoreKit.Transaction.currentEntitlements {
                guard case .verified(let t) = result, t.revocationDate == nil else { continue }
                if let expires = t.expirationDate, expires <= Date() { continue }
                active.insert(t.productID)
            }
            isPaid = PurchaseRules.isPaid(activeEntitlements: PurchaseRules.entitlements(fromActiveProductIDs: active))
        case .off:
            isPaid = false
        }
    }

    private func apply(_ info: CustomerInfo) {
        isPaid = PurchaseRules.isPaid(activeEntitlements: Set(info.entitlements.active.keys))
    }

    private func listenForTransactions() {
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refresh()
            }
        }
    }

    // MARK: Offers

    func loadOffers(userId: String?) async {
        switch mode {
        case .revenueCat:
            configureIfNeeded(userId: userId)
            guard let offerings = try? await Purchases.shared.offerings(),
                  let offering = offerings.offering(identifier: StoreIDs.offering) ?? offerings.current else { return }
            var found: [Plan: PlanOffer] = [:]
            for plan in Plan.allCases {
                let package = plan == .annual ? offering.annual : offering.monthly
                guard let package else { continue }
                packages[plan] = package
                let eligibility = await Purchases.shared.checkTrialOrIntroDiscountEligibility(product: package.storeProduct)
                let trial = package.storeProduct.introductoryDiscount?.paymentMode == .freeTrial && eligibility != .ineligible
                found[plan] = PlanOffer(plan: plan, displayPrice: package.storeProduct.localizedPriceString, freeTrial: trial)
            }
            offers = found
        case .storeKit:
            let loaded = (try? await StoreKit.Product.products(for: StoreIDs.all)) ?? []
            var found: [Plan: PlanOffer] = [:]
            for product in loaded {
                guard let plan = Plan.allCases.first(where: { $0.productID == product.id }) else { continue }
                products[plan] = product
                var trial = product.subscription?.introductoryOffer?.paymentMode == .freeTrial
                if trial, let sub = product.subscription { trial = await sub.isEligibleForIntroOffer }
                found[plan] = PlanOffer(plan: plan, displayPrice: product.displayPrice, freeTrial: trial)
            }
            #if DEBUG
            if found.isEmpty, let preview = StoreKitPreview.offers() {
                found = preview
                previewPrices = true
            }
            #endif
            offers = found
        case .off:
            offers = [:]
        }
    }

    // MARK: Buy and restore

    func purchase(_ plan: Plan, userId: String?) async -> PurchaseOutcome {
        onTouched?()
        switch mode {
        case .revenueCat:
            configureIfNeeded(userId: userId)
            guard let package = packages[plan] else { return .failed }
            do {
                let result = try await Purchases.shared.purchase(package: package)
                if result.userCancelled { return .cancelled }
                apply(result.customerInfo)
                return isPaid ? .paid : .pending
            } catch let error as RevenueCat.ErrorCode where error == .purchaseCancelledError {
                return .cancelled
            } catch {
                return .failed
            }
        case .storeKit:
            guard let product = products[plan] else { return .failed }
            do {
                let options: Set<StoreKit.Product.PurchaseOption> = userId.flatMap(UUID.init(uuidString:)).map { [.appAccountToken($0)] } ?? []
                switch try await product.purchase(options: options) {
                case .success(let verification):
                    guard case .verified(let t) = verification else { return .failed }
                    await t.finish()
                    await refresh()
                    return isPaid ? .paid : .pending
                case .userCancelled:
                    return .cancelled
                case .pending:
                    return .pending
                @unknown default:
                    return .failed
                }
            } catch {
                return .failed
            }
        case .off:
            return .failed
        }
    }

    /// Returns true when the premium entitlement is active afterwards.
    func restore(userId: String?) async -> Bool {
        onTouched?()
        switch mode {
        case .revenueCat:
            configureIfNeeded(userId: userId)
            guard let info = try? await Purchases.shared.restorePurchases() else { return false }
            apply(info)
        case .storeKit:
            // Developer path only. No AppStore.sync(): it asks for an Apple Account sign-in, which this build
            // must never trigger. Current entitlements are read on the device instead.
            await refresh()
        case .off:
            return false
        }
        return isPaid
    }
}

#if DEBUG
/// Developer screenshots launched outside Xcode can't reach the StoreKit test environment, so the paywall reads
/// the display prices from the bundled `Stepbop.storekit` (copied into Debug builds only). Labeled on screen.
enum StoreKitPreview {
    static func offers() -> [Plan: PlanOffer]? {
        guard let url = Bundle.main.url(forResource: "Stepbop", withExtension: "storekit"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let groups = json["subscriptionGroups"] as? [[String: Any]] else { return nil }
        var out: [Plan: PlanOffer] = [:]
        let currency = NumberFormatter()
        currency.numberStyle = .currency
        currency.locale = Locale(identifier: "en_US")
        for group in groups {
            for sub in (group["subscriptions"] as? [[String: Any]]) ?? [] {
                guard let id = sub["productID"] as? String,
                      let plan = Plan.allCases.first(where: { $0.productID == id }),
                      let raw = sub["displayPrice"] as? String, let value = Double(raw),
                      let price = currency.string(from: NSNumber(value: value)) else { continue }
                let intro = (sub["introductoryOffer"] as? [String: Any])?["paymentMode"] as? String
                out[plan] = PlanOffer(plan: plan, displayPrice: price, freeTrial: intro == "free")
            }
        }
        return out.isEmpty ? nil : out
    }
}
#endif
