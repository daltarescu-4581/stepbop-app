import CryptoKit
import Foundation

public enum SongCacheError: Error, Equatable {
    case notHTTPS
    case tooLarge
    case offline
}

/// Name songs downloaded once and kept on the phone. HTTPS only, SHA-256 file names,
/// 25 MB per file, 250 MB in all, oldest evicted first.
public actor SongCache {
    public static let maxFileBytes = 25 * 1024 * 1024
    public static let maxTotalBytes = 250 * 1024 * 1024

    public let directory: URL
    let maxFile: Int
    let maxTotal: Int
    let fetch: @Sendable (URL) async throws -> Data

    public init(directory: URL,
                maxFileBytes: Int = SongCache.maxFileBytes,
                maxTotalBytes: Int = SongCache.maxTotalBytes,
                fetch: @escaping @Sendable (URL) async throws -> Data) {
        self.directory = directory
        self.maxFile = maxFileBytes
        self.maxTotal = maxTotalBytes
        self.fetch = fetch
    }

    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("songs", isDirectory: true)
    }

    /// File key: SHA-256 of a stable identity (e.g. "song:<songId>"), never the signed URL.
    public static func fileName(for identity: String) -> String {
        SHA256.hash(data: Data(identity.utf8)).map { String(format: "%02x", $0) }.joined() + ".mp3"
    }

    public func cachedFile(for identity: String) -> URL? {
        let url = directory.appendingPathComponent(Self.fileName(for: identity))
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        // Touch so eviction keeps recently played songs.
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
        return url
    }

    public func store(_ data: Data, for identity: String) throws -> URL {
        guard data.count <= maxFile else { throw SongCacheError.tooLarge }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(Self.fileName(for: identity))
        try data.write(to: url, options: .atomic)
        try evict(keeping: url)
        return url
    }

    /// Returns the cached file, or downloads it over HTTPS.
    public func file(for identity: String, from remote: URL) async throws -> URL {
        if let hit = cachedFile(for: identity) { return hit }
        guard remote.scheme?.lowercased() == "https" else { throw SongCacheError.notHTTPS }
        let data = try await fetch(remote)
        return try store(data, for: identity)
    }

    public func totalBytes() -> Int {
        entries().reduce(0) { $0 + $1.size }
    }

    public func removeAll() {
        try? FileManager.default.removeItem(at: directory)
    }

    struct Entry { let url: URL; let size: Int; let date: Date }

    func entries() -> [Entry] {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys)) ?? []
        return urls.compactMap { url in
            let v = try? url.resourceValues(forKeys: Set(keys))
            return Entry(url: url, size: v?.fileSize ?? 0, date: v?.contentModificationDate ?? .distantPast)
        }
    }

    func evict(keeping: URL) throws {
        var all = entries().sorted { $0.date < $1.date }
        var total = all.reduce(0) { $0 + $1.size }
        while total > maxTotal, let oldest = all.first {
            all.removeFirst()
            if oldest.url.standardizedFileURL == keeping.standardizedFileURL { continue }
            try? FileManager.default.removeItem(at: oldest.url)
            total -= oldest.size
        }
    }
}
