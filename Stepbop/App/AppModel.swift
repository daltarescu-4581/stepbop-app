import Combine
import SwiftUI
import StepbopCore

/// The whole app: where we are, the family on this phone, and the one loop (reminder → tap → song → done).
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    enum Screen: Equatable {
        case splash, landing, player, consent, setup, evening, today
    }

    enum Sheet: Identifiable, Equatable {
        case save, paywall, addRoutine, editRoutine(String), gate, settings, deleteAccount
        var id: String {
            switch self {
            case .editRoutine(let r): "edit-\(r)"
            default: String(describing: self)
            }
        }
    }

    /// What the player is playing, for the honest title and line and for marking the step done.
    struct NowPlaying: Equatable {
        var routineId: String?
        var key: RoutineKey
        var kind: SongKind
        var preparing: Bool
    }

    @Published var screen: Screen = .splash
    @Published var sheet: Sheet?
    @Published var family: FamilyState {
        didSet { if family != oldValue { store.save(family) } }
    }
    @Published private(set) var nowMinutes: Int = TodayRules.minutes(of: Date())
    @Published private(set) var nowPlaying: NowPlaying?
    @Published var tryStatus: TryStatus = .idle
    @Published private(set) var lastEarnedSticker: String?

    enum TryStatus: Equatable { case idle, scheduled, denied }

    let player = SongPlayer()
    let reminders = ReminderScheduler()
    let purchases: PurchaseService
    let account: AccountService
    let launch = LaunchOptions.current
    let config: AppConfig
    private let store: LocalStore
    /// Where the player returns to.
    private var returnScreen: Screen = .landing
    private var clockTimer: Timer?
    private var bag: Set<AnyCancellable> = []
    private var startUpTask: Task<Void, Never>?
    /// The latest Start; an older one that finishes preparing later must not play.
    private var startToken = UUID()
    /// Name-song work that may outlive the 3-second wait. Cancelled when the phone is cleared.
    private var songTasks: [String: Task<(URL?, Bool?), Never>] = [:]
    private var pushTask: Task<Void, Never>?
    private var pushAgain = false

    private init() {
        config = AppConfig.load(from: Bundle.main.url(forResource: "Secrets", withExtension: "plist"))
        store = .standard
        #if DEBUG
        if LaunchOptions.current.resetStore { LocalStore.standard.clear() }
        FeatureFlags.current.handsCandidateSong = LaunchOptions.current.handsCandidate
        #endif
        family = store.load()
        purchases = PurchaseService(config: config, allowStoreKitWithoutKey: !BuildInfo.isRelease)
        account = AccountService(config: config, simulated: LaunchOptions.current.fakeBackend && !BuildInfo.isRelease)

        #if DEBUG
        launch.seed(into: &family)
        store.save(family)
        if launch.paid { purchases.debugSetPaid(true) }
        #endif

        if let screen = launch.screen { self.screen = screen }
        refreshClock()
        clockTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshClock() }
        }

        player.$state
            .removeDuplicates()
            .sink { [weak self] state in
                guard state == .finished else { return }
                Task { @MainActor in self?.songFinished() }
            }
            .store(in: &bag)
        // Re-render when purchases change (gating), and re-schedule reminders when the entitlement changes.
        purchases.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }.store(in: &bag)
        purchases.onEntitlementChange = { [weak self] in
            Task { await self?.syncReminders() }
        }
        purchases.onTouched = { [weak self] in
            self?.family.purchasesTouched = true
        }

        startUpTask = Task { await startUp() }
    }

    private func startUp() async {
        // Reminder status and scheduling run on their own. iOS can be slow to answer
        // notificationSettings() (seen on a fresh simulator: it never answered), and a reminder tap
        // waits for start-up, so nothing here may wait on the notification center.
        Task {
            await reminders.refreshStatus()
            await syncReminders()
        }
        if family.isSignedIn, account.isAvailable {
            account.connect()
            // Entitlement first (RevenueCat answers from its cache offline), so a tap on a paid routine
            // doesn't hit the paywall. The consent retry is network-only and never holds up a tap.
            await purchases.signedIn(userId: family.userId ?? "")
            Task { await uploadConsent() }
        } else if purchases.mode == .storeKit, !launch.paid {
            // Never hold up start-up (or a reminder tap waiting on it) on StoreKit: on a device or
            // simulator without a StoreKit configuration, currentEntitlements can take a long time.
            Task { await purchases.refresh() }
        } else if family.purchasesTouched {
            await purchases.resumeIfTouched()
        }
        #if DEBUG
        if launch.paid { purchases.debugSetPaid(true) }
        #endif
        if launch.screen == .player { hearIt(startAt: launch.seek ?? 0) }
        if let routine = launch.startRoutine, let r = family.routines.first(where: { $0.key == routine }) {
            await start(routineId: r.id, startAt: launch.seek ?? 0)
        }
        if let sheet = launch.sheet { self.sheet = sheet }
    }

    // MARK: Clock and look

    func refreshClock() {
        nowMinutes = launch.clockMinutes ?? TodayRules.minutes(of: Date())
    }

    /// Night look after 6 PM (and bedtime always, inside the player).
    var isNight: Bool { TodayRules.isNight(nowMinutes: nowMinutes) }
    var palette: Palette { isNight ? .night : .day }

    func palette(for routine: RoutineKey) -> Palette {
        (routine.alwaysNight || isNight) ? .night : .day
    }

    // MARK: Family helpers

    var firstKid: Kid? { family.kids.min { $0.order < $1.order } }

    var gate: GateRules { GateRules(paid: purchases.isPaid, purchasesAvailable: purchases.available) }

    func isUnlocked(_ routine: FamilyRoutine) -> Bool { gate.isUnlocked(routine, in: family) }

    var visibleRoutineKeys: [RoutineKey] {
        RoutineAvailability.visibleRoutines(isRelease: BuildInfo.isRelease, flags: .current) { name in
            Bundle.main.url(forResource: name, withExtension: "mp3") != nil
        }
    }

    var todayRows: [TodayRow] {
        let visible = Set(visibleRoutineKeys)
        let routines = family.todayRoutines().filter { visible.contains($0.key) }
        return TodayRules.rows(routines: routines, nowMinutes: nowMinutes, doneIds: family.doneIds(on: Date()))
    }

    // MARK: Navigation

    func finishSplash() {
        guard screen == .splash else { return }
        withAnimation(.easeInOut(duration: 0.35)) { screen = family.kids.isEmpty ? .landing : .today }
    }

    func go(_ next: Screen) {
        withAnimation(.easeOut(duration: 0.25)) { screen = next }
    }

    /// "Set up a routine": consent once, then the one-screen setup.
    func startSetup() {
        player.stop()
        nowPlaying = nil
        if !family.kids.isEmpty { go(.today); return }
        go(family.hasConsent ? .setup : .consent)
    }

    func agreeToConsent() {
        family.consent = ConsentRecord(at: Date())
        go(.setup)
    }

    func finishSetup(name: String, bathTime: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let kid = family.addKid(name: trimmed)
        family.upsertRoutine(kidId: kid.id, key: .bath, time: bathTime)
        go(.evening)
        Task { await syncReminders() }
    }

    /// A reminder tap (also from a cold launch): wait for launch to finish (entitlements), then play.
    func open(_ url: URL) {
        guard let routineId = ReminderPlan.routineId(from: url) else { return }
        Task {
            await startUpTask?.value
            if sheet != nil {
                sheet = nil
                try? await Task.sleep(for: .milliseconds(350))
            }
            if family.routine(routineId) != nil {
                await start(routineId: routineId)
            } else {
                hearIt()
            }
        }
    }

    /// Swaps sheets safely: SwiftUI drops a new sheet set while another one is still dismissing.
    func present(_ next: Sheet) {
        guard sheet != nil else {
            sheet = next
            return
        }
        sheet = nil
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            if self.sheet == nil { self.sheet = next }
        }
    }

    // MARK: Reminders

    func tryReminder() async {
        guard let kid = firstKid, let bath = family.routines.first(where: { $0.kidId == kid.id && $0.key == .bath }) ?? family.routines.first else { return }
        let spec = ReminderPlan.spec(for: ReminderInput(routineId: bath.id, key: bath.key, kidName: kid.name, time: bath.time))
        let ok = await reminders.scheduleTry(spec, seconds: launch.trySeconds ?? 10)
        tryStatus = ok ? .scheduled : .denied
        await syncReminders()
    }

    func syncReminders() async {
        let inputs = family.reminderInputs { [gate, family] r in gate.isUnlocked(r, in: family) }
            .filter { Set(visibleRoutineKeys).contains($0.key) }
        await reminders.sync(ReminderPlan.specs(for: inputs))
    }

    func setRemindersOn(_ on: Bool) async {
        family.remindersOn = on
        if on { await reminders.requestPermissionIfNeeded() }
        await syncReminders()
    }

    // MARK: Routines

    func addRoutine(_ key: RoutineKey, kidId: String) {
        guard gate.canAddRoutine(in: family) || family.routines.contains(where: { $0.kidId == kidId && $0.key == key }) else {
            present(.paywall)
            return
        }
        family.upsertRoutine(kidId: kidId, key: key, time: key.defaultTime)
        Task {
            await syncReminders()
            await pushFamily()
        }
    }

    func updateRoutine(_ id: String, time: String, enabled: Bool) {
        guard let r = family.routine(id) else { return }
        family.upsertRoutine(kidId: r.kidId, key: r.key, time: time, enabled: enabled)
        Task {
            await syncReminders()
            await pushFamily()
        }
    }

    func removeRoutine(_ id: String) {
        family.removeRoutine(id)
        Task { await syncReminders() }
    }

    /// Returns false when a paywall was shown instead.
    @discardableResult
    func addKid(name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !gate.atKidLimit(in: family) else { return false }
        guard gate.canAddKid(in: family) else {
            present(.paywall)
            return false
        }
        let kid = family.addKid(name: trimmed)
        family.upsertRoutine(kidId: kid.id, key: .bath, time: RoutineKey.bath.defaultTime)
        Task {
            await syncReminders()
            await pushFamily()
        }
        return true
    }

    // MARK: Playing

    /// Screen 1, "Hear it": the bundled name-free bath song, signed out, no network.
    func hearIt(startAt: TimeInterval = 0) {
        let routine = RoutineKey.bath
        let choice = AudioPicker.pick(routine: routine, generated: nil, cachedNameSongFile: nil, isRelease: BuildInfo.isRelease)
        returnScreen = family.kids.isEmpty ? .landing : .today
        nowPlaying = NowPlaying(routineId: nil, key: routine, kind: .nameFreeSignedOut, preparing: false)
        player.play(choice, routine: routine, title: routine.label, startAt: startAt)
        withAnimation(.easeOut(duration: 0.28)) { screen = .player }
    }

    /// Start a routine's song (Today's Start button or a reminder tap).
    func start(routineId: String, startAt: TimeInterval = 0) async {
        guard let routine = family.routine(routineId), let kid = family.kid(routine.kidId) else { return }
        guard isUnlocked(routine) else {
            present(.paywall)
            return
        }
        let token = UUID()
        startToken = token
        player.stop()
        returnScreen = family.kids.isEmpty ? .landing : (screen == .evening ? .evening : .today)
        let key = routine.key
        nowPlaying = NowPlaying(routineId: routineId, key: key, kind: .nameFreeRoutine, preparing: true)
        withAnimation(.easeOut(duration: 0.28)) { screen = .player }

        var nameFile: URL?
        var apiCatalog: Bool?
        if family.isSignedIn, key.hasNameSongs, account.songs != nil {
            (nameFile, apiCatalog) = await nameSong(for: routine, kid: kid)
        }
        let generated = family.songs[routineId]?.generated
        let choice = AudioPicker.pick(routine: key, generated: generated, cachedNameSongFile: nameFile, isRelease: BuildInfo.isRelease)
        let kind = SongKindRules.kind(choice: choice, routine: key, childName: kid.name, signedIn: family.isSignedIn, apiCatalog: apiCatalog)
        // Closed while preparing, or a newer Start took over.
        guard startToken == token, nowPlaying?.routineId == routineId, screen == .player else { return }
        nowPlaying = NowPlaying(routineId: routineId, key: key, kind: kind, preparing: false)
        player.play(choice, routine: key, title: Copy.songLabel(for: kind).title, startAt: startAt)
    }

    /// Generate once per routine and name; download catalog audio once. Waits at most 3 seconds, then the
    /// name-free song plays and the download carries on for next time.
    private func nameSong(for routine: FamilyRoutine, kid: Kid) async -> (URL?, Bool?) {
        guard let songs = account.songs else { return (nil, nil) }
        let folded = NameCatalog.fold(kid.name)
        let task: Task<(URL?, Bool?), Never>
        if let running = songTasks[routine.id] {
            task = running
        } else {
            task = Task { [weak self] in
                guard let self else { return (nil, nil) }
                defer { self.songTasks[routine.id] = nil }
                var record = self.family.songs[routine.id]
                if record?.nameFolded != folded { record = nil }
                if record == nil {
                    if self.family.routine(routine.id)?.remoteId == nil { await self.pushFamily() }
                    guard !Task.isCancelled, let remote = self.family.routine(routine.id)?.remoteId,
                          let generated = try? await songs.generate(routineRemoteIds: [remote]).first(where: { $0.routineId == remote })
                    else { return (nil, nil) }
                    // Signed out or deleted meanwhile: write nothing.
                    guard !Task.isCancelled, self.family.routine(routine.id) != nil else { return (nil, nil) }
                    record = SongRecord(routineId: routine.id, songId: generated.songId, title: generated.title,
                                        catalog: generated.catalog == true, nameFolded: folded)
                    self.family.songs[routine.id] = record
                }
                guard let record else { return (nil, nil) }
                guard record.catalog else { return (nil, false) }
                let file = try? await songs.nameSongFile(record.generated)
                return (Task.isCancelled ? nil : file, true)
            }
            songTasks[routine.id] = task
        }
        // Whichever comes first: the song, or three seconds.
        let raced: (URL?, Bool?)? = await withCheckedContinuation { continuation in
            let once = ResumeOnce(continuation)
            Task { once.resume(await task.value) }
            Task {
                try? await Task.sleep(for: .seconds(3))
                once.resume(nil)
            }
        }
        if let raced { return raced }
        return (nil, family.songs[routine.id]?.catalog)
    }

    func closePlayer() {
        player.stop()
        nowPlaying = nil
        lastEarnedSticker = nil
        go(family.kids.isEmpty ? .landing : (returnScreen == .landing ? .today : returnScreen))
    }

    func playOnceMore() {
        lastEarnedSticker = nil
        player.resume()
    }

    /// The song played to the end: the step is done. Then, once, Save; after Save, the paywall.
    private func songFinished() {
        if let id = nowPlaying?.routineId, family.routine(id) != nil {
            let earned = family.markDone(id, at: Date())
            if earned {
                lastEarnedSticker = id
                Task { await uploadStickers() }
            }
        }
        guard !family.kids.isEmpty else { return }
        let firstTime = !family.firstSongFinished
        family.firstSongFinished = true
        guard firstTime || (!family.paywallSeen && family.isSignedIn) else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(1400))
            guard self.screen == .player, self.sheet == nil else { return }
            if !self.family.isSignedIn, self.account.isAvailable, !self.family.saveDeclined {
                self.sheet = .save
            } else if self.shouldOfferPaywall, !self.family.saveDeclined,
                      self.family.isSignedIn || !self.account.isAvailable {
                // After Save; or right away when this build can't save at all.
                self.sheet = .paywall
            }
        }
    }

    var shouldOfferPaywall: Bool {
        purchases.available && !purchases.isPaid && !family.paywallSeen
    }

    // MARK: Save (sign-in)

    enum SaveResult: Equatable { case ok, failed(String) }

    func sendCode(email: String) async -> SaveResult {
        guard let backend = account.connect() else { return .failed(Copy.Save.notAvailable) }
        do {
            try await backend.sendCode(email: email)
            return .ok
        } catch {
            return .failed(Copy.Save.couldNotSend)
        }
    }

    func verify(email: String, code: String) async -> SaveResult {
        guard let backend = account.connect() else { return .failed(Copy.Save.notAvailable) }
        do {
            let userId = try await backend.verify(email: email, code: code)
            await didSignIn(userId: userId, email: email)
            return .ok
        } catch {
            return .failed(Copy.Save.codeWrong)
        }
    }

    /// The App Review path: the demo account is email and password.
    func signIn(email: String, password: String) async -> SaveResult {
        guard let backend = account.connect() else { return .failed(Copy.Save.notAvailable) }
        do {
            let userId = try await backend.signIn(email: email, password: password)
            await didSignIn(userId: userId, email: email)
            return .ok
        } catch {
            return .failed(Copy.Save.signInFailed)
        }
    }

    /// After saving: the paywall, once, if purchases are on and nothing is active yet.
    func saveSucceeded() {
        sheet = nil
        guard family.firstSongFinished, shouldOfferPaywall else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            if self.sheet == nil { self.sheet = .paywall }
        }
    }

    func declineSave() {
        family.saveDeclined = true
        sheet = nil
    }

    private func didSignIn(userId: String, email: String) async {
        family.userId = userId
        family.email = email
        family.saveDeclined = false
        await uploadConsent()
        await pushFamily()
        await uploadStickers()
        await purchases.signedIn(userId: userId)
        await reminders.requestPermissionIfNeeded()
        await syncReminders()
    }

    /// Consent goes up after sign-in, capped at 4 seconds so a slow network never blocks.
    private func uploadConsent() async {
        guard let consent = family.consent, !consent.uploaded, let userId = family.userId, let backend = account.backend else { return }
        let ok = (try? await withTimeout(seconds: 4) {
            try await backend.upsertConsent(consent, userId: userId)
            return true
        }) ?? false
        if ok { family.consent?.uploaded = true }
    }

    /// Children and routines up to the account (and adopt any already there).
    /// One push at a time; a request during a push runs once more after it.
    func pushFamily() async {
        if let running = pushTask {
            pushAgain = true
            await running.value
            return
        }
        let task = Task { @MainActor in
            repeat {
                self.pushAgain = false
                await self.pushFamilyOnce()
            } while self.pushAgain
        }
        pushTask = task
        await task.value
        pushTask = nil
    }

    private func pushFamilyOnce() async {
        guard let userId = family.userId, let backend = account.backend else { return }
        guard let synced = try? await backend.sync(family, userId: userId) else { return }
        var merged = family
        for kid in synced.kids {
            if let i = merged.kids.firstIndex(where: { $0.id == kid.id }) { merged.kids[i].remoteId = kid.remoteId } else { merged.kids.append(kid) }
        }
        for r in synced.routines {
            if let i = merged.routines.firstIndex(where: { $0.id == r.id }) { merged.routines[i].remoteId = r.remoteId } else { merged.routines.append(r) }
        }
        family = merged
    }

    private func uploadStickers() async {
        guard let userId = family.userId, let backend = account.backend else { return }
        for (routineId, _) in family.stickers where !family.stickersUploaded.contains(routineId) {
            guard let r = family.routine(routineId), let rr = r.remoteId, let kr = family.kid(r.kidId)?.remoteId else { continue }
            if (try? await backend.insertSticker(kidRemoteId: kr, routineRemoteId: rr, userId: userId)) != nil {
                family.stickersUploaded.append(routineId)
            }
        }
    }

    // MARK: Sign out and delete

    /// Clears this phone: family, reminders, cached songs. The account keeps everything.
    func signOut() async {
        await account.disconnect()
        await purchases.signedOut()
        await clearPhone()
    }

    func deleteAccount() async -> Bool {
        guard family.isSignedIn, let songs = account.songs else { return false }
        do {
            try await songs.deleteAccount()
        } catch {
            return false
        }
        await songs.clearCache()
        await account.disconnect()
        await purchases.signedOut()
        await clearPhone()
        return true
    }

    private func clearPhone() async {
        for task in songTasks.values { task.cancel() }
        songTasks = [:]
        reminders.cancelAll()
        await AccountService.cache.removeAll()
        player.stop()
        nowPlaying = nil
        family.reset()
        sheet = nil
        go(.landing)
    }

    // MARK: Purchases

    func paywallClosed() {
        family.paywallSeen = true
        sheet = nil
        Task { await syncReminders() }
    }
}

/// Resumes a continuation once, whichever caller comes first.
final class ResumeOnce<T>: @unchecked Sendable {
    private var continuation: CheckedContinuation<T, Never>?
    private let lock = NSLock()

    init(_ continuation: CheckedContinuation<T, Never>) {
        self.continuation = continuation
    }

    func resume(_ value: T) {
        lock.lock()
        let c = continuation
        continuation = nil
        lock.unlock()
        c?.resume(returning: value)
    }
}

enum BuildInfo {
    static var isRelease: Bool {
        #if DEBUG
        false
        #else
        true
        #endif
    }
}

/// Developer-only launch arguments for screenshots and tests. Ignored in release builds.
/// `-StepbopScreen landing|player|consent|setup|evening|today`, `-StepbopSeek 84`, `-StepbopClock 18:24`,
/// `-StepbopReduceMotion YES`, `-StepbopReset YES`, `-StepbopFamily Theo`, `-StepbopRoutines bath,bedtime`,
/// `-StepbopDone bath`, `-StepbopSheet save|paywall|addRoutine|settings|gate|deleteAccount`, `-StepbopFakeBackend YES`,
/// `-uiTestNotificationsAuthorized YES` (stub notification center, see UITestNotificationCenter), `-StepbopSignedIn YES`, `-StepbopPaid YES`, `-StepbopStart bath`, `-StepbopHandsCandidate YES`, `-StepbopTrySeconds 5`.
struct LaunchOptions {
    var screen: AppModel.Screen?
    var seek: TimeInterval?
    var clockMinutes: Int?
    var reduceMotion = false
    var endCardFreeze: TimeInterval?
    var resetStore = false
    var familyName: String?
    var extraKids: [String] = []
    var routines: [RoutineKey] = []
    var done: [RoutineKey] = []
    var sheet: AppModel.Sheet?
    var fakeBackend = false
    var signedIn = false
    var paid = false
    var startRoutine: RoutineKey?
    var handsCandidate = false
    var trySeconds: TimeInterval?
    var uiTestNotificationsAuthorized = false
    var setupName: String?
    var saveStep: String?

    static let current: LaunchOptions = {
        #if DEBUG
        let d = UserDefaults.standard
        var o = LaunchOptions()
        switch d.string(forKey: "StepbopScreen") {
        case "landing": o.screen = .landing
        case "player": o.screen = .player
        case "consent": o.screen = .consent
        case "setup": o.screen = .setup
        case "evening": o.screen = .evening
        case "today": o.screen = .today
        default: break
        }
        if d.object(forKey: "StepbopSeek") != nil { o.seek = d.double(forKey: "StepbopSeek") }
        if let clock = d.string(forKey: "StepbopClock") { o.clockMinutes = TodayRules.minutes(clock) }
        o.reduceMotion = d.bool(forKey: "StepbopReduceMotion")
        if d.object(forKey: "StepbopEndCardFreeze") != nil { o.endCardFreeze = d.double(forKey: "StepbopEndCardFreeze") }
        o.resetStore = d.bool(forKey: "StepbopReset")
        o.familyName = d.string(forKey: "StepbopFamily")
        o.extraKids = (d.string(forKey: "StepbopKids") ?? "").split(separator: ",").map(String.init)
        o.routines = (d.string(forKey: "StepbopRoutines") ?? "").split(separator: ",").compactMap { RoutineKey(rawValue: String($0)) }
        o.done = (d.string(forKey: "StepbopDone") ?? "").split(separator: ",").compactMap { RoutineKey(rawValue: String($0)) }
        switch d.string(forKey: "StepbopSheet") {
        case "save": o.sheet = .save
        case "paywall": o.sheet = .paywall
        case "addRoutine": o.sheet = .addRoutine
        case "settings": o.sheet = .settings
        case "gate": o.sheet = .gate
        case "deleteAccount": o.sheet = .deleteAccount
        default: break
        }
        o.fakeBackend = d.bool(forKey: "StepbopFakeBackend")
        o.signedIn = d.bool(forKey: "StepbopSignedIn")
        o.paid = d.bool(forKey: "StepbopPaid")
        o.startRoutine = d.string(forKey: "StepbopStart").flatMap(RoutineKey.init(rawValue:))
        o.handsCandidate = d.bool(forKey: "StepbopHandsCandidate")
        if d.object(forKey: "StepbopTrySeconds") != nil { o.trySeconds = d.double(forKey: "StepbopTrySeconds") }
        o.uiTestNotificationsAuthorized = d.bool(forKey: "uiTestNotificationsAuthorized")
        o.setupName = d.string(forKey: "StepbopSetupName")
        o.saveStep = d.string(forKey: "StepbopSaveStep")
        return o
        #else
        return LaunchOptions()
        #endif
    }()

    #if DEBUG
    /// Fake family for screenshots (Theo, Sophia, Rory, Pippy only).
    func seed(into family: inout FamilyState) {
        guard let name = familyName, family.kids.isEmpty else { return }
        if family.consent == nil { family.consent = ConsentRecord(at: Date()) }
        let kid = family.addKid(name: name)
        let keys = routines.isEmpty ? [.bath] : routines
        for (i, key) in keys.enumerated() {
            let r = FamilyRoutine(kidId: kid.id, key: key, time: key.defaultTime, addedAt: Date(timeIntervalSinceNow: Double(i - keys.count)))
            family.routines.append(r)
        }
        for extra in extraKids {
            let k = family.addKid(name: extra)
            family.upsertRoutine(kidId: k.id, key: .bath, time: RoutineKey.bath.defaultTime)
        }
        for key in done {
            if let r = family.routines.first(where: { $0.key == key }) { family.markDone(r.id, at: Date()) }
        }
        family.firstSongFinished = !done.isEmpty
        if signedIn {
            family.userId = "fake-user"
            family.email = "parent@example.com"
            family.consent?.uploaded = true
        }
    }
    #endif
}
