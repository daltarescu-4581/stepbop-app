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
        case .nameFreeUntilSaved(let name):
            return ("A song for this step", "After you save, this song can sing \(name)'s name.")
        case .nameSongNotOnPhone:
            return ("A song for this step", songNotOnPhone)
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

    // Setup (screen 3)
    public enum Setup {
        public static let title = "Set it up."
        public static let nameLabel = "Your child's first name"
        public static let namePlaceholder = "First name"
        public static let bathTimeLabel = "Bath time"
        public static let continueButton = "Continue"
        public static func cardTitle(name: String, time: String) -> String {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Time for bath, \(time)" : "Time for \(trimmed)'s bath, \(time)"
        }
        /// The quiet line under the name (spec "Set it up").
        public static func nameLine(name: String) -> String? {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            if NameCatalog.bundled.contains(trimmed) {
                return "Stepbop has a bath song that sings \(trimmed)'s name. It plays after you save."
            }
            return "Stepbop has name songs for 200 common names. This bath song doesn't sing \(trimmed)'s name."
        }
    }

    // Their evening (screen 4)
    public enum Evening {
        public static func title(name: String) -> String { "\(name)'s evening" }
        public static let asItArrives = "Here is the reminder as it will arrive."
        public static let scheduled = "Reminder on its way. Lock the phone or switch apps to see it arrive."
        public static let notificationsOff = "Notifications are off for Stepbop. Turn them on in Settings to get reminders."
        public static let openSettings = "Open Settings"
        public static let seeToday = "See today"
    }

    // Today (screen 8)
    public enum Today {
        public static func title(name: String?) -> String {
            guard let name, !name.isEmpty else { return "Today" }
            return "\(name)'s day"
        }
        public static let start = "Start"
        public static let addRoutine = "Add a routine"
        public static let backToToday = "Back to today"
        public static let settings = "Settings"
        public static let routinesTitle = "Add a routine"
        public static let routinesHint = "One tap adds it with its usual time. Change the time whenever you like."
        public static let added = "Added"
        public static let whichChild = "For"
        public static let editTime = "Time"
        public static let editOn = "Reminder"
        public static let remove = "Remove this routine"
        public static let done = "Done"
        public static let stickerEarned = "A sticker for this one."
        public static let locked = "Included with Stepbop Annual or Monthly"
    }

    // Save (screen 6)
    public enum Save {
        public static let title = "Save your family."
        public static let why = "An email keeps your child's routines, the name song, and your subscription together."
        public static let emailLabel = "Email"
        public static let sendCode = "Send a code"
        public static let codeTitle = "Check your email."
        public static func codeSent(to email: String) -> String { "We sent a 6-digit code to \(email)." }
        public static let codeLabel = "6-digit code"
        public static let verify = "Save"
        public static let notNow = "Not now"
        public static let withPassword = "Sign in with password"
        public static let passwordLabel = "Password"
        public static let signIn = "Sign in"
        public static let useCode = "Use a code instead"
        public static let sending = "One moment."
        public static let codeWrong = "That code didn't work. Check it and try one more time, or send a new code."
        public static let couldNotSend = "The code couldn't be sent. Check the email address and your connection."
        public static let signInFailed = "That email and password didn't work."
        public static let offline = "Saving needs the internet. Your family stays on this phone in the meantime."
        public static let saved = "Saved."
        public static let notAvailable = "Saving isn't set up in this build."
    }

    // Grown-up gate in front of Settings
    public enum Gate {
        public static let title = "For grown-ups"
        public static let hint = "Press and hold for 2 seconds."
        public static let hold = "Hold to open"
    }

    // Settings (screen 9)
    public enum Settings {
        public static let title = "Settings"
        public static let reminders = "Reminders"
        public static let remindersOn = "Routine reminders"
        public static let children = "Children"
        public static let addChild = "Add a child"
        public static let childName = "First name"
        public static let add = "Add"
        public static let subscription = "Subscription"
        public static let active = "Stepbop is active on this account."
        public static let free = "Free: the first routine's song and reminder."
        public static let seePlans = "See plans"
        public static let restore = "Restore Purchases"
        public static let manage = "Manage subscription"
        public static let account = "Account"
        public static func signedInAs(_ email: String) -> String { "Saved as \(email)" }
        public static let notSaved = "Your family is only on this phone."
        public static let save = "Save your family"
        public static let signOut = "Sign out"
        public static let signOutNote = "Signing out removes your family from this phone. It stays on your account."
        public static let deleteAccount = "Delete account"
        public static let legal = "Privacy and Terms"
        public static let privacy = "Privacy policy"
        public static let terms = "Terms of use"
        public static let legalPending = "The privacy policy and terms links are added before release."
        public static let close = "Close"
    }

    // Delete account
    public enum Delete {
        public static let title = "Delete your account?"
        public static let what = "This deletes your children, routines, songs and sign-in from Stepbop, and clears this phone."
        public static let typeToConfirm = "Type DELETE to confirm."
        public static let confirmWord = "DELETE"
        public static let button = "Delete account"
        public static let cancel = "Cancel"
        public static let working = "Deleting."
        public static let failed = "The account couldn't be deleted just now. Check your connection and try one more time."
        public static let deleted = "Your account is deleted."
    }

    public static let deleteAccountSubscriptionNote = "Deleting your account does not cancel your App Store subscription. Manage that in Settings on your iPhone."
}

/// What kind of song is about to play, for the honest title and line.
public enum SongKind: Equatable, Sendable {
    case nameSong(name: String)
    case nameFreeNotInCatalog(name: String)
    /// Signed out, the name is on the list: the name song comes after saving.
    case nameFreeUntilSaved(name: String)
    /// The API said there is a name song but it isn't on this phone (offline or slow), so the name-free one plays.
    case nameSongNotOnPhone
    case nameFreeRoutine
    case nameFreeSignedOut
}

/// Which honest line goes with what is actually playing.
public enum SongKindRules {
    public static func kind(
        choice: AudioChoice,
        routine: RoutineKey,
        childName: String?,
        signedIn: Bool,
        apiCatalog: Bool?
    ) -> SongKind {
        let name = childName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if case .nameSong = choice, !name.isEmpty { return .nameSong(name: name) }
        guard !name.isEmpty else { return .nameFreeSignedOut }
        guard routine.hasNameSongs else { return .nameFreeRoutine }
        if !signedIn {
            return NameCatalog.bundled.contains(name) ? .nameFreeUntilSaved(name: name) : .nameFreeNotInCatalog(name: name)
        }
        // Signed in: the API is the truth when it has answered; the bundled list stands in until then.
        let expectsNameSong = apiCatalog ?? NameCatalog.bundled.contains(name)
        return expectsNameSong ? .nameSongNotOnPhone : .nameFreeNotInCatalog(name: name)
    }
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
