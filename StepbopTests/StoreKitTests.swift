import XCTest
import StoreKit
import StoreKitTest
@testable import Stepbop
import StepbopCore

/// StoreKit 2 against `Stepbop.storekit`, before RevenueCat and App Store Connect exist (brief §7). Ported in spirit
/// from the iOS Build Bot's 7 tests (humtime-ios `79811b9`, not reachable from this Mac): rewritten here.
@MainActor
final class StoreKitTests: XCTestCase {
    var session: SKTestSession!

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "Stepbop")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        // Never let a test reach the real App Store (that can ask for an Apple Account sign-in). If the local
        // StoreKit test environment isn't serving the configuration, skip instead of buying anything.
        let products = (try? await Product.products(for: StoreIDs.all)) ?? []
        if products.isEmpty, name.contains("ReleaseWithoutAKey") == false {
            throw XCTSkip("StoreKit test session did not load Stepbop.storekit in this run")
        }
    }

    override func tearDown() async throws {
        session?.clearTransactions()
        session = nil
    }

    func service() -> PurchaseService {
        PurchaseService(config: .empty, allowStoreKitWithoutKey: true)
    }

    func testBothProductsLoadWithTheirNamesAndAPrice() async throws {
        let products = try await Product.products(for: StoreIDs.all)
        XCTAssertEqual(Set(products.map(\.id)), Set(StoreIDs.all))
        for p in products {
            XCTAssertFalse(p.displayPrice.isEmpty)
            XCTAssertEqual(p.displayName, p.id == StoreIDs.annual ? "Stepbop Annual" : "Stepbop Monthly")
            XCTAssertEqual(p.type, .autoRenewable)
            XCTAssertEqual(p.subscription?.subscriptionGroupID.isEmpty, false)
        }
    }

    func testBothHaveASevenDayFreeTrial() async throws {
        for p in try await Product.products(for: StoreIDs.all) {
            let intro = try XCTUnwrap(p.subscription?.introductoryOffer, p.id)
            XCTAssertEqual(intro.paymentMode, .freeTrial)
            XCTAssertEqual(intro.period.unit, .week)
            XCTAssertEqual(intro.period.value, 1)
        }
    }

    func testFamilySharingIsOn() async throws {
        for p in try await Product.products(for: StoreIDs.all) { XCTAssertTrue(p.isFamilyShareable, p.id) }
    }

    func testOffersComeFromStoreKitWithAnnualAndMonthly() async {
        let s = service()
        await s.loadOffers(userId: nil)
        XCTAssertEqual(Set(s.offers.keys), [.annual, .monthly])
        XCTAssertTrue(s.offers[.annual]?.freeTrial == true)
        XCTAssertFalse(s.previewPrices)
    }

    func testBuyingAnnualGrantsPremium() async {
        let s = service()
        await s.loadOffers(userId: nil)
        XCTAssertFalse(s.isPaid)
        let outcome = await s.purchase(.annual, userId: nil)
        XCTAssertEqual(outcome, .paid)
        XCTAssertTrue(s.isPaid)
    }

    func testBuyingMonthlyGrantsPremiumAndRestoreFindsIt() async {
        let s = service()
        await s.loadOffers(userId: nil)
        _ = await s.purchase(.monthly, userId: nil)
        let fresh = service()
        await fresh.refresh()
        XCTAssertTrue(fresh.isPaid)
    }

    func testNothingBoughtMeansFreeAndRestoreSaysSo() async {
        let s = service()
        await s.refresh()
        XCTAssertFalse(s.isPaid)
        let restored = await s.restore(userId: nil)
        XCTAssertFalse(restored)
    }

    func testRefundedSubscriptionIsNotPaid() async throws {
        let s = service()
        await s.loadOffers(userId: nil)
        _ = await s.purchase(.monthly, userId: nil)
        XCTAssertTrue(s.isPaid)
        let maybeLatest = await StoreKit.Transaction.latest(for: StoreIDs.monthly)
        let latest = try XCTUnwrap(maybeLatest)
        guard case .verified(let t) = latest else { return XCTFail("unverified") }
        try session.refundTransaction(identifier: UInt(t.id))
        try await Task.sleep(for: .milliseconds(500))
        await s.refresh()
        XCTAssertFalse(s.isPaid, "a refunded subscription is not premium")
    }

    func testFailedPurchaseNeverCrashesAndChargesNothing() async {
        session.failTransactionsEnabled = true
        let s = service()
        await s.loadOffers(userId: nil)
        let outcome = await s.purchase(.annual, userId: nil)
        XCTAssertEqual(outcome, .failed)
        XCTAssertFalse(s.isPaid)
    }

    func testReleaseWithoutAKeyHidesPurchases() {
        let off = PurchaseService(config: .empty, allowStoreKitWithoutKey: false)
        XCTAssertFalse(off.available)
        XCTAssertEqual(off.mode, .off)
        let testKey = PurchaseService(config: AppConfig(dictionary: ["RevenueCatAPIKey": "test_abc"]), allowStoreKitWithoutKey: false)
        XCTAssertEqual(testKey.mode, .off, "a Test Store key never turns purchases on")
    }
}
