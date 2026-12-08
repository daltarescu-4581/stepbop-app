# M2: Consent and one-screen setup (Dec 8, 2026)

**Screens (390x844, `full/` has the 3x captures):** `01-consent.png`, `02-setup-theo.png`, `03-setup-pippy.png`.

## What works
- "Set up a routine" (landing or the end card) opens **A parent says yes first.** with the brief's words verbatim: the grown-up line, the ElevenLabs line, "Privacy policy", the two checkboxes, "I agree" off until both are ticked, and the hint "Tick both boxes above to continue." Consent is saved on the phone the moment they agree (version `2026-11-25`); it goes to `parents` after sign-in (M5), capped at 4 seconds.
- **Set it up.** is one screen: first name and bath time (6:30 PM default). The card updates as they type: "Time for Theo's bath, 6:30 PM" / "The bath song is ready when you are."
- The quiet line under the name comes from the bundled 200-name list, offline. Theo (on the list): "Stepbop has a bath song that sings Theo's name. It plays after you save." Pippy (not on the list): "Stepbop has name songs for 200 common names. This bath song doesn't sing Pippy's name." No "coming soon".
- The family (children, routines, consent, done days, stickers) is saved as JSON in Application Support. Signed out, nothing leaves the phone.
- Tests: UI test `testConsentThenOneScreenSetupThenEvening` (boxes gate the button, one text field, live card text, name line). Unit test `testSetupMakesTheBathRoutineAtTheChosenTime`. The copy-rules scan now covers every new screen.

## What doesn't (yet)
- "Privacy policy" isn't a link until `PrivacyURL` is in `Secrets.plist`. It shows greyed out. Dave approves the hosted page.
- The setup screen has no grown-up hold gate in front of it. The old app had one before consent; the spec's first-30-seconds flow doesn't. The gate is in front of Settings (M7).

## Note on commits
The app layer for M2 to M7 (model, reminders, purchases, account service, all screens) was written in one pass and lands in this commit. Later milestone commits add their tests, screenshots, and fixes.
