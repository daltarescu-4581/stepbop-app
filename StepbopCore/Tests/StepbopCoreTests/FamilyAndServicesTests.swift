import XCTest
@testable import StepbopCore

final class FamilyStateTests: XCTestCase {
    func testSameKidAndKeyMeansUpdate() {
        var s = FamilyState()
        let theo = s.addKid(name: " Theo ")
        XCTAssertEqual(theo.name, "Theo")
        let first = s.upsertRoutine(kidId: theo.id, key: .bath, time: "18:30")
        let second = s.upsertRoutine(kidId: theo.id, key: .bath, time: "18:00")
        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(s.routines.count, 1)
        XCTAssertEqual(s.routines[0].time, "18:00")
    }

    func testStickerOnceAndDoneByDay() {
        var s = FamilyState()
        let kid = s.addKid(name: "Sophia")
        let bath = s.upsertRoutine(kidId: kid.id, key: .bath, time: "18:30")
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertTrue(s.markDone(bath.id, at: day))
        XCTAssertFalse(s.markDone(bath.id, at: day.addingTimeInterval(86_400)), "one sticker per kid and routine")
        XCTAssertTrue(s.isDone(bath.id, on: day))
        XCTAssertFalse(s.isDone(bath.id, on: day.addingTimeInterval(2 * 86_400)))
    }

    func testDoneLogKeepsAboutAWeek() {
        var s = FamilyState()
        let kid = s.addKid(name: "Rory")
        let bath = s.upsertRoutine(kidId: kid.id, key: .bath, time: "18:30")
        for d in 0..<20 { s.markDone(bath.id, at: Date(timeIntervalSince1970: 1_800_000_000 + Double(d) * 86_400)) }
        XCTAssertLessThanOrEqual(s.doneLog.count, 8)
    }

    func testRenameClearsNameSongs() {
        var s = FamilyState()
        let kid = s.addKid(name: "Theo")
        let bath = s.upsertRoutine(kidId: kid.id, key: .bath, time: "18:30")
        s.songs[bath.id] = SongRecord(routineId: bath.id, songId: "s", title: "t", catalog: true, nameFolded: "theo")
        s.renameKid(kid.id, to: "Pippy")
        XCTAssertNil(s.songs[bath.id])
    }

    func testKidNamesOnTodayOnlyWithMoreThanOneChild() {
        var s = FamilyState()
        let a = s.addKid(name: "Theo")
        s.upsertRoutine(kidId: a.id, key: .bath, time: "18:30")
        XCTAssertNil(s.todayRoutines().first?.kidName)
        let b = s.addKid(name: "Sophia")
        s.upsertRoutine(kidId: b.id, key: .bath, time: "18:30")
        XCTAssertEqual(Set(s.todayRoutines().compactMap(\.kidName)), ["Theo", "Sophia"])
    }

    func testRemindersOffMeansNoneScheduled() {
        var s = FamilyState()
        let kid = s.addKid(name: "Theo")
        s.upsertRoutine(kidId: kid.id, key: .bath, time: "18:30")
        XCTAssertEqual(s.reminderInputs { _ in true }.count, 1)
        s.remindersOn = false
        XCTAssertTrue(s.reminderInputs { _ in true }.isEmpty)
    }

    func testCodableRoundTrip() throws {
        var s = FamilyState()
        let kid = s.addKid(name: "Theo")
        s.upsertRoutine(kidId: kid.id, key: .teeth, time: "19:15")
        s.consent = ConsentRecord(at: Date(timeIntervalSince1970: 1_800_000_000))
        // Default date strategy keeps sub-second order, which decides the free routine.
        let e = JSONEncoder()
        let d = JSONDecoder()
        XCTAssertEqual(try d.decode(FamilyState.self, from: e.encode(s)), s)
        XCTAssertEqual(s.consent?.version, "2026-11-25")
    }
}

final class GateRulesTests: XCTestCase {
    func family() -> (FamilyState, FamilyRoutine, FamilyRoutine) {
        var s = FamilyState()
        let kid = s.addKid(name: "Theo")
        let bath = FamilyRoutine(kidId: kid.id, key: .bath, time: "18:30", addedAt: Date(timeIntervalSince1970: 1))
        let teeth = FamilyRoutine(kidId: kid.id, key: .teeth, time: "19:15", addedAt: Date(timeIntervalSince1970: 2))
        s.routines = [teeth, bath]
        return (s, bath, teeth)
    }

    func testFreeIsTheFirstRoutineOnly() {
        let (s, bath, teeth) = family()
        let free = GateRules(paid: false, purchasesAvailable: true)
        XCTAssertTrue(free.isUnlocked(bath, in: s))
        XCTAssertFalse(free.isUnlocked(teeth, in: s))
        XCTAssertFalse(free.canAddRoutine(in: s))
        XCTAssertFalse(free.canAddKid(in: s))
        XCTAssertEqual(s.reminderInputs { free.isUnlocked($0, in: s) }.map(\.key), [.bath], "free = the first routine's reminder")
    }

    func testPaidUnlocksAllAndFourChildren() {
        var (s, bath, teeth) = family()
        let paid = GateRules(paid: true, purchasesAvailable: true)
        XCTAssertTrue(paid.isUnlocked(bath, in: s) && paid.isUnlocked(teeth, in: s))
        XCTAssertTrue(paid.canAddKid(in: s))
        for name in ["Sophia", "Rory", "Pippy"] { s.addKid(name: name) }
        XCTAssertFalse(paid.canAddKid(in: s))
        XCTAssertTrue(paid.atKidLimit(in: s))
    }

    func testNothingLockedWhenPurchasesAreOff() {
        let (s, _, teeth) = family()
        let off = GateRules(paid: false, purchasesAvailable: false)
        XCTAssertTrue(off.isUnlocked(teeth, in: s))
        XCTAssertTrue(off.canAddRoutine(in: s))
    }
}

final class PurchaseRulesTests: XCTestCase {
    func testPaidOnlyWithPremium() {
        XCTAssertTrue(PurchaseRules.isPaid(activeEntitlements: ["premium"]))
        XCTAssertFalse(PurchaseRules.isPaid(activeEntitlements: []))
        XCTAssertFalse(PurchaseRules.isPaid(activeEntitlements: ["pro", "stepbop_family_annual"]))
    }

    func testStoreKitProductsMapToPremium() {
        XCTAssertEqual(PurchaseRules.entitlements(fromActiveProductIDs: ["stepbop_family_annual"]), ["premium"])
        XCTAssertEqual(PurchaseRules.entitlements(fromActiveProductIDs: ["something_else"]), [])
    }

    func testIdentifiersOnRecord() {
        XCTAssertEqual(StoreIDs.monthly, "stepbop_family_monthly")
        XCTAssertEqual(StoreIDs.annual, "stepbop_family_annual")
        XCTAssertEqual(StoreIDs.entitlement, "premium")
        XCTAssertEqual(StoreIDs.offering, "default")
        XCTAssertEqual(Plan.allCases.first, .annual, "annual is preselected")
    }

    func testTrialLineCarriesTheEndDateAndThePriceGiven() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        let start = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 12))!
        let end = PaywallCopy.trialEndDate(from: start, calendar: cal)
        XCTAssertEqual(cal.component(.day, from: end), 15)
        let line = PaywallCopy.trialLine(price: "PRICE", plan: .annual, trialEnds: end, locale: Locale(identifier: "en_US"))
        XCTAssertTrue(line.contains("PRICE a year"))
        XCTAssertTrue(line.contains("December 15"))
        XCTAssertTrue(line.hasPrefix("Free for 7 days"))
    }

    func testPaywallPromisesNoNewSongsAMonth() {
        let all = ([PaywallCopy.headline, PaywallCopy.proof, PaywallCopy.renewal] + PaywallCopy.features).joined(separator: " ")
        XCTAssertNil(all.range(of: #"new songs?"#, options: [.regularExpression, .caseInsensitive]))
    }
}

final class SongKindRulesTests: XCTestCase {
    let file = URL(fileURLWithPath: "/tmp/x.mp3")

    func testSignedOutNameOnTheListSaysAfterYouSave() {
        let k = SongKindRules.kind(choice: .bundledNameFree("namefree-bath"), routine: .bath, childName: "Theo", signedIn: false, apiCatalog: nil)
        XCTAssertEqual(k, .nameFreeUntilSaved(name: "Theo"))
        XCTAssertEqual(Copy.songLabel(for: k).line, "After you save, this song can sing Theo's name.")
    }

    func testNameNotOnTheListIsHonest() {
        let k = SongKindRules.kind(choice: .bundledNameFree("namefree-bath"), routine: .bath, childName: "Pippy", signedIn: true, apiCatalog: false)
        XCTAssertEqual(Copy.songLabel(for: k).line, "Stepbop has name songs for 200 common names. This song doesn't sing Pippy's name.")
    }

    func testAPIWinsOverTheBundledList() {
        // The bundled list says Theo has a song; the API said no.
        XCTAssertEqual(SongKindRules.kind(choice: .bundledNameFree("namefree-bath"), routine: .bath, childName: "Theo", signedIn: true, apiCatalog: false),
                       .nameFreeNotInCatalog(name: "Theo"))
        XCTAssertEqual(SongKindRules.kind(choice: .bundledNameFree("namefree-bath"), routine: .bath, childName: "Theo", signedIn: true, apiCatalog: true),
                       .nameSongNotOnPhone)
    }

    func testNameSongAndNameFreeRoutines() {
        XCTAssertEqual(SongKindRules.kind(choice: .nameSong(file), routine: .bath, childName: "Theo", signedIn: true, apiCatalog: true), .nameSong(name: "Theo"))
        XCTAssertEqual(Copy.songLabel(for: .nameSong(name: "Theo")).title, "Theo's song")
        for key in [RoutineKey.wake, .dressed, .shoes] {
            let k = SongKindRules.kind(choice: .bundledNameFree("namefree-\(key.rawValue)"), routine: key, childName: "Theo", signedIn: true, apiCatalog: nil)
            XCTAssertEqual(k, .nameFreeRoutine)
            XCTAssertNil(Copy.songLabel(for: k).line)
        }
    }

    func testSetupLine() {
        XCTAssertNil(Copy.Setup.nameLine(name: "  "))
        XCTAssertEqual(Copy.Setup.cardTitle(name: "Theo", time: "6:30 PM"), "Time for Theo's bath, 6:30 PM")
        XCTAssertTrue(Copy.Setup.nameLine(name: "Theo")!.contains("sings Theo's name"))
        XCTAssertTrue(Copy.Setup.nameLine(name: "Pippy")!.contains("doesn't sing Pippy's name"))
    }
}

final class SongCacheTests: XCTestCase {
    var dir: URL!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("songcache-\(UUID().uuidString)")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: dir)
    }

    func testCapsAreTheBriefs() {
        XCTAssertEqual(SongCache.maxFileBytes, 25 * 1024 * 1024)
        XCTAssertEqual(SongCache.maxTotalBytes, 250 * 1024 * 1024)
    }

    func testHTTPSOnly() async {
        let cache = SongCache(directory: dir) { _ in Data([1]) }
        do {
            _ = try await cache.file(for: "song:a", from: URL(string: "http://example.com/a.mp3")!)
            XCTFail("http must be refused")
        } catch {
            XCTAssertEqual(error as? SongCacheError, .notHTTPS)
        }
    }

    func testSHA256FileNamesNeverTheURL() {
        let name = SongCache.fileName(for: "song:abc")
        XCTAssertEqual(name.count, 64 + 4)
        XCTAssertTrue(name.hasSuffix(".mp3"))
        XCTAssertFalse(name.contains("abc"))
    }

    func testTooLargeIsRefused() async {
        let cache = SongCache(directory: dir, maxFileBytes: 10, maxTotalBytes: 100) { _ in Data(count: 11) }
        do {
            _ = try await cache.file(for: "song:big", from: URL(string: "https://example.com/big.mp3")!)
            XCTFail("over the per-file cap")
        } catch {
            XCTAssertEqual(error as? SongCacheError, .tooLarge)
        }
    }

    func testOldestEvictedFirstAndDownloadsOnce() async throws {
        actor Counter { var n = 0; func bump() { n += 1 } }
        let counter = Counter()
        let cache = SongCache(directory: dir, maxFileBytes: 40, maxTotalBytes: 100) { _ in
            await counter.bump()
            return Data(count: 40)
        }
        let url = URL(string: "https://example.com/s.mp3")!
        let a = try await cache.file(for: "song:a", from: url)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -100)], ofItemAtPath: a.path)
        let b = try await cache.file(for: "song:b", from: url)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -50)], ofItemAtPath: b.path)
        _ = try await cache.file(for: "song:b", from: url) // hit, no download
        let downloadsSoFar = await counter.n
        XCTAssertEqual(downloadsSoFar, 2)
        _ = try await cache.file(for: "song:c", from: url) // 120 > 100: evict a
        let left = await cache.cachedFile(for: "song:a")
        XCTAssertNil(left)
        let total = await cache.totalBytes()
        XCTAssertLessThanOrEqual(total, 100)
    }
}

final class SongAPITests: XCTestCase {
    final class Recorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var body = Data(#"{"ok":true,"songs":[{"routineId":"r1","songId":"s1","title":"Theo's song","catalog":true}]}"#.utf8)
        func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
            requests.append(request)
            return (body, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
    }

    let base = URL(string: "https://jbutvdiykqtsavygmfeb.supabase.co/functions/v1/stepbop-api")!

    func testNoRequestWithoutASignedInToken() async {
        let t = Recorder()
        let api = SongAPIClient(baseURL: base, anonKey: "anon", transport: t)
        do { _ = try await api.generate(routineIds: ["r1"], accessToken: ""); XCTFail() } catch {
            XCTAssertEqual(error as? SongAPIError, .notSignedIn)
        }
        do { try await api.deleteAccount(accessToken: ""); XCTFail() } catch {}
        XCTAssertTrue(t.requests.isEmpty, "signed out, nothing goes on the network")
    }

    func testAudioIsRefusedUnlessCatalog() async {
        let t = Recorder()
        let api = SongAPIClient(baseURL: base, anonKey: "anon", transport: t)
        for catalog in [nil, false] as [Bool?] {
            do {
                _ = try await api.audioURL(for: GeneratedSong(routineId: "r", songId: "s", title: "t", catalog: catalog), accessToken: "tok")
                XCTFail("would render")
            } catch {
                XCTAssertEqual(error as? SongAPIError, .wouldRender)
            }
        }
        XCTAssertTrue(t.requests.isEmpty, "no request that could spend money")
    }

    func testGenerateSendsBearerAndApikey() async throws {
        let t = Recorder()
        let api = SongAPIClient(baseURL: base, anonKey: "anon", transport: t)
        let songs = try await api.generate(routineIds: ["r1"], accessToken: "tok")
        XCTAssertEqual(songs.first?.catalog, true)
        let r = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(r.url?.path, "/functions/v1/stepbop-api/songs/generate")
        XCTAssertEqual(r.httpMethod, "POST")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Authorization"), "Bearer tok")
        XCTAssertEqual(r.value(forHTTPHeaderField: "apikey"), "anon")
    }

    func testDeleteAccountRoute() async throws {
        let t = Recorder()
        t.body = Data(#"{"ok":true}"#.utf8)
        try await SongAPIClient(baseURL: base, anonKey: "anon", transport: t).deleteAccount(accessToken: "tok")
        XCTAssertEqual(t.requests.first?.url?.path, "/functions/v1/stepbop-api/account/delete")
    }

    func testTimeoutGivesUp() async {
        let start = Date()
        let result = try? await withTimeout(seconds: 0.2) { () async throws -> Bool in
            try await Task.sleep(nanoseconds: 5_000_000_000)
            return true
        }
        XCTAssertNil(result)
        XCTAssertLessThan(Date().timeIntervalSince(start), 2)
    }
}
