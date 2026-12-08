# Questions for Dave

## Answered (Dec 8, from Dave's defaults)
1. Hummi stays in both the header and the reminder icon.
2. Reminder text: "Time for Theo's clothes" and "Time for Theo's shoes" (also teeth, handwashing).
3. Default times: hands 5:30 PM, teeth 7:15 PM, getting dressed 7:30 AM, shoes 8:00 AM. Cleanup cut.
4. Night look from 6 PM.

## Open
5. **Hands song approval.** `hands_namefree_v1_CANDIDATE.mp3` is bundled as `candidate-hands-v1.mp3` behind `FeatureFlags.handsCandidateSong` (off). Washing hands is hidden in every build until you approve. To turn it on: set `handsCandidateSong = true` in `FeatureFlags.shipping` (StepbopCore/Sources/StepbopCore/Routine.swift) and rename the file to `namefree-hands.mp3` if you like. To hear it first: run a Debug build with launch argument `-StepbopHandsCandidate YES`.
6. **Secrets.plist** (`Stepbop/Config/Secrets.plist`, gitignored; copy `Secrets.example.plist`). Needed: `SupabaseURL` (staging `https://jbutvdiykqtsavygmfeb.supabase.co`), `SupabaseAnonKey`, `RevenueCatAPIKey` (`appl_...` only), `PrivacyURL`, `TermsURL`. `DemoEmail`/`DemoPassword` are for my local check of the reviewer path and are stripped from every build. Until it exists: Save shows "Saving isn't set up in this build", the Privacy link is greyed out, and Release builds hide the paywall.
7. **Paywall promise.** The paywall sells "every routine", "name songs for 200 common names" and "up to four children with Family Sharing". It never says "new songs a month" (no new audio is rendered). Confirm.
8. **Paywall before Save.** If a build can't save (no backend keys) but purchases are on, the paywall appears after the first song anyway. RevenueCat is then configured anonymously at that moment; buying while signed out is possible and is moved to the account at sign-in (`logIn`). This is the only network call that can happen signed out, and only when a parent opens the paywall. OK?
9. **Grown-up gate.** Settings sits behind a 2-second "For grown-ups" hold (15 minutes open), like the old app. Consent does not, so the first 30 seconds stay form-free. Keep?
10. **"Not started · Start anyway" on morning routines in the evening.** Per the Today rules, only wake-up turns into "Tomorrow"; getting dressed and shoes read "Not started · Start anyway" after their window. Want those two to say "Tomorrow" too?
