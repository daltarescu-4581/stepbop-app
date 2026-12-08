import Foundation

public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionTransport: HTTPTransport {
    let session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw SongAPIError.badResponse(0) }
        return (data, http)
    }
}

public enum SongAPIError: Error, Equatable {
    case notSignedIn
    case notConfigured
    /// The audio endpoint would render new audio (ElevenLabs spend). Refused before any request.
    case wouldRender
    case badResponse(Int)
}

/// `stepbop-api` on Supabase Edge. Every route sends `Authorization: Bearer <access token>` and `apikey`.
/// Nothing here is called while signed out.
public struct SongAPIClient: Sendable {
    public let baseURL: URL
    let anonKey: String
    let transport: HTTPTransport

    public init(baseURL: URL, anonKey: String, transport: HTTPTransport = URLSessionTransport()) {
        self.baseURL = baseURL
        self.anonKey = anonKey
        self.transport = transport
    }

    func request(_ path: String, method: String, token: String?, body: Data? = nil, timeout: TimeInterval = 20) throws -> URLRequest {
        var r = URLRequest(url: baseURL.appendingPathComponent(path), timeoutInterval: timeout)
        r.httpMethod = method
        r.setValue(anonKey, forHTTPHeaderField: "apikey")
        if let token { r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            r.httpBody = body
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return r
    }

    static func requireToken(_ token: String) throws -> String {
        guard !token.isEmpty else { throw SongAPIError.notSignedIn }
        return token
    }

    public func health(accessToken: String) async throws -> Bool {
        let token = try Self.requireToken(accessToken)
        let (_, http) = try await transport.send(try request("health", method: "GET", token: token, timeout: 8))
        return (200..<300).contains(http.statusCode)
    }

    struct GenerateBody: Encodable { let routineIds: [String] }
    struct GenerateResponse: Decodable { let ok: Bool?; let songs: [GeneratedSong]? }

    /// `POST /songs/generate`. `catalog: true` means a pre-made name song (no spend).
    public func generate(routineIds: [String], accessToken: String) async throws -> [GeneratedSong] {
        let token = try Self.requireToken(accessToken)
        let body = try JSONEncoder().encode(GenerateBody(routineIds: routineIds))
        let (data, http) = try await transport.send(try request("songs/generate", method: "POST", token: token, body: body))
        guard (200..<300).contains(http.statusCode) else { throw SongAPIError.badResponse(http.statusCode) }
        return try JSONDecoder().decode(GenerateResponse.self, from: data).songs ?? []
    }

    struct AudioResponse: Decodable { let ok: Bool?; let url: URL?; let cached: Bool? }

    /// `POST /songs/:songId/audio`, only for catalog songs or audio the server already has. Anything else would
    /// render on ElevenLabs, so it is refused here before a request is made.
    public func audioURL(for song: GeneratedSong, serverCached: Bool = false, accessToken: String) async throws -> URL {
        let token = try Self.requireToken(accessToken)
        guard AudioPicker.mayRequestAudio(generated: song, serverCached: serverCached) else { throw SongAPIError.wouldRender }
        let (data, http) = try await transport.send(try request("songs/\(song.songId)/audio", method: "POST", token: token, body: Data("{}".utf8)))
        guard (200..<300).contains(http.statusCode) else { throw SongAPIError.badResponse(http.statusCode) }
        let decoded = try JSONDecoder().decode(AudioResponse.self, from: data)
        guard let url = decoded.url, decoded.cached == true else { throw SongAPIError.badResponse(http.statusCode) }
        return url
    }

    /// `POST /account/delete`: songs, routines, kids, stored audio, and the auth user.
    public func deleteAccount(accessToken: String) async throws {
        let token = try Self.requireToken(accessToken)
        let (_, http) = try await transport.send(try request("account/delete", method: "POST", token: token, body: Data("{}".utf8), timeout: 30))
        guard (200..<300).contains(http.statusCode) else { throw SongAPIError.badResponse(http.statusCode) }
    }
}

/// Runs `work`, giving up after `seconds` (consent upsert must never block on a slow network: 4 s cap).
public func withTimeout<T: Sendable>(seconds: Double, _ work: @escaping @Sendable () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await work() }
        group.addTask {
            try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            throw CancellationError()
        }
        let first = try await group.next()!
        group.cancelAll()
        return first
    }
}
