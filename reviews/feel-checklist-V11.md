# Feel checklist: WP-V.11 (docs/17 §10)

- **Date:** 2026-12-14
- **Build:** local only, claude/WP-A.4-admin-sandbox line
- **Numbers:** in `data/defs/feel/juice.json`. All are drafts.

| # | Item | Status | Notes |
|---|---|---|---|
| 1 | Hit-stop by hit quality (glancing 30 ms, normal 50, critical 80, weak point 100, perfect 120) | done | `Juice` sets the `HitStopController` time and freezes the paper-doll clips of both actors for the same time. |
| 2 | Perfect parry slow motion: 0.3× for 0.25 s of real time | done | Time always returns to 1.0, even if a scene closes mid-beat. |
| 3 | Parry "ฉิ่ง!" sound | waiting | The path is in data. The sound plays once the file exists (V.14 audio). |
| 4 | Screen shake by quality, when the player is hurt, on poise break, chain break and boss freed | done | Scaled by the "reduce screen shake" setting (0 = off). |
| 5 | Squash and stretch of the struck actor | done | Whole visual: x 1.12, y 0.88, for 0.12 s. Per-piece squash waits for V.7 art. |
| 6 | Red lacquer sparks (ประกายแดงชาด) on hits, gold on parry | done | |
| 7 | Purple iron chain shards when a chain breaks | done | |
| 8 | Drum stems that thicken with the combo | waiting | Needs V.14 music stems. |
| 9 | Boss telegraph with a chain-drag sound | partial | The ground decal and the body flash are done (V.3). The sound waits for V.14. |
| 10 | Damage numbers by quality | done | Already existed (`damage_numbers.json`). |

**Score:** 7 of 10 done and 1 partial (about 75%). The three open items all wait on V.14 audio. With audio in, the checklist reaches 100%, above the 85% target.
