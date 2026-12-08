# M7 test report (Dec 8, 2026)

One run, `xcodebuild test` on the Stepbop-390x844 simulator (iOS 27.2), scheme Stepbop, Debug.
**Result: 104 tests, 0 failures, 0 skipped.** The log is `build/test.log`, and the result bundle is `build/TestResults.xcresult` (both gitignored).

| Target | Suite | Tests | What it covers |
|---|---|---|---|
| StepbopCore (72) | CoreRulesTests: Routine, ReminderCopy, TodayRules, AudioPicker, HummiMotion, NameCatalog, AppConfig | 39 | Launch routines and times, reminder text ("Time for Theo's shoes"), night look from 6 PM, "Now / Next / done" on Today, which file plays (name song, name-free, stand-in), hands kept hidden while its flag is off, the 200-name catalog, and config refusing `test_` keys and production Supabase projects |
| | FamilyAndServicesTests: FamilyState, GateRules, PurchaseRules, SongKindRules, SongCache, SongAPI | 30 | Family save and load (full date precision), the free routine is the first one added, paid unlocks everything up to four children, when the paywall may show, name song vs. honest fallback, cache writes and clear, API request shapes (no audio call unless `catalog` or `cached`), timeouts |
| | CopyRulesTests | 3 | Every string in `Copy.swift`: no "!", no counts, never missed/late/overdue/streak/again, no behavior claims, no prices outside the paywall, Hummi never "Bo" |
| StepbopTests (27) | AppBundleTests | 10 | Bundle id is `ai.zoraneon.humtime`, the name-free songs and fonts are bundled, only routines whose song ships are visible, hands candidate bundled but not reachable, audio background mode and deep-link scheme, the example secrets file is not shipped, Hummi art parses, the bath song plays from the bundle |
| | FlowTests | 7 | No network at all while signed out (a counting URLProtocol), setup → evening, a reminder deep link plays the right song, second routine or child opens the paywall, Save offered after the first song, the step is marked done when the song ends |
| | StoreKitTests | 10 | Against `Stepbop.storekit` with SKTestSession: both products, 7-day trials, Family Sharing, buying annual/monthly, restore, refund removes premium, failed purchase, no key or `test_` key means purchases off |
| StepbopUITests (5) | HearItUITests | 3 | Landing → Hear it → song plays → end card, offline |
| | SetupAndReminderUITests | 2 | Consent → setup → evening, and a **real** 10-second notification: the banner arrives in Springboard, a tap opens the app and the song plays |

## Not covered here (needs a real device, staging keys, or Dave)
- The lock-screen reminder sound and playback with the phone locked, on a real iPhone.
- Sign-in, name-song generation and delete account against **staging** (no `Secrets.plist` on this Mac yet; the flows are tested against the Debug simulated backend, which is labeled on screen).
- RevenueCat itself (no `appl_` key yet). StoreKit is tested directly.
- Purchases through App Store Connect sandbox and Family Sharing with a second Apple Account.
- VoiceOver pass: labels are set on every control, but nobody has listened through it yet.
