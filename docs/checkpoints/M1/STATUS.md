# M1 "Hear it": status (for Dave to judge)

Signed out, offline, fresh install. No form appears before the song.

## Screenshots (390x844)
| File | What |
|---|---|
| `01-landing-day.png` | Landing in the day look: wordmark, "Reminders for you. A song for them.", the bath reminder on a lock-screen card, one button "Set up a routine." |
| `02-landing-night.png` | Same landing after 6 PM (night look). |
| `03-playing-day.png` | Bath song playing, Hummi moving on the beat, progress line, pause. |
| `04-playing-night.png` | Same, night look. |
| `05-end-card-day.png` | Song ended: "The song ends. The step is done." Hummi landed and still. |
| `06-end-card-night.png` | Same, night look. |
| `07-end-card-hop-frame.png` | The end-card hop frozen at 0.45 s so you can see the one sparkle (a developer-only freeze for the shot). |
| `08-hummi-beat-and-end-hop.mp4` | 7 s screen recording: Hummi bobbing on the bath beat, then the song ends and Hummi hops once. (Simulator recordings have no sound.) |
| `full/` | Full-resolution captures of the same shots. |

## What works
- **Cold launch to landing in about a second.** Launch screen Hummi, then the same Hummi fades into the landing.
- **Tap the reminder card and the bath song plays at once,** from the bundled name-free file. A UI test checks the player is up and playing within 1 second of the tap. No network, no account, no AI call.
- **Hummi moves on the beat** of the song actually playing (bath tempo 96 bpm: bob, wing, bob, rest), drawn from the brand SVG. Reduce Motion gives a small breathe only.
- **When the song ends:** "The song ends. The step is done." Hummi hops once with one sun-yellow sparkle and is still within 1 second. Buttons: "Set up a routine" and "Play it once more".
- Pause and play; close returns to the landing.
- Audio session is `.playback` with the `audio` background mode: it plays with the silent switch on, resumes after a phone call or Siri if iOS says it should, pauses when headphones are unplugged, and shows title and play/pause on the lock screen and Control Center.
- Night look after 6 PM; day look otherwise.

## What doesn't (yet), plainly
- **"Set up a routine" goes to a developer placeholder.** Consent and setup are M2.
- **Lock-screen playback isn't verified.** The simulator can't be locked from a script; you run this on the iPhone at M7.
- **I can't hear the simulator.** Playback is checked by the player's clock moving forward in tests, not by ear. Please listen when you try it.
- **Hummi's beat alignment** assumes each song's beat starts at 0:00. If the bob feels off the beat, the downbeat offset needs measuring per file.
- The lock-screen card on the landing is a drawing of a notification, not a real one. The real 10-second notification is M3.
- Questions for you are in `docs/QUESTIONS.md` (Hummi twice on the landing; reminder words and default times for new routines; 6 PM night look).

## Try it yourself
```
cd ~/stepbop-app && xcodegen generate && open Stepbop.xcodeproj
```
Pick the **Stepbop-390x844** simulator and press Run (no signing needed in the simulator).
