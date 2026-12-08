import XCTest
@testable import StepbopCore

final class RoutineTests: XCTestCase {
    func testLaunchSetIsSevenRoutinesBathFirst() {
        XCTAssertEqual(RoutineKey.launchSet, [.bath, .bedtime, .wake, .hands, .teeth, .dressed, .shoes])
        XCTAssertFalse(RoutineKey.launchSet.contains(.cleanup))
    }

    func testNameSongsOnlyForBathBedtimeHandsTeeth() {
        XCTAssertEqual(Set(RoutineKey.allCases.filter(\.hasNameSongs)), [.bath, .bedtime, .hands, .teeth])
    }

    func testSpecDefaultTimes() {
        XCTAssertEqual(RoutineKey.bath.defaultTime, "18:30")
        XCTAssertEqual(RoutineKey.bedtime.defaultTime, "19:30")
        XCTAssertEqual(RoutineKey.wake.defaultTime, "07:00")
        // Dave's defaults, Dec 8.
        XCTAssertEqual(RoutineKey.hands.defaultTime, "17:30")
        XCTAssertEqual(RoutineKey.teeth.defaultTime, "19:15")
        XCTAssertEqual(RoutineKey.dressed.defaultTime, "07:30")
        XCTAssertEqual(RoutineKey.shoes.defaultTime, "08:00")
    }

    static let shipped: Set<String> = [
        "namefree-bath", "namefree-bedtime", "namefree-wake", "namefree-teeth", "namefree-dressed", "namefree-shoes",
        FeatureFlags.handsCandidateResource,
    ]

    func testHandsCandidateIsHiddenWhileTheFlagIsOff() {
        XCTAssertFalse(FeatureFlags.shipping.handsCandidateSong, "the hands candidate must not ship until Dave approves it")
        let visible = RoutineAvailability.visibleRoutines(isRelease: true, flags: .shipping) { Self.shipped.contains($0) }
        XCTAssertEqual(visible, [.bath, .bedtime, .wake, .teeth, .dressed, .shoes])
        XCTAssertNil(RoutineKey.hands.bundledNameFreeResource(flags: .shipping))
        var on = FeatureFlags.shipping
        on.handsCandidateSong = true
        XCTAssertEqual(RoutineKey.hands.bundledNameFreeResource(flags: on), FeatureFlags.handsCandidateResource)
        XCTAssertEqual(RoutineAvailability.visibleRoutines(isRelease: true, flags: on) { Self.shipped.contains($0) }, RoutineKey.launchSet)
    }

    func testRoutinesWithoutTheirSongAreHidden() {
        let missingBath = RoutineAvailability.visibleRoutines(isRelease: true, flags: .shipping) { $0 != "namefree-bath" && Self.shipped.contains($0) }
        XCTAssertFalse(missingBath.contains(.bath))
        XCTAssertFalse(RoutineAvailability.visibleRoutines(isRelease: false, flags: .shipping) { _ in true }.contains(.cleanup))
    }

    func testReminderNounsForTheNewRoutines() {
        XCTAssertEqual(ReminderCopy.title(name: "Theo", routine: .dressed), "Time for Theo's clothes")
        XCTAssertEqual(ReminderCopy.title(name: "Theo", routine: .shoes), "Time for Theo's shoes")
        XCTAssertEqual(ReminderCopy.title(name: "Theo", routine: .teeth), "Time for Theo's teeth")
    }
}

final class ReminderCopyTests: XCTestCase {
    func testTitleAndBody() {
        XCTAssertEqual(ReminderCopy.title(name: "Theo", routine: .bath), "Time for Theo's bath")
        XCTAssertEqual(ReminderCopy.title(name: nil, routine: .bath), "Time for bath")
        XCTAssertEqual(ReminderCopy.title(name: "  ", routine: .wake), "Time for wake-up")
        XCTAssertEqual(ReminderCopy.body(routine: .bath), "The bath song is ready when you are.")
        XCTAssertEqual(ReminderCopy.body(routine: .bedtime), "The bedtime song is ready when you are.")
    }

    func testScheduledSpecUsesTheSameCopy() {
        for key in RoutineKey.allCases {
            let spec = ReminderPlan.spec(for: ReminderInput(routineId: "r-\(key.rawValue)", key: key, kidName: "Sophia", time: key.defaultTime))
            XCTAssertEqual(spec.title, ReminderCopy.title(name: "Sophia", routine: key))
            XCTAssertEqual(spec.body, ReminderCopy.body(routine: key))
            XCTAssertEqual(spec.deepLink.absoluteString, "stepbop://routine/r-\(key.rawValue)")
            XCTAssertEqual(ReminderPlan.routineId(from: spec.deepLink), "r-\(key.rawValue)")
        }
        let bath = ReminderPlan.spec(for: ReminderInput(routineId: "x", key: .bath, kidName: "Theo", time: "18:30", weekdays: [7, 1, 9]))
        XCTAssertEqual(bath.hour, 18)
        XCTAssertEqual(bath.minute, 30)
        XCTAssertEqual(bath.weekdays, [1, 7])
    }

    func testPendingCapIsNine() {
        let inputs = (0..<14).map { ReminderInput(routineId: "r\($0)", key: .bath, kidName: "Rory", time: String(format: "%02d:00", $0 + 6)) }
        let specs = ReminderPlan.specs(for: inputs)
        XCTAssertEqual(specs.count, 9)
        XCTAssertEqual(specs.first?.routineId, "r0")
    }

    func testDeepLinkParsing() {
        XCTAssertNil(ReminderPlan.routineId(from: URL(string: "https://stepbop.com/routine/abc")!))
        XCTAssertNil(ReminderPlan.routineId(from: URL(string: "stepbop://other/abc")!))
        XCTAssertEqual(ReminderPlan.routineId(from: URL(string: "stepbop://routine/abc")!), "abc")
    }
}

final class NameCatalogTests: XCTestCase {
    func testBundledListHas200Names() {
        XCTAssertEqual(NameCatalog.bundled.folded.count, 200)
    }

    func testFold() {
        XCTAssertEqual(NameCatalog.fold("Zoë"), "zoe")
        XCTAssertEqual(NameCatalog.fold("  Théo "), "theo")
        XCTAssertEqual(NameCatalog.fold("Mary-Jane"), "maryjane")
        XCTAssertEqual(NameCatalog.fold("O'Neil"), "oneil")
        XCTAssertEqual(NameCatalog.fold("José"), "jose")
        XCTAssertEqual(NameCatalog.fold("123"), "")
    }

    func testLookup() {
        let c = NameCatalog.bundled
        XCTAssertTrue(c.contains("Theo"))
        XCTAssertTrue(c.contains("THEO"))
        XCTAssertTrue(c.contains("Sophia"))
        XCTAssertFalse(c.contains("Rory"))
        XCTAssertFalse(c.contains("Pippy"))
        XCTAssertFalse(c.contains(""))
    }

    func testExpectedSong() {
        let c = NameCatalog.bundled
        XCTAssertEqual(c.expectedSong(name: "Theo", routine: .bath), .nameSong(name: "Theo"))
        XCTAssertEqual(c.expectedSong(name: "Rory", routine: .bath), .nameFreeNotInCatalog(name: "Rory"))
        XCTAssertEqual(c.expectedSong(name: "Theo", routine: .wake), .nameFreeRoutine)
        XCTAssertEqual(c.expectedSong(name: "Theo", routine: .shoes), .nameFreeRoutine)
    }

    func testHonestCopy() {
        XCTAssertEqual(Copy.songLabel(for: .nameSong(name: "Theo")).title, "Theo's song")
        XCTAssertEqual(Copy.songLabel(for: .nameSong(name: "Theo")).line, "This one sings Theo's name.")
        XCTAssertEqual(Copy.songLabel(for: .nameFreeNotInCatalog(name: "Pippy")).line,
                       "Stepbop has name songs for 200 common names. This song doesn't sing Pippy's name.")
        XCTAssertEqual(Copy.songLabel(for: .nameFreeRoutine).title, "A song for this step")
        XCTAssertNil(Copy.songLabel(for: .nameFreeRoutine).line)
    }
}

final class AudioPickerTests: XCTestCase {
    let file = URL(fileURLWithPath: "/tmp/cache/abc.mp3")

    func testNeverPicksANamedTakeUnlessCatalogTrue() {
        for routine in RoutineKey.allCases {
            for catalog in [nil, false, true] as [Bool?] {
                for cached in [nil, file] as [URL?] {
                    for release in [true, false] {
                        let generated = GeneratedSong(routineId: "r", songId: "s", title: "t", catalog: catalog)
                        let choice = AudioPicker.pick(routine: routine, generated: generated, cachedNameSongFile: cached, isRelease: release)
                        if case .nameSong = choice {
                            XCTAssertEqual(catalog, true, "\(routine) picked a named take without catalog: true")
                            XCTAssertTrue(routine.hasNameSongs)
                        }
                    }
                }
            }
            let none = AudioPicker.pick(routine: routine, generated: nil, cachedNameSongFile: file, isRelease: true)
            if case .nameSong = none { XCTFail("named take with no generate result") }
        }
    }

    func testCatalogHitPlaysNameSong() {
        let g = GeneratedSong(routineId: "r", songId: "s", title: "Theo's bath song", catalog: true)
        XCTAssertEqual(AudioPicker.pick(routine: .bath, generated: g, cachedNameSongFile: file, isRelease: true), .nameSong(file))
        XCTAssertEqual(AudioPicker.pick(routine: .bath, generated: g, cachedNameSongFile: nil, isRelease: true), .bundledNameFree("namefree-bath"))
    }

    func testMissingSongIsStubInDevAndUnavailableInRelease() {
        // Hands has no approved song: its candidate is behind a flag that is off.
        XCTAssertEqual(AudioPicker.pick(routine: .hands, generated: nil, cachedNameSongFile: nil, isRelease: false), .devSilentStub)
        XCTAssertEqual(AudioPicker.pick(routine: .hands, generated: nil, cachedNameSongFile: nil, isRelease: true), .unavailable)
        XCTAssertEqual(AudioPicker.pick(routine: .cleanup, generated: nil, cachedNameSongFile: nil, isRelease: true), .unavailable)
    }

    func testDeliveredNameFreeSongs() {
        for key in [RoutineKey.teeth, .dressed, .shoes] {
            XCTAssertEqual(AudioPicker.pick(routine: key, generated: nil, cachedNameSongFile: nil, isRelease: true), .bundledNameFree("namefree-\(key.rawValue)"))
        }
    }

    func testAudioEndpointOnlyForCatalogOrCached() {
        XCTAssertFalse(AudioPicker.mayRequestAudio(generated: nil))
        XCTAssertFalse(AudioPicker.mayRequestAudio(generated: GeneratedSong(routineId: "r", songId: "s", title: "t", catalog: nil)))
        XCTAssertFalse(AudioPicker.mayRequestAudio(generated: GeneratedSong(routineId: "r", songId: "s", title: "t", catalog: false)))
        XCTAssertTrue(AudioPicker.mayRequestAudio(generated: GeneratedSong(routineId: "r", songId: "s", title: "t", catalog: true)))
        XCTAssertTrue(AudioPicker.mayRequestAudio(generated: GeneratedSong(routineId: "r", songId: "s", title: "t", catalog: false), serverCached: true))
    }

    func testSongKindIsHonest() {
        XCTAssertEqual(AudioPicker.songKind(choice: .nameSong(file), routine: .bath, childName: "Theo"), .nameSong(name: "Theo"))
        XCTAssertEqual(AudioPicker.songKind(choice: .bundledNameFree("namefree-bath"), routine: .bath, childName: "Theo"), .nameFreeNotInCatalog(name: "Theo"))
        XCTAssertEqual(AudioPicker.songKind(choice: .bundledNameFree("namefree-wake"), routine: .wake, childName: "Theo"), .nameFreeRoutine)
        XCTAssertEqual(AudioPicker.songKind(choice: .bundledNameFree("namefree-bath"), routine: .bath, childName: nil), .nameFreeSignedOut)
    }
}

final class TodayRulesTests: XCTestCase {
    let routines = [
        TodayRoutine(id: "bed", key: .bedtime, time: "19:30"),
        TodayRoutine(id: "wake", key: .wake, time: "07:00"),
        TodayRoutine(id: "bath", key: .bath, time: "18:30"),
    ]

    func testSortedByTime() {
        let rows = TodayRules.rows(routines: routines, nowMinutes: 9 * 60, doneIds: [])
        XCTAssertEqual(rows.map(\.id), ["wake", "bath", "bed"])
    }

    func testAt624PMBathIsNow() {
        let rows = TodayRules.rows(routines: routines, nowMinutes: 18 * 60 + 24, doneIds: [])
        XCTAssertEqual(rows.map(\.status), [.tomorrow, .now, .upcoming])
        XCTAssertEqual(rows.filter(\.expanded).map(\.id), ["bath"])
        XCTAssertEqual(rows[0].statusLabel, "Tomorrow")
        XCTAssertEqual(rows[2].statusLabel, "7:30 PM")
    }

    func testAt9AMBathIsNext() {
        let rows = TodayRules.rows(routines: routines, nowMinutes: 9 * 60, doneIds: [])
        XCTAssertEqual(rows.map(\.status), [.tomorrow, .next, .upcoming])
        XCTAssertEqual(TodayRules.openRow(rows)?.id, "bath")
    }

    func testNowWindowIs15BeforeTo60After() {
        let bath = TodayRoutine(id: "bath", key: .bath, time: "18:30")
        func status(_ m: Int) -> TodayStatus { TodayRules.rows(routines: [bath], nowMinutes: m, doneIds: [])[0].status }
        XCTAssertEqual(status(18 * 60 + 14), .next)
        XCTAssertEqual(status(18 * 60 + 15), .now)
        XCTAssertEqual(status(19 * 60 + 30), .now)
        XCTAssertEqual(status(19 * 60 + 31), .notStarted)
    }

    func testOnlyOneOpenRow() {
        let close = [TodayRoutine(id: "a", key: .teeth, time: "19:15"), TodayRoutine(id: "b", key: .bedtime, time: "19:30")]
        let rows = TodayRules.rows(routines: close, nowMinutes: 19 * 60 + 20, doneIds: [])
        XCTAssertEqual(rows.filter(\.expanded).count, 1)
        XCTAssertEqual(rows.map(\.status), [.now, .upcoming])
    }

    func testDoneRowAndNextMovesOn() {
        let rows = TodayRules.rows(routines: routines, nowMinutes: 18 * 60 + 40, doneIds: ["bath"])
        XCTAssertEqual(rows.map(\.status), [.tomorrow, .done, .next])
        XCTAssertEqual(rows[1].statusLabel, "Bath is done.")
    }

    func testDisabledRoutinesAreHidden() {
        let rows = TodayRules.rows(routines: [TodayRoutine(id: "x", key: .bath, time: "18:30", enabled: false)], nowMinutes: 600, doneIds: [])
        XCTAssertTrue(rows.isEmpty)
    }

    func testNightLookAfter6PM() {
        XCTAssertFalse(TodayRules.isNight(nowMinutes: 17 * 60 + 59))
        XCTAssertTrue(TodayRules.isNight(nowMinutes: 18 * 60))
        XCTAssertTrue(TodayRules.isNight(nowMinutes: 2 * 60))
        XCTAssertFalse(TodayRules.isNight(nowMinutes: 7 * 60))
    }

    func testFormatTime() {
        XCTAssertEqual(TodayRules.formatTime("18:30"), "6:30 PM")
        XCTAssertEqual(TodayRules.formatTime("07:00"), "7:00 AM")
        XCTAssertEqual(TodayRules.formatTime("00:05"), "12:05 AM")
        XCTAssertEqual(TodayRules.formatTime("12:00"), "12:00 PM")
    }
}

final class HummiMotionTests: XCTestCase {
    func testEndCardIsStillAfterOneSecond() {
        for night in [false, true] {
            for reduced in [false, true] {
                XCTAssertEqual(HummiMotion.endCardPose(elapsed: 1.0, night: night, reducedMotion: reduced), .rest)
                XCTAssertEqual(HummiMotion.endCardPose(elapsed: 3.0, night: night, reducedMotion: reduced), .rest)
                let late = HummiMotion.endCardPose(elapsed: 0.95, night: night, reducedMotion: reduced)
                XCTAssertEqual(late.sparkleOpacity, 0, accuracy: 0.001)
                XCTAssertEqual(late.dy, 0, accuracy: 0.001)
            }
        }
    }

    func testEndCardHopsOnceToFourteenPoints() {
        let peak = HummiMotion.endCardPose(elapsed: 0.22, night: false, reducedMotion: false)
        XCTAssertEqual(peak.dy, -14, accuracy: 0.5)
        XCTAssertEqual(peak.bodyRotation, -6, accuracy: 0.5)
        let nightPeak = HummiMotion.endCardPose(elapsed: 0.22, night: true, reducedMotion: false)
        XCTAssertEqual(nightPeak.dy, -10, accuracy: 0.5)
        let sparkle = HummiMotion.endCardPose(elapsed: 0.6, night: false, reducedMotion: false)
        XCTAssertEqual(sparkle.sparkleOpacity, 1, accuracy: 0.01)
        XCTAssertEqual(HummiMotion.endCardPose(elapsed: 0.22, night: false, reducedMotion: true).dy, 0)
    }

    func testBathBobsUpOnTheBeat() {
        let beat = 60.0 / 96
        let onBeat = HummiMotion.songPose(routine: .bath, time: beat * 4, night: false, reducedMotion: false)
        XCTAssertEqual(onBeat.dy, -6, accuracy: 0.01)
        let wing = HummiMotion.songPose(routine: .bath, time: beat * 5, night: false, reducedMotion: false)
        XCTAssertEqual(wing.wingRotation, 10, accuracy: 0.01)
        let between = HummiMotion.songPose(routine: .bath, time: beat * 4.78, night: false, reducedMotion: false)
        XCTAssertEqual(between.dy, 0, accuracy: 0.01)
    }

    func testReducedMotionIsOnlyASmallBreathe() {
        for t in stride(from: 0.0, to: 5, by: 0.13) {
            let p = HummiMotion.songPose(routine: .shoes, time: t, night: false, reducedMotion: true)
            XCTAssertEqual(p.wingRotation, 0)
            XCTAssertEqual(p.dx, 0)
            XCTAssertLessThanOrEqual(abs(p.dy), 2.0001)
        }
        XCTAssertEqual(HummiMotion.songPose(routine: .bedtime, time: 1.3, night: true, reducedMotion: true), .rest)
    }

    func testBedtimeAtNightIsHalved() {
        let beat = 60.0 / 72
        let p = HummiMotion.songPose(routine: .bedtime, time: beat * 8, night: true, reducedMotion: false)
        XCTAssertEqual(p.dy, -1.5, accuracy: 0.01)
    }
}

final class AppConfigTests: XCTestCase {
    func testStagingIsAccepted() {
        let c = AppConfig(dictionary: ["SupabaseURL": "https://jbutvdiykqtsavygmfeb.supabase.co", "SupabaseAnonKey": "k"])
        XCTAssertEqual(c.supabaseURL?.host, "jbutvdiykqtsavygmfeb.supabase.co")
        XCTAssertEqual(c.songAPIBaseURL?.absoluteString, "https://jbutvdiykqtsavygmfeb.supabase.co/functions/v1/stepbop-api")
        XCTAssertTrue(c.hasBackend)
    }

    func testProductionProjectsAreRefused() {
        for ref in AppConfig.forbiddenProjectRefs {
            let c = AppConfig(dictionary: ["SupabaseURL": "https://\(ref).supabase.co", "SupabaseAnonKey": "k"])
            XCTAssertNil(c.supabaseURL)
            XCTAssertFalse(c.hasBackend)
        }
    }

    func testOnlyAppleRevenueCatKeys() {
        XCTAssertNil(AppConfig(dictionary: ["RevenueCatAPIKey": "test_abc"]).revenueCatAPIKey)
        XCTAssertNil(AppConfig(dictionary: ["RevenueCatAPIKey": "sk_abc"]).revenueCatAPIKey)
        XCTAssertNotNil(AppConfig(dictionary: ["RevenueCatAPIKey": "appl_abc"]).revenueCatAPIKey)
        XCTAssertFalse(AppConfig.empty.hasPurchases)
    }

    func testHTTPURLsAreRefused() {
        XCTAssertNil(AppConfig(dictionary: ["PrivacyURL": "http://example.com/privacy"]).privacyURL)
    }
}
