# Backend asks (for Dave; I don't change the database or stepbop-api)

None yet. Checks still to run once `Secrets.plist` has the staging URL and anon key (M5):
- `GET /health` on the song API.
- Whether `routines.key` accepts `hands, teeth, dressed, shoes, cleanup` on staging (with the demo account only).
- Whether `POST /account/delete` also clears `parents`, `stickers`, `entitlements` (on a throwaway account Dave creates).
