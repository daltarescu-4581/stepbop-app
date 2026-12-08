# M8: Release candidate (Dec 8, 2026)

**Start with `TESTFLIGHT-READY.md`.** It has the exact Organizer steps and the remaining blockers.

## What's in this build
- **Version 1.0 (1)**, bundle `ai.zoraneon.humtime`, team `M8H6M4BRR5`, automatic signing (only `DEVELOPMENT_TEAM` changed in `project.yml`; no certificates or profiles touched), iPhone only.
- **`PrivacyInfo.xcprivacy`**: no tracking and no tracking domains. Collected data, all linked to the user and used only for app functionality: Email Address, Name (child's first name), User ID, Purchase History. Required-reason APIs: UserDefaults (CA92.1) and file timestamps (C617.1). A new test checks the manifest ships with no tracking.
- **Icon**: light, dark and tinted 1024 px variants.
- **Release archive**: `xcodebuild archive` succeeds with no errors. The archive has the privacy manifest and the six name-free songs. It doesn't have `Stepbop.storekit` or any secrets file.

## Store screenshots (fake data, no simulated-backend badges)
`store/6.9in/` (iPhone 17 Pro Max, 1320 × 2868) and `store/6.5in/` (iPhone 14 Plus, 1284 × 2778):
1. Landing: "Reminders for you. A song for them."
2. Theo's evening with the bath reminder
3. The bath song playing
4. "The song ends. The step is done." with a sticker
5. Theo's day: bath done, teeth now, bedtime next
6. Morning: wake-up done, getting dressed now, shoes next

To retake them: `scripts/store-shots.sh <simulator-udid> <folder>` (Debug build installed). There's no paywall shot, because prices belong only on the paywall and only from StoreKit.

## Fix found while taking the store shots
On a fresh simulator, iOS never answered `notificationSettings()`, and start-up waited on it. A cold-launch reminder tap waits for start-up, so the song wouldn't have started. Now reminder status and scheduling run alongside start-up instead of before it. The consent retry no longer holds up a tap either, and the Debug StoreKit check runs in the background. Entitlements still load before a tap is handled, because RevenueCat answers from its cache, so a paid parent never sees the paywall by mistake.

## Landing page draft (local only, not published)
`docs/landing/index.html` is a static page with its own fonts and SVG art. Shots: `landing-desktop.png` and `landing-phone.png`. Sections:
- Hero, with the lock-screen reminder
- How it works, in three steps
- The six launch routines
- Names: "We tell you which song you will hear."
- Free first routine and the subscription, with no prices
- Closing: "The song ends. The step is done."

Open items:
- The App Store badge is a placeholder until there's a store URL.
- The Privacy and Terms links need the hosted pages.
- Publishing is Dave's call (no DNS, Vercel or Lovable steps taken).

## Tests
Final run on Dec 8 after the fix: **105 tests, 0 failures** (72 core, 28 app, 5 UI, including the real 10-second notification). Release archive: **ARCHIVE SUCCEEDED**, no errors.
