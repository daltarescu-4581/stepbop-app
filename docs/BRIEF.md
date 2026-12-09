# Stepbop project brief

**Approved by Dave:** Wednesday, Dec 9, 2026
**Owner of this file:** Stepbop Orchestrator Bot
**Decisions log:** [`docs/DECISIONS.md`](DECISIONS.md)

## 1. Goal

A routine reminder app for parents with a short song per step ("Reminders for you. A song for them."). Company: ZoraNeon LLC.

## 2. Success

- Live on the App Store before Christmas.
- At 90 days, 40% of installing households play a song at a real routine 3+ days a week by week 4.

## 3. Pause rule

If fewer than 1 in 5 active households use it weekly 60 days after launch, stop new scope and decide keep or park.

## 4. v0

- Native iOS app (bundle `ai.zoraneon.humtime`).
- 7 launch routines with songs.
- Name songs only for the 200-name catalog.
- Consent screen before any child's name.
- 7-day trial, then $7.99/month (**Stepbop Monthly**) or $49.99/year (**Stepbop Annual**).

## 5. Out of v0

- Android.
- Web beyond the stepbop.com landing page.
- The Kids Category.
- Song promises the app can't keep.

## 6. Done when

- The 8 core-loop "done when" checks pass on Dave's phone.
- Dave has listened to and approved the songs.

## 7. Dates

| Milestone | Date |
|---|---|
| Submit | Wed Dec 16, 2026 |
| Last safe submit | Fri Dec 18, 2026, noon ET |
| Manual release | Around Thu Dec 24, 2026 |

## 8. Limits

- $100/month for tools and services.
- Production backend for real families.
- Separate from Kit.

## 9. Owners

- **Stepbop Orchestrator Bot** leads.
- **T3** builds in `stepbop-app`.
- **Stepbop iOS Build Bot** does release prep.
- **Songwriting, Brand and PMM bots** own their areas.

Repo rules for how work lands are in [`AGENTS.md`](../AGENTS.md).

## 10. Cadence

- A daily digest to Dave until launch, then weekly.
- A weekly demo review.
