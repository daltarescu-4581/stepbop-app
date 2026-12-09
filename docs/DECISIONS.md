# Stepbop decisions log

Dated log of project calls. Newest first. Owner of this file: Stepbop Orchestrator Bot.
The project brief is [`docs/BRIEF.md`](BRIEF.md).

## Wed Dec 9, 2026

- **Brief approved.** Dave approved the Stepbop project brief (see [`docs/BRIEF.md`](BRIEF.md)).
- **Shipping repo.** The shipping app is this separate repo, `daltarescu-4581/stepbop-app`, not `apps/ios` in `sing-along-routines`. The one-writer mapping is updated to match: T3 builds the app code in this repo, and Stepbop iOS Build Bot does release prep (see [`AGENTS.md`](../AGENTS.md)).
- **Bundle ID locked: `ai.zoraneon.humtime`.** Older monetization docs that still say the old `com.stepbop.app` ID are out of date.
- **Plan names and prices.** **Stepbop Annual** $49.99/year and **Stepbop Monthly** $7.99/month, with a 7-day free trial. Annual is preselected. The product IDs stay `stepbop_family_annual` and `stepbop_family_monthly`; the word "family" in them is internal and isn't shown to users.
- **Trial copy dropped.** The old packaging line "4 new songs, then 3 a month" is dropped, because the app can't keep that promise (out of v0: song promises the app can't keep).
- **Submission dates.** Submit Wed Dec 16, 2026. Last safe submit Fri Dec 18, 2026, noon ET. Manual release around Thu Dec 24, 2026.
- **Build uploaded.** Stepbop 1.0 (2), bundle `ai.zoraneon.humtime`, uploaded to App Store Connect on Dec 9, 2026. Release-candidate state before upload: [`docs/checkpoints/M8/STATUS.md`](checkpoints/M8/STATUS.md) and [`docs/checkpoints/M8/TESTFLIGHT-READY.md`](checkpoints/M8/TESTFLIGHT-READY.md). Milestone overview: [`docs/STATUS.md`](STATUS.md).
