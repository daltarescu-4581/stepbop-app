# TestFlight ready: what Dave does (Dec 8, 2026)

The app builds as a Release archive with no errors, and all tests pass (see "Checked here" below). I didn't sign, upload, push or sign in to anything. These steps are yours.

**Build:** Stepbop 1.0 (1), bundle `ai.zoraneon.humtime`, team `M8H6M4BRR5`, automatic signing, iPhone only, iOS 17+.

---

## A. Upload a build to TestFlight (about 15 minutes)

You can do this today. Without `Secrets.plist` the build works fully signed out (Hear it, setup, reminders, Today), but Save says "Saving isn't set up in this build" and the paywall is hidden. For a TestFlight build with sign-in and purchases, do **B** first.

1. In Terminal: `cd ~/stepbop-app && xcodegen generate` (the `.xcodeproj` is generated from `project.yml` and isn't committed).
2. Open `~/stepbop-app/Stepbop.xcodeproj` in Xcode.
3. Select the **Stepbop** target → **Signing & Capabilities**. Check that Team is **M8H6M4BRR5** with "Automatically manage signing" on, and that the bundle identifier is `ai.zoraneon.humtime`. If Xcode asks to add the **In-App Purchase** capability or register the App ID, let it.
4. Set the run destination to **Any iOS Device (arm64)**.
5. **Product → Archive.** Wait for the Organizer window.
6. In Organizer, select the new **Stepbop 1.0 (1)** archive → **Distribute App** → **App Store Connect** → **Upload**. Keep the defaults: automatic signing, upload symbols, manage version and build number.
7. If App Store Connect says build **1** (or version 1.0) is already used on this app record, set `CURRENT_PROJECT_VERSION` in `project.yml` to the next number, run `xcodegen generate` again, and archive again. The old stepbop-ios project also used 1.0 (1).
8. Export compliance: `ITSAppUsesNonExemptEncryption` is already `NO` in Info.plist, so App Store Connect won't ask.
9. When processing finishes (usually 10–30 minutes), add yourself as an internal tester in TestFlight and install on the iPhone.

## B. Before the build that has sign-in and purchases

Make `Stepbop/Config/Secrets.plist` (copy `Secrets.example.plist`; it's gitignored and `scripts/copy-secrets.sh` copies it into the build) with:

| Key | Value |
|---|---|
| `SupabaseURL` | staging `https://jbutvdiykqtsavygmfeb.supabase.co` (never a production project; the app refuses both production ids) |
| `SupabaseAnonKey` | the staging anon (publishable) key |
| `RevenueCatAPIKey` | the RevenueCat **public** `appl_...` key. A `test_` key is refused and purchases stay off. |
| `PrivacyURL`, `TermsURL` | the hosted pages, once you approve them |

Then:
1. **App Store Connect → the app record for `ai.zoraneon.humtime`:** create the subscription group and the two auto-renewing products **`stepbop_family_monthly`** (Stepbop Monthly) and **`stepbop_family_annual`** (Stepbop Annual). Each has a 1-week free intro offer and Family Sharing on, matching `Stepbop/Config/Stepbop.storekit`. Prices are your call. The app shows whatever StoreKit returns.
   - Note: the older monetization handoff on the box, `ios/monetization/DAVE-STEPS.md` (Nov 27), still names the old bundle ID. The bundle ID is locked to `ai.zoraneon.humtime` (Dec 8 instruction, confirmed in the Dec 9 brief), so ignore that line and put the products on the `ai.zoraneon.humtime` record.
2. **RevenueCat:** an iOS app for `ai.zoraneon.humtime`, both products attached to entitlement **`premium`**, and an offering with the annual and monthly packages. The app reads only `entitlements.active["premium"]`.
3. Archive and upload as in **A**.

## C. Test on the iPhone from TestFlight (the parts a simulator can't show)
- A reminder with the app closed and the phone locked: the sound plays, a tap opens the song, and the song plays on the lock screen.
- A sandbox purchase (annual and monthly), the trial line, Restore Purchases, and Manage subscription.
- Sign in with the demo account from `DEMO-ACCOUNT.md`. Name songs play for a catalog name (for example Theo).
- Delete account **only on a throwaway staging account**, never the demo account.

## Remaining blockers before submitting for review (not before TestFlight)
1. **Secrets.plist** values (section B). Without them, Save and the paywall are off.
2. **App Store Connect products and RevenueCat** (section B).
3. **Hands song approval.** Washing hands stays hidden until you hear `candidate-hands-v1.mp3` and approve it (`docs/QUESTIONS.md` #5). The file is in the bundle but nothing can play it in Release.
4. **Privacy and Terms pages** live at the URLs in `Secrets.plist` and in App Store Connect.
5. **App Privacy labels:** the handoff draft (`PRIVACY-LABELS.md`, Nov 25) was written for a free build with purchases off. This app collects Email Address, Name (the child's first name), User ID and **Purchase History**, all linked, all App Functionality, with no tracking. That matches the bundled `PrivacyInfo.xcprivacy`. Add Other User Content if you keep the handoff's conservative reading for routines and songs.
6. **Review notes:** `REVIEW-NOTES.md` in the handoff describes the old web-shell app (bundle, paywall and stickers all differ). It needs a rewrite for this app: the demo account, where the paywall appears (after the first song and Save), the grown-up gate (hold 2 seconds on "For grown-ups"), and that stickers do now exist.
7. **Open questions** 7–10 in `docs/QUESTIONS.md` (paywall promise, paywall before Save, grown-up gate, morning "Not started").
8. **Staging checks** in `docs/BACKEND-ASKS.md` (new routine keys accepted, delete cascades).
9. **Landing page** (`docs/landing/`) has a placeholder App Store badge until the app has a store URL. It is a local draft and isn't published.

## Checked here
- `xcodebuild archive`, Release, generic iOS, `CODE_SIGNING_ALLOWED=NO`: **ARCHIVE SUCCEEDED**, no errors. In the archive, `Info.plist` reads `ai.zoraneon.humtime` 1.0 (1), `PrivacyInfo.xcprivacy` is bundled, and neither `Stepbop.storekit` nor any secrets file is.
- Tests: **105 pass, 0 failures** (72 core, 28 app incl. 10 StoreKit, 5 UI incl. a real notification tap).
- Icon: 1024 px light, dark and tinted variants, with no alpha on the light one.
- Store screenshots in `store/6.9in/` (1320 × 2868) and `store/6.5in/` (1284 × 2778). They use fake data (Theo) and show no simulated-backend badges. The status bar is fixed at 9:41.
