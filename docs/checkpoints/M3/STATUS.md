# M3: Their evening and the 10-second reminder (Dec 8, 2026)

**Screens:** `evening.png`, `notification.png` (a real iOS notification on the home screen), and `song-after-tap.png` (tapping it played the song). All three come from the UI test `testTenSecondReminderArrivesAndTappingItPlaysTheSong`, which runs on the simulator through `xcodebuild test`. `full/permission.png` is the system permission prompt from the same run.

## What works
- **Theo's evening** shows the reminder as it will arrive (lock-screen card, name and time), Today underneath, "Try a reminder in 10 seconds", and the honest line "On the iPhone app, this reminder can arrive even if Stepbop is closed."
- Notification permission is asked only at that first Try (and at Save, or when Reminders are turned on in Settings). If it's denied, the screen says so and offers "Open Settings".
- The Try is a real `UNTimeIntervalNotificationTrigger`. The test leaves the app (Home), waits for the banner, and taps it. The app opens `stepbop://routine/<id>` and the bath song plays. Cold launch is handled too: the tap waits for launch to finish (entitlements), then plays.
- Routine reminders: weekly-repeating `UNCalendarNotificationTrigger` (every day when no weekdays are set), at most 9 pending. Title `Time for {Name}'s {routine}`, body `The {routine} song is ready when you are.` They use the same `ReminderPlan.spec` the core tests check. Re-syncs run one after another, so the last change wins, and again when the app comes back from iOS Settings.
- Reminders also show as banners while Stepbop is open.
- Signed out, the song is the bundled name-free one, with the line "After you save, this song can sing Theo's name." (Theo is on the list.)

## What doesn't (yet)
- The UI test sets `-StepbopTrySeconds 8` so it runs faster. The app itself uses 10 seconds.
- Lock-screen playback on a real iPhone is still untested. Dave runs it at M7.
