import Foundation

/// Every parent-facing sentence lives here so the copy rules can be tested in one place.
/// Rules (brief §4.10): never say or imply a song changes a child's behavior; no "!", no counts,
/// no "missed / late / overdue / streak / again"; Hummi never speaks or sings and is never "Bo";
/// prices only on the paywall and only from StoreKit.
public enum Copy {
    public static let appName = "Stepbop"
    public static let tagline = "Reminders for you. A song for them."
    /// The same promise, set on two lines for the landing headline.
    public static let taglineTwoLines = "Reminders for you.\nA song for them."
    public static let setUpRoutine = "Set up a routine"
    public static let tapTheReminder = "Tap the reminder to hear it."
    public static let notificationNow = "now"

    // Player
    public static let songForThisStep = "A song for this step."
    public static let songEndsStepDone = "The song ends. The step is done."
    public static let songEndsStepDoneTwoLines = "The song ends.\nThe step is done."
    public static let play = "Play"
    public static let pause = "Pause"
    public static let close = "Close"
    public static let playOnceMore = "Play it once more"
    public static let gettingReady = "Getting the song ready."
    public static let songNotOnPhone = "This song isn't on this phone yet. Connect to the internet to get it."
    public static let devStubNote = "Developer build: silent stand-in. The real song hasn't been delivered yet."

    // Coming in later milestones (kept here so the rules are checked from day one).
    public static let setupComingNext = "Setup comes next."
    public static let remindersCanArriveClosed = "On the iPhone app, this reminder can arrive even if Stepbop is closed."
    public static let tryReminderIn10 = "Try a reminder in 10 seconds"

    public static func routineSongReady(_ routine: RoutineKey) -> String {
        "The \(routine.noun) song is ready when you are."
    }

    public static func routineIsDone(_ routine: RoutineKey) -> String {
        "\(routine.label) is done."
    }

    /// Song title and line shown with the player (spec "Names and honest copy").
    public static func songLabel(for kind: SongKind) -> (title: String, line: String?) {
        switch kind {
        case .nameSong(let name):
            return ("\(name)'s song", "This one sings \(name)'s name.")
        case .nameFreeNotInCatalog(let name):
            return ("A song for this step", "Stepbop has name songs for 200 common names. This song doesn't sing \(name)'s name.")
        case .nameFreeRoutine, .nameFreeSignedOut:
            return ("A song for this step", nil)
        }
    }

    // Consent, verbatim (brief §6). Used from M2.
    public enum Consent {
        public static let title = "A parent says yes first."
        public static let forTheGrownUp = "This question is for you, the grown-up. Stepbop does not ask your child to agree."
        public static let elevenLabs = "Your child's first name is sent to ElevenLabs, a third-party AI audio provider, to generate the song audio, and that name is cached."
        public static let privacyPolicy = "Privacy policy"
        public static let adult = "I am 18 or older"
        public static let guardian = "I am this child's parent or guardian."
        public static let agree = "I agree"
        public static let hint = "Tick both boxes above to continue."
        public static let version = "2026-11-25"
    }

    public static let deleteAccountSubscriptionNote = "Deleting your account does not cancel your App Store subscription. Manage that in Settings on your iPhone."
}

/// What kind of song is about to play, for the honest title and line.
public enum SongKind: Equatable, Sendable {
    case nameSong(name: String)
    case nameFreeNotInCatalog(name: String)
    case nameFreeRoutine
    case nameFreeSignedOut
}

public enum ReminderCopy {
    /// `Time for {Name}'s {routine}`; signed out (no name yet) reads `Time for {routine}`.
    public static func title(name: String?, routine: RoutineKey) -> String {
        if let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return "Time for \(name)'s \(routine.noun)"
        }
        return "Time for \(routine.noun)"
    }

    /// `The {routine} song is ready when you are.`
    public static func body(routine: RoutineKey) -> String {
        Copy.routineSongReady(routine)
    }
}
