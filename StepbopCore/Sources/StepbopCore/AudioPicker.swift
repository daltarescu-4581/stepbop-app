import Foundation

/// Result of `POST /songs/generate` for one routine.
public struct GeneratedSong: Codable, Equatable, Sendable {
    public let routineId: String
    public let songId: String
    public let title: String
    public let catalog: Bool?

    public init(routineId: String, songId: String, title: String, catalog: Bool?) {
        self.routineId = routineId
        self.songId = songId
        self.title = title
        self.catalog = catalog
    }
}

/// Where the audio for one play comes from.
public enum AudioChoice: Equatable, Sendable {
    /// A pre-made name song from the catalog (local file URL from the song cache).
    case nameSong(URL)
    /// A bundled name-free song (resource name, no extension).
    case bundledNameFree(String)
    /// Developer builds only: a silent stand-in for a song that hasn't been delivered.
    case devSilentStub
    /// Nothing we may play (release build, song not delivered).
    case unavailable
}

/// Picks audio without ever spending money: a named take is used only when the API said `catalog: true`.
public enum AudioPicker {
    /// May the app call `POST /songs/:songId/audio`? Only for catalog songs, or when the audio is already cached
    /// server side. Anything else would render on ElevenLabs.
    public static func mayRequestAudio(generated: GeneratedSong?, serverCached: Bool = false) -> Bool {
        guard generated != nil else { return false }
        return generated?.catalog == true || serverCached
    }

    public static func pick(
        routine: RoutineKey,
        generated: GeneratedSong?,
        cachedNameSongFile: URL?,
        isRelease: Bool
    ) -> AudioChoice {
        if routine.hasNameSongs, generated?.catalog == true, let file = cachedNameSongFile {
            return .nameSong(file)
        }
        if let resource = routine.bundledNameFreeResource {
            return .bundledNameFree(resource)
        }
        return isRelease ? .unavailable : .devSilentStub
    }

    /// The honest label for what actually plays.
    public static func songKind(choice: AudioChoice, routine: RoutineKey, childName: String?) -> SongKind {
        let name = childName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if case .nameSong = choice, !name.isEmpty { return .nameSong(name: name) }
        guard !name.isEmpty else { return .nameFreeSignedOut }
        return routine.hasNameSongs ? .nameFreeNotInCatalog(name: name) : .nameFreeRoutine
    }
}
