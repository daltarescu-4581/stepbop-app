import Foundation

/// The 200 names that have pre-made name songs (from `stepbop-api/src/data/common-names.json`).
/// Used offline to say which kind of song to expect. After sign-in the API's `catalog` flag wins.
public struct NameCatalog: Sendable {
    public let folded: Set<String>

    public init(names: [String]) {
        folded = Set(names.map(NameCatalog.fold).filter { !$0.isEmpty })
    }

    /// The bundled list.
    public static let bundled: NameCatalog = {
        guard let url = Bundle.module.url(forResource: "common-names", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data)
        else { return NameCatalog(names: []) }
        return NameCatalog(names: file.boys + file.girls)
    }()

    /// Same fold as the API's `foldName`: strip accents, lowercase, keep a to z only.
    public static func fold(_ name: String) -> String {
        let stripped = name.decomposedStringWithCanonicalMapping.unicodeScalars
            .filter { !CharacterSet.nonBaseCharacters.contains($0) }
        return String(String.UnicodeScalarView(stripped)).lowercased()
            .unicodeScalars.filter { ("a"..."z").contains($0) }
            .map(String.init).joined()
    }

    public func contains(_ name: String) -> Bool {
        let f = NameCatalog.fold(name)
        return !f.isEmpty && folded.contains(f)
    }

    /// What setup can promise, offline, for this name and routine.
    public func expectedSong(name: String, routine: RoutineKey) -> SongKind {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard routine.hasNameSongs else { return .nameFreeRoutine }
        guard !trimmed.isEmpty else { return .nameFreeSignedOut }
        return contains(trimmed) ? .nameSong(name: trimmed) : .nameFreeNotInCatalog(name: trimmed)
    }

    private struct File: Decodable {
        let boys: [String]
        let girls: [String]
    }
}
