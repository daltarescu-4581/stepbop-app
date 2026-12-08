import Foundation
import StepbopCore

/// The family on this phone, as JSON in Application Support. Never holds keys or passwords.
struct LocalStore {
    let url: URL

    static let standard: LocalStore = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Stepbop", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return LocalStore(url: base.appendingPathComponent("family.json"))
    }()

    func load() -> FamilyState {
        guard let data = try? Data(contentsOf: url),
              let state = try? Self.decoder.decode(FamilyState.self, from: data) else { return FamilyState() }
        return state
    }

    func save(_ state: FamilyState) {
        guard let data = try? Self.encoder.encode(state) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func clear() {
        try? FileManager.default.removeItem(at: url)
    }

    /// Default date strategy (full precision): the free routine is the earliest added, to the sub-second.
    static let encoder = JSONEncoder()
    static let decoder = JSONDecoder()
}
