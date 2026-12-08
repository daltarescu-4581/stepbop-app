# Backend asks (for Dave; I don't change the database or stepbop-api)

Nothing here has been run against staging yet: there is no `Secrets.plist` on this Mac. The app is built to the contracts in the brief; these are the checks and gaps to confirm.

1. **Health check.** First run with keys: `GET <SupabaseURL>/functions/v1/stepbop-api/health` with the demo account's token. The app doesn't need it to work; it's a smoke test.
2. **`routines.key` for the new routines.** The app writes keys `teeth`, `dressed`, `shoes` (and `hands` once approved). Confirm staging accepts them (no check constraint or enum rejecting them). Test only with the demo account.
3. **No unique (kid_id, key) on `routines`.** The app does "same kid and key means update" on the client: it reads the account's routines and updates the match, else inserts. A unique index would make this safer if two phones save at once.
4. **`/account/delete` gaps.** The function deletes songs, routines, kids, stored audio and the auth user. `parents`, `stickers` and `entitlements` should go with the auth user if their foreign keys cascade on `auth.users`. Please confirm on a throwaway account (never the demo account). The app's delete line already says the App Store subscription is separate.
5. **`/songs/generate` inserts a new song row on every call.** The app calls it once per routine and name and remembers the answer on the phone, but a reinstall or a second phone calls it again. Consider returning the existing default song for the same routine and name.
6. **Catalog audio path.** For a catalog song the app reads `songs.audio_path` and signs it from bucket `song-audio` (6 hours). It calls `POST /songs/:id/audio` only when `catalog: true` and no `audio_path` is set. It never calls it otherwise (no render, no spend).
7. **Sign out is local.** The app signs out with scope `local`, so another parent's phone stays signed in.
8. **Entitlements.** The app treats RevenueCat's `premium` as the truth on the phone; `entitlements` (written by the webhook, which returns 503 on staging until `REVENUECAT_WEBHOOK_AUTH` is set) is read-only and not yet used for gating.
