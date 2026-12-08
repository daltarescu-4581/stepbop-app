import Foundation
import Supabase

/// Everything the app asks of the backend once a parent saves. Signed out, none of this exists.
public protocol RemoteBackend: AnyObject, Sendable {
    func sendCode(email: String) async throws
    func verify(email: String, code: String) async throws -> String
    func signIn(email: String, password: String) async throws -> String
    func restoredUserId() -> String?
    func accessToken() async throws -> String
    func signOut() async
    func upsertConsent(_ consent: ConsentRecord, userId: String) async throws
    func sync(_ state: FamilyState, userId: String) async throws -> FamilyState
    func insertSticker(kidRemoteId: String, routineRemoteId: String, userId: String) async throws
    func songAudioPath(songId: String) async throws -> String?
    func signedAudioURL(path: String) async throws -> URL
    func serverEntitlementActive(userId: String) async throws -> Bool
}

public enum BackendError: Error, Equatable {
    case noSession
    case notConfigured
}

/// Staging Supabase (`jbutvdiykqtsavygmfeb`) through supabase-swift. The URL and anon key come from `Secrets.plist`.
public final class SupabaseBackend: RemoteBackend, @unchecked Sendable {
    let client: SupabaseClient

    public init?(config: AppConfig) {
        guard let url = config.supabaseURL, let key = config.supabaseAnonKey else { return nil }
        client = SupabaseClient(supabaseURL: url, supabaseKey: key)
    }

    // MARK: Auth

    public func sendCode(email: String) async throws {
        try await client.auth.signInWithOTP(email: email, shouldCreateUser: true)
    }

    public func verify(email: String, code: String) async throws -> String {
        try await client.auth.verifyOTP(email: email, token: code, type: .email)
        guard let id = client.auth.currentUser?.id else { throw BackendError.noSession }
        return id.uuidString.lowercased()
    }

    public func signIn(email: String, password: String) async throws -> String {
        let session = try await client.auth.signIn(email: email, password: password)
        return session.user.id.uuidString.lowercased()
    }

    public func restoredUserId() -> String? {
        client.auth.currentSession?.user.id.uuidString.lowercased()
    }

    public func accessToken() async throws -> String {
        try await client.auth.session.accessToken
    }

    /// This phone only. Another parent's phone stays signed in.
    public func signOut() async {
        try? await client.auth.signOut(scope: .local)
    }

    // MARK: Consent

    struct ParentRow: Encodable {
        let user_id: String
        let consent_at: String
        let consent_version: String
    }

    public func upsertConsent(_ consent: ConsentRecord, userId: String) async throws {
        let row = ParentRow(user_id: userId, consent_at: ISO8601DateFormatter().string(from: consent.at), consent_version: consent.version)
        try await client.from("parents").upsert(row, onConflict: "user_id").execute()
    }

    // MARK: Family

    struct KidRow: Codable { let id: String; let name: String }
    struct NewKid: Encodable { let name: String }
    struct RoutineRow: Codable {
        let id: String
        let kid_id: String
        let key: String
        let time: String
        let enabled: Bool
    }
    struct NewRoutine: Encodable {
        let kid_id: String
        let user_id: String
        let key: String
        let label: String
        let emoji: String
        let time: String
        let enabled: Bool
        let sort: Int
    }
    struct RoutineUpdate: Encodable {
        let time: String
        let enabled: Bool
        let label: String
        let emoji: String
    }

    /// Pushes this phone's children and routines, adopts any already on the account, and returns the state with
    /// remote ids filled in. Same kid and key means update.
    public func sync(_ state: FamilyState, userId: String) async throws -> FamilyState {
        var s = state
        var remoteKids: [KidRow] = try await client.from("kids").select("id,name").execute().value
        let remoteRoutines: [RoutineRow] = try await client.from("routines").select("id,kid_id,key,time,enabled").execute().value

        for i in s.kids.indices where s.kids[i].remoteId == nil {
            let folded = NameCatalog.fold(s.kids[i].name)
            let claimed = Set(s.kids.compactMap(\.remoteId))
            if let match = remoteKids.first(where: { NameCatalog.fold($0.name) == folded && !claimed.contains($0.id) }) {
                s.kids[i].remoteId = match.id
            } else {
                let row: KidRow = try await client.from("kids").insert(NewKid(name: s.kids[i].name)).select("id,name").single().execute().value
                s.kids[i].remoteId = row.id
                remoteKids.append(row)
            }
        }

        // Adopt children already on the account (a parent signing in on a new phone).
        for remote in remoteKids where !s.kids.contains(where: { $0.remoteId == remote.id }) && s.kids.count < FamilyState.maxKids {
            var kid = s.addKid(name: remote.name)
            kid.remoteId = remote.id
            if let i = s.kids.firstIndex(where: { $0.id == kid.id }) { s.kids[i] = kid }
        }

        for i in s.routines.indices {
            let r = s.routines[i]
            guard let kidRemote = s.kid(r.kidId)?.remoteId else { continue }
            let existing = remoteRoutines.first { $0.id == r.remoteId } ?? remoteRoutines.first { $0.kid_id == kidRemote && $0.key == r.key.rawValue }
            if let existing {
                try await client.from("routines")
                    .update(RoutineUpdate(time: r.time, enabled: r.enabled, label: r.key.label, emoji: r.key.emoji))
                    .eq("id", value: existing.id).execute()
                s.routines[i].remoteId = existing.id
            } else {
                let row: RoutineRow = try await client.from("routines")
                    .insert(NewRoutine(kid_id: kidRemote, user_id: userId, key: r.key.rawValue, label: r.key.label,
                                       emoji: r.key.emoji, time: r.time, enabled: r.enabled, sort: r.key.sort))
                    .select("id,kid_id,key,time,enabled").single().execute().value
                s.routines[i].remoteId = row.id
            }
        }

        // Adopt routines already on the account for adopted children.
        for remote in remoteRoutines where !s.routines.contains(where: { $0.remoteId == remote.id }) {
            guard let key = RoutineKey(rawValue: remote.key), RoutineKey.launchSet.contains(key),
                  let kid = s.kids.first(where: { $0.remoteId == remote.kid_id }),
                  !s.routines.contains(where: { $0.kidId == kid.id && $0.key == key }) else { continue }
            s.routines.append(FamilyRoutine(kidId: kid.id, key: key, time: String(remote.time.prefix(5)), enabled: remote.enabled, remoteId: remote.id))
        }
        return s
    }

    struct NewSticker: Encodable { let user_id: String; let kid_id: String; let routine_id: String }

    public func insertSticker(kidRemoteId: String, routineRemoteId: String, userId: String) async throws {
        do {
            try await client.from("stickers").insert(NewSticker(user_id: userId, kid_id: kidRemoteId, routine_id: routineRemoteId)).execute()
        } catch let error as PostgrestError where error.code == "23505" {
            // Already earned (unique kid + routine). Fine.
        }
    }

    // MARK: Songs

    struct SongPathRow: Decodable { let audio_path: String? }

    public func songAudioPath(songId: String) async throws -> String? {
        let rows: [SongPathRow] = try await client.from("songs").select("audio_path").eq("id", value: songId).limit(1).execute().value
        return rows.first?.audio_path
    }

    /// Storage bucket `song-audio`, signed for 6 hours.
    public func signedAudioURL(path: String) async throws -> URL {
        try await client.storage.from("song-audio").createSignedURL(path: path, expiresIn: 21600)
    }

    struct EntitlementRow: Decodable { let status: String; let expires_at: String? }

    /// The server row the RevenueCat webhook writes. Read only.
    public func serverEntitlementActive(userId: String) async throws -> Bool {
        let rows: [EntitlementRow] = try await client.from("entitlements").select("status,expires_at").execute().value
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return rows.contains { row in
            guard !["expired", "revoked", "refunded"].contains(row.status.lowercased()) else { return false }
            guard let e = row.expires_at else { return true }
            let date = iso.date(from: e) ?? ISO8601DateFormatter().date(from: e)
            return (date ?? .distantFuture) > Date()
        }
    }
}
