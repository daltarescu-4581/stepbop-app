import XCTest
import RevenueCat
@testable import Stepbop
import StepbopCore

/// Counts every request that goes through the URL loading system while installed.
final class CountingProtocol: URLProtocol {
    nonisolated(unsafe) static var count = 0
    override class func canInit(with request: URLRequest) -> Bool {
        count += 1
        return false
    }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
}

@MainActor
final class FlowTests: XCTestCase {
    var model: AppModel { AppModel.shared }

    override func setUp() async throws {
        model.player.stop()
        model.sheet = nil
        model.family = FamilyState()
    }

    override func tearDown() async throws {
        model.player.stop()
        model.sheet = nil
        model.family = FamilyState()
    }

    /// Brief §10: "no network call before sign-in". Signed out, the whole loop runs with no backend client,
    /// no purchases client, and no request through the URL loading system.
    func testSignedOutLoopMakesNoNetworkCall() async throws {
        URLProtocol.registerClass(CountingProtocol.self)
        defer { URLProtocol.unregisterClass(CountingProtocol.self) }
        CountingProtocol.count = 0

        model.hearIt()
        model.agreeToConsent()
        model.finishSetup(name: "Theo", bathTime: "18:30")
        let bath = try XCTUnwrap(model.family.routines.first)
        await model.start(routineId: bath.id)
        XCTAssertEqual(model.player.state, .playing)
        XCTAssertEqual(model.nowPlaying?.kind, .nameFreeUntilSaved(name: "Theo"))
        model.closePlayer()

        XCTAssertNil(model.account.backend, "no Supabase client before Save")
        XCTAssertNil(model.account.songs)
        XCTAssertFalse(Purchases.isConfigured, "RevenueCat is configured only after sign-in or at the paywall")
        XCTAssertEqual(CountingProtocol.count, 0)
    }

    func testSetupMakesTheBathRoutineAtTheChosenTime() {
        model.agreeToConsent()
        XCTAssertEqual(model.family.consent?.version, "2026-11-25")
        model.finishSetup(name: "  Sophia ", bathTime: "18:00")
        XCTAssertEqual(model.family.kids.map(\.name), ["Sophia"])
        XCTAssertEqual(model.family.routines.map(\.key), [.bath])
        XCTAssertEqual(model.family.routines.first?.time, "18:00")
        XCTAssertEqual(model.screen, .evening)
    }

    func testReminderTapDeepLinkPlaysThatRoutine() async throws {
        model.finishSetup(name: "Theo", bathTime: "18:30")
        let bath = try XCTUnwrap(model.family.routines.first)
        model.open(ReminderPlan.deepLink(routineId: bath.id))
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(model.screen, .player)
        XCTAssertEqual(model.nowPlaying?.routineId, bath.id)
        XCTAssertEqual(model.player.state, .playing)
    }

    func testFreeFamilyMeetsThePaywallAtTheSecondRoutine() {
        guard model.purchases.available, !model.purchases.isPaid else { return }
        model.finishSetup(name: "Theo", bathTime: "18:30")
        model.addRoutine(.teeth, kidId: model.family.kids[0].id)
        XCTAssertEqual(model.sheet, .paywall)
        XCTAssertEqual(model.family.routines.count, 1)
        model.sheet = nil
        XCTAssertFalse(model.addKid(name: "Rory"))
        XCTAssertEqual(model.sheet, .paywall, "second child is a paywall moment too")
    }

    func testVisibleRoutinesHideTheHandsCandidate() {
        XCTAssertFalse(model.visibleRoutineKeys.contains(.hands))
        XCTAssertEqual(model.visibleRoutineKeys, [.bath, .bedtime, .wake, .teeth, .dressed, .shoes])
    }

    func testFirstFinishedSongOffersSave() async throws {
        guard model.account.isAvailable else { return }
        model.finishSetup(name: "Theo", bathTime: "18:30")
        let bath = try XCTUnwrap(model.family.routines.first)
        await model.start(routineId: bath.id, startAt: 84.5)
        try await Task.sleep(for: .seconds(3.5))
        XCTAssertTrue(model.family.isDone(bath.id, on: Date()))
        XCTAssertEqual(model.sheet, .save)
    }

    func testStepIsDoneWhenTheSongEnds() async throws {
        model.finishSetup(name: "Theo", bathTime: "18:30")
        let bath = try XCTUnwrap(model.family.routines.first)
        await model.start(routineId: bath.id, startAt: 84.8)
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(model.player.state, .finished)
        XCTAssertTrue(model.family.isDone(bath.id, on: Date()))
        XCTAssertNotNil(model.family.stickers[bath.id])
        XCTAssertEqual(model.lastEarnedSticker, bath.id)
    }
}
