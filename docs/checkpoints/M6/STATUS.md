# M6: Paywall and purchases (Dec 8, 2026)

**Screens:** `01-paywall.png` (night), `02-paywall-day-trial-line.png`, `03-settings-restore.png`, `04-free-state.png`. The prices on screen come from StoreKit, served on the simulator from `Stepbop.storekit`. No price is typed anywhere in the code; the copy test fails the build on one.

## What works
- **Paywall sheet:** "Every step gets a song." / "The song ends. The step is done." Three features: every routine, name songs for 200 common names, up to four children with Family Sharing. No "new songs a month". **Stepbop Annual** is preselected with "Best value"; **Stepbop Monthly** is the other choice. The CTA is "Start 7-day free trial". The trial line names the end date ("Free for 7 days, then … a year. Your trial ends December 15, 2026."), followed by the renewal line, **Restore Purchases**, **Privacy**, **Terms**, and **Not now**. If the Apple Account isn't eligible for the intro offer, the CTA reads "Subscribe" and there's no trial line.
- **When:** after the first full song, once the parent has saved. If they tap "Not now" on Save, it first appears when they try a second routine or a second child. If this build can't save at all (no keys), it appears after the first song. It's always a soft sheet. It never blocks the first song, its reminder, or Settings.
- **Gating:** free gets the first routine of the first child (song and reminder). Paid gets every routine and up to four children. Locked rows show a lock and "Included with Stepbop Annual or Monthly"; tapping one opens the paywall. Reminders for locked routines aren't scheduled, and they re-sync when the entitlement changes.
- **Paid** only when entitlement `premium` is active (RevenueCat `customerInfo.entitlements.active`). The app also listens to `customerInfoStream`, so a lapse, refund or Family Sharing change shows up during the session.
- **RevenueCat:** configured once with the `appl_` key, lazily after sign-in (`appUserID` = Supabase user id) or when the paywall opens. `logIn` after Save, `logOut` on sign out or delete. A `test_` key is refused, so purchases stay off.
- **No key:** a Release build hides the paywall and locks nothing. A Debug build uses StoreKit 2 directly against `Stepbop.storekit` (also set as the scheme's StoreKit configuration when Dave runs it from Xcode).
- **Settings:** Restore Purchases, Manage subscription (the system sheet), and See plans.
- **StoreKit tests (10, `StoreKitTests.swift`):** both products load with their names, both have a 1-week free intro, Family Sharing is on, offers come from StoreKit, buying annual grants premium, buying monthly survives a fresh service, nothing bought means free and restore says so, a refund removes premium, a failed transaction doesn't crash and charges nothing, and no key or a `test_` key means purchases are off. The original 7 tests (humtime-ios `79811b9`) aren't reachable from this Mac, so these were written fresh.

## Incident during testing (reported to Dave)
One test's restore called `AppStore.sync()`, and the simulator showed iOS's "Sign in to Apple Account" prompt. I didn't answer it. I stopped the run and rebooted only the Stepbop simulator. The Debug StoreKit path no longer calls `AppStore.sync()`. The StoreKit tests now skip themselves if the local test store isn't serving `Stepbop.storekit`, so a test can never reach the real store.

## What doesn't / waits on Dave
- The RevenueCat project, the `appl_` key and the App Store Connect products are Dave's steps. Nothing has gone through RevenueCat yet.
- The Privacy and Terms links are inactive until their URLs are in `Secrets.plist`.
