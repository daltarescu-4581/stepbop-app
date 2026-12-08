# M5: Save (sign-in), song API, name or honest fallback, delete account (Dec 8, 2026)

**Screens:** `01-save.png`, `02-code.png`, `03-password.png` (reviewer path), `04-today-saved.png`, `05-theo-song.png`, `06-honest-line.png` (Pippy, not on the list), `07-delete.png`.

**Important:** these were taken with the **Debug-only simulated backend** (`-StepbopFakeBackend YES`), because there is no `Secrets.plist` on this Mac yet. Each simulated screen carries a "SIMULATED BACKEND" badge. In `05-theo-song` the audio is the bundled name-free bath song standing in for the catalog file ("STAND-IN AUDIO"). Nothing here touched staging. The simulation is compiled out of Release builds.

## What works (in code, with tests where possible)
- **Save:** email, then a 6-digit code (`signInWithOTP(shouldCreateUser: true)` → `verifyOTP(type: .email)`). "Not now" is always there. A small **"Sign in with password"** link is the App Review path for the demo account; it's on the email and code screens. Errors are plain and honest.
- **When it appears:** after the first full song, once. If declined, it doesn't come back on its own; it stays in Settings.
- **After sign-in:** consent is upserted to `parents` with a 4-second cap (retried at later launches if it timed out). Children and routines are pushed (same kid and key = update; children and routines already on the account are adopted, up to four children). Stickers go up once per kid and routine (a duplicate is ignored). RevenueCat `logIn(<user id>)`. Reminders re-sync.
- **The name song:** the first Start of a bath, bedtime or teeth routine calls `POST /songs/generate` once per routine and name. If `catalog: true`, the app reads `songs.audio_path`, signs it from `song-audio` (6 hours), downloads it into the song cache (HTTPS only, SHA-256 names, 25 MB per file, 250 MB in all, oldest out first), and plays "Theo's song / This one sings Theo's name." It waits at most 3 seconds; after that the name-free song plays and the download carries on for next time.
- **Honest fallbacks:** API says not catalog → "Stepbop has name songs for 200 common names. This song doesn't sing Pippy's name." API says catalog but the file isn't on the phone (offline) → "This song isn't on this phone yet. Connect to the internet to get it." while the name-free song plays. Wake-up, dressed, shoes → "A song for this step." Signed out with a listed name → "After you save, this song can sing Theo's name."
- **Never renders:** `POST /songs/:id/audio` is refused in code unless `catalog: true` (or server-cached); tests check no request is even made.
- **Delete account** (Settings, behind the grown-up gate): explains what goes, shows "Deleting your account does not cancel your App Store subscription. Manage that in Settings on your iPhone.", requires typing DELETE, calls `POST /account/delete`, then RevenueCat `logOut`, cancels reminders, clears the song cache and the family on the phone.
- **Sign out** (Settings): local scope, clears the phone (family, reminders, cached songs).
- **No network signed out:** `testSignedOutLoopMakesNoNetworkCall` runs hear-it, consent, setup and a Start with no backend client, no RevenueCat configure, and zero URL-loading requests.

## What doesn't / not verified
- **Nothing has run against staging.** Real OTP email, the demo password sign-in, `generate`, storage signing, and delete are untested end to end until Dave adds `Secrets.plist`. Checks to run then are in `docs/BACKEND-ASKS.md`.
- Delete must be tested on a throwaway account Dave creates, never the demo account.
