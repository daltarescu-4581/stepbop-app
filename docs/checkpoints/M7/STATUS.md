# M7: Walkthrough, Settings, test report (Dec 8, 2026)

**Walkthrough** (390 × 844 in this folder, full resolution in `full/`), in the order a new parent sees it:

| # | Screen |
|---|---|
| 01 | Landing: "Reminders for you. A song for them." with the sample reminder |
| 02 | Hear it: the bath song plays, signed out, offline |
| 03 | End card: "The song ends. The step is done." |
| 04 | Consent: "A parent says yes first." Both boxes required |
| 05 | Setup: one screen, the child's name and the time, with a live reminder preview |
| 06 | Theo's evening (night look after 6 PM), "Try a reminder in 10 seconds" |
| 07 | The real notification on the Home Screen (from the UI test) |
| 08 | Tapping it plays the song, with the honest line about the name song after saving |
| 09 | End card after a real step: a sticker and "Back to today" |
| 10 | Save your family (email code, or sign in with password) |
| 11 | Paywall: prices from StoreKit, annual preselected, trial end date |
| 12 | Theo's day: done, Next, and later routines, plus "Add a routine" |
| 13 | Add a routine: the six launch routines with their usual times |
| 14 | Grown-up gate: hold for 2 seconds |
| 15 | Settings: reminders, children, subscription, Privacy and Terms, account |
| 16 | Delete account: type DELETE, with the subscription note |

Screens 10, 12, 15 and 16 were taken with the Debug simulated backend and say so on screen ("SIMULATED BACKEND"). They are not store screenshots.

## Settings (behind the grown-up gate)
- Opened from the gear on Today. The gate is a 2-second press-and-hold and stays open for 15 minutes.
- **Reminders:** one switch for all routine reminders. If iOS notifications are off, it links to iOS Settings.
- **Children:** names, plus Add (a second child opens the paywall when free).
- **Subscription:** state line, Restore Purchases, Manage subscription (Apple's sheet), See plans.
- **Privacy and Terms:** links become active once the URLs are in `Secrets.plist`.
- **Account:** Sign out (asks first) and Delete account (typed DELETE; deletes on the server, then clears the phone: reminders, cached songs, family).

## Tests
104 tests, 0 failures. See `TEST-REPORT.md`.

## Rough edges I know about
- The Privacy and Terms rows say "added before release" until the URLs exist.
- The "SIMULATED BACKEND" badge appears only in Debug builds without keys; Release has no simulated backend.
- Delete account has only been exercised against the simulated backend. Dave's throwaway staging account is needed for the real check.
