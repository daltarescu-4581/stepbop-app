import Foundation

/// Keys and URLs from the gitignored `Secrets.plist`. Never log these values.
public struct AppConfig: Equatable, Sendable {
    public let supabaseURL: URL?
    public let supabaseAnonKey: String?
    public let revenueCatAPIKey: String?
    public let privacyURL: URL?
    public let termsURL: URL?

    /// Only staging may be used while building (brief §4.1).
    public static let stagingProjectRef = "jbutvdiykqtsavygmfeb"
    /// Production projects the build must never talk to.
    public static let forbiddenProjectRefs: Set<String> = ["lsooxuonaopjcovgtujz", "rdxifzzkrdmbuavazyzy"]

    public static let empty = AppConfig(dictionary: [:])

    public init(dictionary: [String: Any]) {
        func string(_ key: String) -> String? {
            guard let value = (dictionary[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty else { return nil }
            return value
        }
        func https(_ key: String) -> URL? {
            guard let raw = string(key), let url = URL(string: raw), url.scheme == "https" else { return nil }
            return url
        }
        let supabase = https("SupabaseURL")
        if let host = supabase?.host, AppConfig.forbiddenProjectRefs.contains(where: { host.hasPrefix($0) }) {
            supabaseURL = nil
        } else {
            supabaseURL = supabase
        }
        supabaseAnonKey = string("SupabaseAnonKey")
        let rc = string("RevenueCatAPIKey")
        // Only the public Apple key may be used. A Test Store key (`test_`) must never ship.
        revenueCatAPIKey = (rc?.hasPrefix("appl_") == true) ? rc : nil
        privacyURL = https("PrivacyURL")
        termsURL = https("TermsURL")
    }

    public static func load(from url: URL?) -> AppConfig {
        guard let url,
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return .empty }
        return AppConfig(dictionary: plist)
    }

    public var hasBackend: Bool { supabaseURL != nil && supabaseAnonKey != nil }
    public var hasPurchases: Bool { revenueCatAPIKey != nil }

    /// The song API lives on the same project as an Edge Function.
    public var songAPIBaseURL: URL? {
        supabaseURL?.appendingPathComponent("functions/v1/stepbop-api")
    }
}
