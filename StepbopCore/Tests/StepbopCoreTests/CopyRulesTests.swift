import XCTest
@testable import StepbopCore

/// The words rules (brief §4.10), checked over every string literal in the app and the core package,
/// plus every templated sentence for every routine.
final class CopyRulesTests: XCTestCase {
    static let forbidden: [(pattern: String, why: String, caseSensitive: Bool)] = [
        ("!", "no exclamation marks", true),
        (#"\bmissed\b"#, "no 'missed'", false),
        (#"\blate\b"#, "no 'late'", false),
        (#"\boverdue\b"#, "no 'overdue'", false),
        (#"\bstreaks?\b"#, "no streaks", false),
        (#"\bagain\b"#, "no 'again'", false),
        (#"\bin a row\b"#, "no counts", false),
        (#"\b\d+\s+(songs|routines|steps|days|stickers|times)\s+(done|finished|completed|earned)\b"#, "no counts", false),
        (#"\bBo\b"#, "Hummi is never Bo", true),
        (#"\bMila\b"#, "never Mila", true),
        (#"meltdown|tantrum|calm (them )?down|cooperat|behav|listen better|no more fights|obey"#, "never imply the song changes behavior", false),
        (#"Hummi (sings|says|speaks|talks)"#, "Hummi never speaks or sings", false),
        (#"\$\s?\d|\b\d+\.99\b"#, "no hard-coded prices", false),
        (#"new songs? (a|every|each) (month|week)"#, "no monthly song promise", false),
    ]

    static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // StepbopCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // StepbopCore
            .deletingLastPathComponent() // repo
    }

    /// String literals from Swift files, skipping full-line comments.
    static func literals(in source: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: #""((?:[^"\\\n]|\\.)*)""#)
        var out: [String] = []
        for line in source.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("//") { continue }
            let ns = line as NSString
            for m in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                out.append(ns.substring(with: m.range(at: 1)))
            }
        }
        return out
    }

    static func violations(in text: String) -> [String] {
        forbidden.compactMap { rule in
            let opts: NSRegularExpression.Options = rule.caseSensitive ? [] : [.caseInsensitive]
            let re = try! NSRegularExpression(pattern: rule.pattern, options: opts)
            let ns = text as NSString
            return re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) == nil ? nil : rule.why
        }
    }

    func testEveryStringLiteralInTheCodeFollowsTheRules() throws {
        let root = Self.repoRoot
        let dirs = ["Stepbop", "StepbopCore/Sources"].map { root.appendingPathComponent($0) }
        var checked = 0
        var problems: [String] = []
        for dir in dirs {
            guard let walker = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in walker where url.pathExtension == "swift" {
                let source = try String(contentsOf: url, encoding: .utf8)
                for literal in Self.literals(in: source) {
                    checked += 1
                    for why in Self.violations(in: literal) {
                        problems.append("\(url.lastPathComponent): \"\(literal)\" (\(why))")
                    }
                }
            }
        }
        XCTAssertGreaterThan(checked, 50, "the scan found too few strings; is the repo root right? \(root.path)")
        XCTAssertTrue(problems.isEmpty, problems.joined(separator: "\n"))
    }

    func testTemplatedSentencesFollowTheRules() {
        var sentences: [String] = [
            Copy.tagline, Copy.setUpRoutine, Copy.songForThisStep, Copy.songEndsStepDone, Copy.songNotOnPhone,
            Copy.remindersCanArriveClosed, Copy.tryReminderIn10, Copy.deleteAccountSubscriptionNote,
            Copy.Consent.title, Copy.Consent.forTheGrownUp, Copy.Consent.elevenLabs, Copy.Consent.adult,
            Copy.Consent.guardian, Copy.Consent.agree, Copy.Consent.hint,
        ]
        for key in RoutineKey.allCases {
            for name in ["Theo", "Sophia", "Rory", "Pippy", nil] as [String?] {
                sentences.append(ReminderCopy.title(name: name, routine: key))
            }
            sentences.append(ReminderCopy.body(routine: key))
            sentences.append(Copy.routineIsDone(key))
            sentences.append(key.label)
        }
        for kind in [SongKind.nameSong(name: "Theo"), .nameFreeNotInCatalog(name: "Pippy"), .nameFreeRoutine, .nameFreeSignedOut] {
            let label = Copy.songLabel(for: kind)
            sentences.append(label.title)
            if let line = label.line { sentences.append(line) }
        }
        for s in sentences {
            XCTAssertTrue(Self.violations(in: s).isEmpty, "\"\(s)\": \(Self.violations(in: s))")
        }
    }

    func testTheRulesCatchViolations() {
        XCTAssertFalse(Self.violations(in: "Great job!").isEmpty)
        XCTAssertFalse(Self.violations(in: "You missed bath").isEmpty)
        XCTAssertFalse(Self.violations(in: "3 days in a row").isEmpty)
        XCTAssertFalse(Self.violations(in: "Bo sings along").isEmpty)
        XCTAssertFalse(Self.violations(in: "No more meltdowns").isEmpty)
        XCTAssertFalse(Self.violations(in: "Only $7.99").isEmpty)
        XCTAssertFalse(Self.violations(in: "Try again").isEmpty)
        XCTAssertTrue(Self.violations(in: "Bath is done. See you later at bedtime.").isEmpty) // 'later' is fine, 'late' is not
        XCTAssertFalse(Self.violations(in: "Running late").isEmpty)
        XCTAssertTrue(Self.violations(in: "The bath song is ready when you are.").isEmpty)
    }
}
