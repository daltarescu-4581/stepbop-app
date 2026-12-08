# M0 scaffold: status

**Screenshots:** `01-launch-screen.png` (system launch screen: Hummi on cream), `02-test-summary.png` (also `test-summary.txt`).

## What works
- `xcodegen generate` makes `Stepbop.xcodeproj` (app, StepbopTests, StepbopUITests, plus the StepbopCore package tests in the same scheme).
- Bundle ID `ai.zoraneon.humtime`, version 1.0 (1), iOS 17+, iPhone only, portrait. No team, no signing.
- Debug and Release both build with `CODE_SIGNING_ALLOWED=NO`.
- 51 of 51 tests pass on the 390x844 simulator (39 core, 9 app, 3 UI). `swift test` in `StepbopCore/` also passes on the Mac.
- Fonts, icon (light/dark/tinted), launch screen, bundled name-free songs, the 200-name list, and the brand art are in.
- `Secrets.plist` is gitignored; `Secrets.example.plist` is committed empty.

## What doesn't (yet)
- Supabase and RevenueCat are linked but not used. No keys on this Mac yet, which is fine until M5/M6.
- The StoreKit config and its 7 tests aren't ported yet (M6).
