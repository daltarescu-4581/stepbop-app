import Foundation
import StepbopCore

/// Name songs after sign-in: generate once per routine and name, then the catalog audio from storage.
protocol SongService: AnyObject {
    func generate(routineRemoteIds: [String]) async throws -> [GeneratedSong]
    /// A local file for a catalog song, downloading it once into the song cache.
    func nameSongFile(_ song: GeneratedSong) async throws -> URL
    func cachedNameSongFile(songId: String) async -> URL?
    func deleteAccount() async throws
    func clearCache() async
}

/// The account and the song API. Nothing here exists until a parent saves: signed out, Stepbop makes no
/// network calls at all (brief §4, "no signed-out network call").
@MainActor
final class AccountService {
    let config: AppConfig
    private(set) var backend: RemoteBackend?
    private(set) var songs: SongService?
    /// Developer builds: a simulated backend for screenshots without staging keys. Never in release.
    let simulated: Bool

    init(config: AppConfig, simulated: Bool) {
        self.config = config
        self.simulated = simulated
    }

    /// Saving works only with staging keys in Secrets.plist (or the developer simulation).
    var isAvailable: Bool { simulated || config.hasBackend }

    /// Creates the client on first use: when a parent taps "Send a code", or at launch when already signed in.
    @discardableResult
    func connect() -> RemoteBackend? {
        if let backend { return backend }
        #if DEBUG
        if simulated {
            let fake = FakeBackend()
            backend = fake
            songs = fake
            return fake
        }
        #endif
        guard let real = SupabaseBackend(config: config), let base = config.songAPIBaseURL, let key = config.supabaseAnonKey else { return nil }
        backend = real
        songs = LiveSongService(api: SongAPIClient(baseURL: base, anonKey: key), backend: real, cache: Self.cache)
        return real
    }

    func disconnect() async {
        await backend?.signOut()
    }

    static let cache = SongCache(directory: SongCache.defaultDirectory()) { url in
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw SongAPIError.badResponse((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return data
    }
}

final class LiveSongService: SongService {
    let api: SongAPIClient
    let backend: RemoteBackend
    let cache: SongCache

    init(api: SongAPIClient, backend: RemoteBackend, cache: SongCache) {
        self.api = api
        self.backend = backend
        self.cache = cache
    }

    static func identity(_ songId: String) -> String { "song:\(songId)" }

    func generate(routineRemoteIds: [String]) async throws -> [GeneratedSong] {
        try await api.generate(routineIds: routineRemoteIds, accessToken: backend.accessToken())
    }

    func cachedNameSongFile(songId: String) async -> URL? {
        await cache.cachedFile(for: Self.identity(songId))
    }

    func nameSongFile(_ song: GeneratedSong) async throws -> URL {
        // Catalog songs only. Anything else would mean rendering new audio.
        guard song.catalog == true else { throw SongAPIError.wouldRender }
        if let hit = await cache.cachedFile(for: Self.identity(song.songId)) { return hit }
        let remote: URL
        if let path = try await backend.songAudioPath(songId: song.songId) {
            remote = try await backend.signedAudioURL(path: path)
        } else {
            // Catalog songs are copied server side; this route is allowed because catalog is true.
            remote = try await api.audioURL(for: song, accessToken: backend.accessToken())
        }
        return try await cache.file(for: Self.identity(song.songId), from: remote)
    }

    func deleteAccount() async throws {
        try await api.deleteAccount(accessToken: backend.accessToken())
    }

    func clearCache() async {
        await cache.removeAll()
    }
}

#if DEBUG
/// Developer builds only (`-StepbopFakeBackend YES`): stands in for staging so the signed-in screens can be
/// photographed before Secrets.plist exists. No network. The code is always 123456. Catalog songs reuse the
/// bundled name-free file, so the audio is NOT a real name song; screenshots taken with it say "simulated".
final class FakeBackend: RemoteBackend, SongService, @unchecked Sendable {
    static let code = "123456"
    private var userId: String?

    func sendCode(email: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
    }

    func verify(email: String, code: String) async throws -> String {
        try await Task.sleep(for: .milliseconds(300))
        guard code == Self.code else { throw BackendError.noSession }
        let id = "fake-" + String(email.hashValue.magnitude % 100_000)
        userId = id
        return id
    }

    func signIn(email: String, password: String) async throws -> String {
        try await verify(email: email, code: Self.code)
    }

    func restoredUserId() -> String? { userId }
    func accessToken() async throws -> String { "fake-token" }
    func signOut() async { userId = nil }
    func upsertConsent(_ consent: ConsentRecord, userId: String) async throws {}

    func sync(_ state: FamilyState, userId: String) async throws -> FamilyState {
        var s = state
        for i in s.kids.indices where s.kids[i].remoteId == nil { s.kids[i].remoteId = "kid-" + s.kids[i].id }
        for i in s.routines.indices where s.routines[i].remoteId == nil { s.routines[i].remoteId = "routine-" + s.routines[i].id }
        return s
    }

    func insertSticker(kidRemoteId: String, routineRemoteId: String, userId: String) async throws {}
    func songAudioPath(songId: String) async throws -> String? { nil }
    func signedAudioURL(path: String) async throws -> URL { throw BackendError.notConfigured }
    func serverEntitlementActive(userId: String) async throws -> Bool { false }

    // SongService
    var names: [String: (key: RoutineKey, name: String)] = [:]

    func generate(routineRemoteIds: [String]) async throws -> [GeneratedSong] {
        let state = await MainActor.run { AppModel.shared.family }
        return routineRemoteIds.compactMap { remote in
            guard let r = state.routines.first(where: { $0.remoteId == remote }), let kid = state.kid(r.kidId) else { return nil }
            let catalog = r.key.hasNameSongs && NameCatalog.bundled.contains(kid.name)
            names["fake-song-" + remote] = (r.key, kid.name)
            return GeneratedSong(routineId: remote, songId: "fake-song-" + remote, title: "\(kid.name)'s song", catalog: catalog)
        }
    }

    func cachedNameSongFile(songId: String) async -> URL? { nil }

    func nameSongFile(_ song: GeneratedSong) async throws -> URL {
        guard song.catalog == true else { throw SongAPIError.wouldRender }
        let key = names[song.songId]?.key ?? .bath
        guard let res = key.bundledNameFreeResource,
              let url = Bundle.main.url(forResource: res, withExtension: "mp3") else { throw BackendError.notConfigured }
        return url
    }

    func deleteAccount() async throws {
        try await Task.sleep(for: .milliseconds(400))
        userId = nil
    }

    func clearCache() async {}
}
#endif
