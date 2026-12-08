import XCTest
import AVFoundation
import UIKit
@testable import Stepbop
import StepbopCore

final class AppBundleTests: XCTestCase {
    func testBundleIdentifierIsTheAppStoreRecord() {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "ai.zoraneon.humtime")
    }

    func testBundledNameFreeSongsArePresent() throws {
        let expected: [String: ClosedRange<Double>] = [
            "namefree-bath": 80...90, "namefree-bedtime": 78...90, "namefree-wake": 50...60, "namefree-hands": 50...65,
        ]
        for (resource, range) in expected {
            let url = try XCTUnwrap(Bundle.main.url(forResource: resource, withExtension: "mp3"), resource)
            let player = try AVAudioPlayer(contentsOf: url)
            XCTAssertTrue(range.contains(player.duration), "\(resource) is \(player.duration) s")
        }
    }

    func testReleaseShowsOnlyRoutinesWhoseSongShips() {
        let visible = RoutineAvailability.visibleRoutines(isRelease: true) { Bundle.main.url(forResource: $0, withExtension: "mp3") != nil }
        XCTAssertEqual(visible, [.bath, .bedtime, .wake, .hands])
    }

    func testFontsAreBundledAndRegistered() {
        for name in ["Fraunces-Semibold", "Figtree-Regular", "Figtree-Medium", "Figtree-SemiBold", "Figtree-Bold"] {
            XCTAssertNotNil(UIFont(name: name, size: 20), name)
        }
    }

    func testAudioBackgroundModeAndDeepLinkScheme() throws {
        let info = try XCTUnwrap(Bundle.main.infoDictionary)
        XCTAssertEqual(info["UIBackgroundModes"] as? [String], ["audio"])
        let types = try XCTUnwrap(info["CFBundleURLTypes"] as? [[String: Any]])
        XCTAssertTrue(types.contains { ($0["CFBundleURLSchemes"] as? [String])?.contains("stepbop") == true })
    }

    func testExampleSecretsAreNotShipped() {
        XCTAssertNil(Bundle.main.url(forResource: "Secrets.example", withExtension: "plist"))
    }

    func testHummiPathsParse() {
        XCTAssertFalse(HummiArt.body.isEmpty)
        XCTAssertFalse(HummiArt.wing.isEmpty)
        XCTAssertFalse(HummiArt.legs.isEmpty)
        XCTAssertGreaterThan(HummiArt.body.boundingRect.width, 100)
    }

    @MainActor
    func testBathSongPlaysFromTheBundle() async throws {
        let player = SongPlayer()
        XCTAssertTrue(player.play(.bundledNameFree("namefree-bath"), routine: .bath, title: "Bath"))
        XCTAssertEqual(player.state, .playing)
        XCTAssertEqual(player.duration, 85.5, accuracy: 1.5)
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertGreaterThan(player.currentTime, 0.1)
        player.pause()
        XCTAssertEqual(player.state, .paused)
        player.stop()
        XCTAssertEqual(player.state, .idle)
    }

    @MainActor
    func testUndeliveredSongPlaysSilentStubInDevelopment() {
        let player = SongPlayer()
        XCTAssertTrue(player.play(.devSilentStub, routine: .teeth, title: "Brushing teeth"))
        XCTAssertEqual(player.duration, 20, accuracy: 0.5)
        player.stop()
        XCTAssertFalse(player.play(.unavailable, routine: .teeth, title: "Brushing teeth"))
    }
}
