# Stepbop (iPhone)

The reminder arrives, the parent taps it, the song plays, and when it ends the step is done.

Native SwiftUI rebuild that replaces `stepbop-ios` on the App Store as `ai.zoraneon.humtime`.
Built and tested on simulators only. Dave alone signs, uploads and submits.

## Layout
- `Stepbop/` app target: views, audio player, theme, assets, bundled songs and fonts
- `StepbopCore/` Swift package: copy, Today rules, name catalog, audio picker, reminders plan, Hummi motion, config (+ backend clients from M5)
- `StepbopTests/` app-hosted tests · `StepbopUITests/` flow tests · `docs/` notes and checkpoints · `scripts/`

## Build and test
```
brew install xcodegen          # once
xcodegen generate
scripts/test.sh                # all tests on the Stepbop-390x844 simulator, no signing
```
`Stepbop.xcodeproj` is generated and gitignored. Signing is off (`DEVELOPMENT_TEAM` empty, `CODE_SIGNING_ALLOWED=NO`).

## Keys
Copy `Stepbop/Config/Secrets.example.plist` to `Stepbop/Config/Secrets.plist` (gitignored) and fill it in on this Mac.
Staging Supabase only. The build phase bundles it if present and strips the demo account fields.

## Screenshots
`scripts/shot.sh <milestone> <name> <wait> [launch args]` saves 390x844 shots to `docs/checkpoints/`.
Developer launch args (Debug only): `-StepbopScreen landing|player|setup`, `-StepbopSeek <s>`, `-StepbopClock HH:MM`,
`-StepbopReduceMotion YES`, `-StepbopEndCardFreeze <s>`.
