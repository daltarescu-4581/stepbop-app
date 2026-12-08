import Foundation

public struct Kid: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var remoteId: String?
    public let order: Int

    public init(id: String = UUID().uuidString.lowercased(), name: String, remoteId: String? = nil, order: Int) {
        self.id = id
        self.name = name
        self.remoteId = remoteId
        self.order = order
    }
}

public struct FamilyRoutine: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let kidId: String
    public let key: RoutineKey
    /// 24h "HH:MM"
    public var time: String
    public var enabled: Bool
    /// 1 to 7, Sunday first. Empty means every day.
    public var weekdays: [Int]
    public var remoteId: String?
    public let addedAt: Date

    public init(id: String = UUID().uuidString.lowercased(), kidId: String, key: RoutineKey, time: String,
                enabled: Bool = true, weekdays: [Int] = [], remoteId: String? = nil, addedAt: Date = Date()) {
        self.id = id
        self.kidId = kidId
        self.key = key
        self.time = time
        self.enabled = enabled
        self.weekdays = weekdays
        self.remoteId = remoteId
        self.addedAt = addedAt
    }
}

public struct ConsentRecord: Codable, Equatable, Sendable {
    public let at: Date
    public let version: String
    /// Upserted to `parents` after sign-in.
    public var uploaded: Bool

    public init(at: Date, version: String = Copy.Consent.version, uploaded: Bool = false) {
        self.at = at
        self.version = version
        self.uploaded = uploaded
    }
}

/// What `/songs/generate` said for one routine, remembered so it is called once per routine and name.
public struct SongRecord: Codable, Equatable, Sendable {
    public let routineId: String
    public let songId: String
    public let title: String
    public let catalog: Bool
    /// The folded name the song was made for. A rename makes it stale.
    public let nameFolded: String

    public init(routineId: String, songId: String, title: String, catalog: Bool, nameFolded: String) {
        self.routineId = routineId
        self.songId = songId
        self.title = title
        self.catalog = catalog
        self.nameFolded = nameFolded
    }

    public var generated: GeneratedSong { GeneratedSong(routineId: routineId, songId: songId, title: title, catalog: catalog) }
}

/// Everything the app keeps on the phone. Signed out, this is the whole family.
public struct FamilyState: Codable, Equatable, Sendable {
    public var kids: [Kid] = []
    public var routines: [FamilyRoutine] = []
    public var consent: ConsentRecord?
    public var remindersOn = true
    /// "yyyy-MM-dd" → routine ids finished that day (the song played to the end).
    public var doneLog: [String: [String]] = [:]
    /// routine id → when its sticker was earned (once per kid and routine).
    public var stickers: [String: Date] = [:]
    public var stickersUploaded: [String] = []
    /// local routine id → song generated for it.
    public var songs: [String: SongRecord] = [:]
    public var userId: String?
    public var email: String?
    public var firstSongFinished = false
    public var saveDeclined = false
    public var paywallSeen = false
    /// A purchase or restore happened on this phone, so purchases are checked at launch even when signed out.
    public var purchasesTouched = false

    public init() {}

    enum CodingKeys: String, CodingKey {
        case kids, routines, consent, remindersOn, doneLog, stickers, stickersUploaded, songs, userId, email
        case firstSongFinished, saveDeclined, paywallSeen, purchasesTouched
    }

    /// Tolerant: a field added in a later version never wipes a family saved by an earlier one.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kids = try c.decodeIfPresent([Kid].self, forKey: .kids) ?? []
        routines = try c.decodeIfPresent([FamilyRoutine].self, forKey: .routines) ?? []
        consent = try c.decodeIfPresent(ConsentRecord.self, forKey: .consent)
        remindersOn = try c.decodeIfPresent(Bool.self, forKey: .remindersOn) ?? true
        doneLog = try c.decodeIfPresent([String: [String]].self, forKey: .doneLog) ?? [:]
        stickers = try c.decodeIfPresent([String: Date].self, forKey: .stickers) ?? [:]
        stickersUploaded = try c.decodeIfPresent([String].self, forKey: .stickersUploaded) ?? []
        songs = try c.decodeIfPresent([String: SongRecord].self, forKey: .songs) ?? [:]
        userId = try c.decodeIfPresent(String.self, forKey: .userId)
        email = try c.decodeIfPresent(String.self, forKey: .email)
        firstSongFinished = try c.decodeIfPresent(Bool.self, forKey: .firstSongFinished) ?? false
        saveDeclined = try c.decodeIfPresent(Bool.self, forKey: .saveDeclined) ?? false
        paywallSeen = try c.decodeIfPresent(Bool.self, forKey: .paywallSeen) ?? false
        purchasesTouched = try c.decodeIfPresent(Bool.self, forKey: .purchasesTouched) ?? false
    }

    public static let maxKids = 4

    public var isSignedIn: Bool { userId != nil }
    public var hasConsent: Bool { consent != nil }

    public func kid(_ id: String) -> Kid? { kids.first { $0.id == id } }
    public func routine(_ id: String) -> FamilyRoutine? { routines.first { $0.id == id } }

    @discardableResult
    public mutating func addKid(name: String) -> Kid {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let kid = Kid(name: trimmed, order: (kids.map(\.order).max() ?? -1) + 1)
        kids.append(kid)
        return kid
    }

    public mutating func renameKid(_ id: String, to name: String) {
        guard let i = kids.firstIndex(where: { $0.id == id }) else { return }
        kids[i].name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // Name songs were made for the old name.
        for r in routines where r.kidId == id { songs[r.id] = nil }
    }

    /// Same kid and key means update (brief §6).
    @discardableResult
    public mutating func upsertRoutine(kidId: String, key: RoutineKey, time: String, enabled: Bool = true) -> FamilyRoutine {
        if let i = routines.firstIndex(where: { $0.kidId == kidId && $0.key == key }) {
            routines[i].time = time
            routines[i].enabled = enabled
            return routines[i]
        }
        let r = FamilyRoutine(kidId: kidId, key: key, time: time, enabled: enabled)
        routines.append(r)
        return r
    }

    public mutating func removeRoutine(_ id: String) {
        routines.removeAll { $0.id == id }
        songs[id] = nil
    }

    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public func isDone(_ routineId: String, on date: Date, calendar: Calendar = .current) -> Bool {
        doneLog[Self.dayKey(date, calendar: calendar)]?.contains(routineId) == true
    }

    public func doneIds(on date: Date, calendar: Calendar = .current) -> Set<String> {
        Set(doneLog[Self.dayKey(date, calendar: calendar)] ?? [])
    }

    /// The song played to the end. Returns true when this earned the routine's sticker (first time only).
    @discardableResult
    public mutating func markDone(_ routineId: String, at date: Date, calendar: Calendar = .current) -> Bool {
        let key = Self.dayKey(date, calendar: calendar)
        var ids = doneLog[key] ?? []
        if !ids.contains(routineId) { ids.append(routineId) }
        doneLog[key] = ids
        // Keep a week of history only.
        if doneLog.count > 8 {
            for old in doneLog.keys.sorted().dropLast(8) { doneLog[old] = nil }
        }
        guard stickers[routineId] == nil, routine(routineId) != nil else { return false }
        stickers[routineId] = date
        return true
    }

    /// Rows for Today, with kid names when there is more than one child.
    public func todayRoutines() -> [TodayRoutine] {
        let multi = kids.count > 1
        return routines.compactMap { r in
            guard let kid = kid(r.kidId) else { return nil }
            return TodayRoutine(id: r.id, key: r.key, time: r.time, enabled: r.enabled,
                                kidName: multi ? kid.name : nil, kidOrder: kid.order)
        }
    }

    /// Reminders to schedule: enabled routines the family can use.
    public func reminderInputs(unlocked: (FamilyRoutine) -> Bool) -> [ReminderInput] {
        guard remindersOn else { return [] }
        return routines.filter { $0.enabled && unlocked($0) }.compactMap { r in
            guard let kid = kid(r.kidId) else { return nil }
            return ReminderInput(routineId: r.id, key: r.key, kidName: kid.name, time: r.time, weekdays: r.weekdays)
        }
    }

    /// Clears everything on this phone (sign out, delete account).
    public mutating func reset() { self = FamilyState() }
}

/// Free = the first routine's song and reminder. Paid = all routines and up to 4 children (spec).
/// When purchases aren't available in this build, nothing is locked.
public struct GateRules: Equatable, Sendable {
    public let paid: Bool
    public let purchasesAvailable: Bool

    public init(paid: Bool, purchasesAvailable: Bool) {
        self.paid = paid
        self.purchasesAvailable = purchasesAvailable
    }

    var open: Bool { paid || !purchasesAvailable }

    /// The free routine: the first one added for the first child.
    public static func freeRoutineId(in state: FamilyState) -> String? {
        guard let firstKid = state.kids.min(by: { $0.order < $1.order }) else { return nil }
        return state.routines.filter { $0.kidId == firstKid.id }.min(by: { $0.addedAt < $1.addedAt })?.id
    }

    public func isUnlocked(_ routine: FamilyRoutine, in state: FamilyState) -> Bool {
        open || routine.id == Self.freeRoutineId(in: state)
    }

    public func canAddRoutine(in state: FamilyState) -> Bool {
        open || state.routines.isEmpty
    }

    public func canAddKid(in state: FamilyState) -> Bool {
        guard state.kids.count < FamilyState.maxKids else { return false }
        return open || state.kids.isEmpty
    }

    /// Hitting the kid limit is not a paywall moment; it's just the limit.
    public func atKidLimit(in state: FamilyState) -> Bool { state.kids.count >= FamilyState.maxKids }
}
