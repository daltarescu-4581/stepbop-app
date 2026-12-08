# Stepbop iOS rebuild: status

Updated after each milestone. Details and screenshots are in `docs/checkpoints/M<n>/`.

| # | Milestone | State | Commit |
|---|---|---|---|
| M0 | Scaffold builds, tests pass | done | 46b5c1d |
| M1 | Hear it, signed out, offline | done, Dave said keep building | 46b5c1d |
| M2 | Consent and one-screen setup | done | a306dc8 |
| M3 | Evening and the 10-second reminder | done (real notification, UI test) | e7ff900 |
| M4 | Today, real reminders, "Add a routine" | done | 59be3e2 |
| M5 | Sign-in, song API, name or honest fallback, delete account | done (simulated backend; staging waits on Secrets.plist) | 1a2f169 |
| M6 | Paywall and purchases | done (StoreKit-tested; RevenueCat waits on the appl_ key) | 314605a |
| M7 | Walkthrough, Settings, test report | done, 104 tests pass | da48859 |
| M8 | Release candidate | done: Release archive builds, 105 tests pass, `docs/checkpoints/M8/TESTFLIGHT-READY.md` | this commit |

## Waiting on Dave
**Uploading to TestFlight:** follow `docs/checkpoints/M8/TESTFLIGHT-READY.md`. A signed-out build can go up now. Sign-in and purchases need `Secrets.plist` and the App Store Connect products first.

See `docs/QUESTIONS.md` and `docs/BACKEND-ASKS.md`. In short: `Secrets.plist` (staging URL and anon key, RevenueCat `appl_` key, Privacy and Terms URLs), App Store Connect products, and approval of the hands candidate song.
