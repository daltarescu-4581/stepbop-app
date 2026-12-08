# Stepbop build notes

Kept current as the build goes. Newest milestone first.

## Status
- **M0 scaffold:** done Mon Dec 7, 2026, late evening ET.
- **M1 Hear it:** done, waiting for Dave's judgment. **Stopped here; M2 starts only when Dave says so.**

## Environment
- Xcode 27.2, iOS 27.2 simulator runtime, XcodeGen. Deployment target iOS 17.0, Swift language mode 5 (tools 5.9).
- Dedicated simulator **Stepbop-390x844** (iPhone 16e, 390x844 pt), UDID `9C2C41A8-108A-4D40-8534-A844EE1111C5`. I created it so I never touch a simulator another thread has booted.
- No remote, no push, no signing. `DEVELOPMENT_TEAM` empty; builds use `CODE_SIGNING_ALLOWED=NO`.
- Packages: `supabase-swift` 2.55+ (in StepbopCore, not called yet), RevenueCat `purchases-ios-spm` 5.100+ (linked, never configured yet). Both resolve and build with Xcode 27.2.

## Decisions I made (tell me if any are wrong)
- **Fonts:** the brand's own OFL Fraunces and Figtree, taken from the web app (`src/fonts/*.woff2`, latin subset) and turned into static TTFs with fontTools: `Fraunces-Semibold` (wght 600, SOFT 50, WONK 0, opsz 32) and Figtree Regular/Medium/SemiBold/Bold. Licenses bundled. Latin subset covers names like Zoë and José; the latin-ext set (e.g. Ł, Ő) is not included yet.
- **Hummi is drawn natively** from the brand SVG paths (`02-motion/frame-rest-*.svg`), so the wing and head can move per the motion spec. Day and dimmed-night colours come straight from the art; closed eyes only for bedtime at night.
- **Hummi moves on the beat of the actual audio:** the pose is computed from the player's current time and the routine tempo (bath 96, bedtime 72, others 108 bpm). Assumes the beat starts at 0:00 of each file; nobody has measured the files' real downbeat yet.
- **End card:** one hop and one sparkle in under 1 s, then still, per `hummi-motion-spec.md` (night: quieter moon-butter star; Reduce Motion: no hop, sparkle fade only).
- **Night look:** 6 PM to 5 AM, and bedtime always.
- **Launch screen:** `UILaunchScreen` (cream with Hummi, navy in dark mode), then a SwiftUI splash with the same Hummi in the same spot for 0.45 s, then the landing. No splash PNG beyond Hummi from the art.
- **App icon:** `07-icon` light, dark and tinted 1024 masters in one icon set.
- **Secrets:** `Stepbop/Config/Secrets.plist` (gitignored) is copied into the app by a build script only if it exists; `DemoEmail`/`DemoPassword` are always stripped from the bundled copy. `AppConfig` refuses the two production Supabase projects, non-HTTPS URLs, and any RevenueCat key that isn't `appl_`.
- **Undelivered songs** (teeth, dressed, shoes, cleanup): Debug builds play a generated 20 s silent stand-in; Release builds hide those routines (tested).
- **Words:** all parent-facing copy is in `StepbopCore/Copy.swift`. A test scans every string literal in the app and core for "!", missed/late/overdue/streak/again, counts, "Bo", "Mila", behavior claims, prices and monthly-song promises.

## Assets copied in (originals untouched)
- Audio: `public/name-free/{bath,bedtime,wake,hands}.mp3` from `sing-along-routines` `origin/release/pilot-1a` → `Stepbop/Resources/Audio/namefree-*.mp3` (bath 1:26, bedtime 1:24, wake 0:55, hands 0:58).
- Names: `stepbop-api/src/data/common-names.json` (100 boys + 100 girls) → `StepbopCore/Resources/common-names.json`.
- Art (`scripts/import-brand-assets.sh`): icon, wordmark header bars, Hummi-only for launch, Today props (day/night), stickers, state art. Not `04-hero`.

## Where things are
- Core logic: `StepbopCore/Sources/StepbopCore/` (Routine, Copy, NameCatalog, AudioPicker, TodayRules, ReminderPlan, HummiMotion, AppConfig).
- Views: `Stepbop/Views/` (LandingView with the lock-screen card, PlayerView with the end card, Hummi/HummiView).
- Audio: `Stepbop/Audio/SongPlayer.swift` (`.playback` session, interruption resume, headphones-out pause, lock-screen info and remote play/pause).

## Test coverage at M1 (51 tests; see docs/checkpoints/M7/TEST-REPORT.md for the current list)
Reminder copy equals what's scheduled; Today ordering and the 15/60 window; the audio picker never picks a named take unless `catalog: true`; the 200-name fold; the forbidden-words scan over every string; release hides routines without songs; config refuses production and test keys; Hummi end card stops by 1 s. Still to come with their features: no network call before sign-in (M5), cache caps (M5), paid only with `premium` (M6).

## Release candidate notes (M8, Dec 8)
- **Start-up never waits on iOS services.** Reminder status and scheduling, the consent retry, and the Debug StoreKit check run beside start-up, because a cold-launch reminder tap waits for start-up (`open(url)` awaits `startUpTask`). Only RevenueCat's `logIn` is awaited (cached answer), so paid routines don't hit the paywall on a tap. Seen on Dec 8: a fresh simulator never answered `notificationSettings()`.
- **Store screenshots:** `scripts/store-shots.sh <udid> <folder>` on the "Stepbop Store 6.9" and "Stepbop Store 6.5" simulators (Debug build, fake data, status bar fixed at 9:41).
- **Signing:** `DEVELOPMENT_TEAM: M8H6M4BRR5`, automatic. Dave archives and uploads (`docs/checkpoints/M8/TESTFLIGHT-READY.md`).
