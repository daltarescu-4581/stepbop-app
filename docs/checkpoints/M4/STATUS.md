# M4: Today, real reminders, "Add a routine" (Dec 8, 2026)

**Screens:** `01-today-624pm.png` (night look), `02-today-9am.png`, `03-today-done.png` (bath finished, its sticker in place), `04-routine-list.png`. The clock is set with a Debug launch argument. All Theo; paid state so every row is open (the free state is in M6).

## What works
- **Today:** Hummi once, in the header. "Theo's day" with one child; "Today" with more, and each row then carries the child's name. One list in time order. **Now** runs from 15 minutes before to 60 minutes after. **Next** is the soonest one ahead. A wake-up earlier than now reads "Tomorrow". Earlier ones read "Not started · Start anyway" (tap to start). There's one open row with one Start button. No counts. Night look from 6 PM.
- When a song plays to the end, the step is done: the row shows the routine's sticker and "Bath is done." The sticker is earned once per child and routine, and the end card shows "A sticker for this one."
- **Add a routine** (bottom row) opens the routine list: one tap adds a routine with its usual time. Bath 6:30 PM, bedtime 7:30 PM, wake-up 7:00 AM, brushing teeth 7:15 PM, getting dressed 7:30 AM, shoes on 8:00 AM (Dave's defaults). Tapping a row opens its sheet: time, reminder on/off, remove.
- **Launch routines shown:** bath, bedtime, wake-up, brushing teeth, getting dressed, shoes on and out the door, each with its bundled name-free song (teeth, dressed and shoes are the Dec 8 files from `name-free-2026-12/`). **Washing hands is hidden** in every build. Its only file is the unapproved candidate (`candidate-hands-v1.mp3`), behind `FeatureFlags.handsCandidateSong`, which is off. It can be heard only in Debug with `-StepbopHandsCandidate YES`. Cleanup is cut.
- Real reminders are scheduled for every enabled routine the family can use: free means the first routine only, paid means all, at most 9.
- Tests: Today ordering and the 15/60 window (core); `testVisibleRoutinesHideTheHandsCandidate`, `testStepIsDoneWhenTheSongEnds`, `testFreeFamilyMeetsThePaywallAtTheSecondRoutine` (app).

## What doesn't (yet)
- Weekday choice isn't in the edit sheet. Reminders repeat every day; the data model and scheduler already support weekdays.
