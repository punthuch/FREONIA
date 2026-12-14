# How FREONIA was made: one human director, a team of AI agents
Status: LEAD draft for the showcase (docs/17 §11). The numbers come from `python3 tools/stats/repo_stats.py`. Rerun it before every submission and paste the fresh table below, never by hand.

## สรุปสำหรับกรรมการ (Thai summary)
FREONIA สร้างโดยมนุษย์หนึ่งคน (Phanthuch) เป็นผู้กำกับ ส่วนการลงมือทำเป็นทีม AI หลายตัวที่ทำงานแบบสตูดิโอจริง มีเอกสารออกแบบ แบ่งงานเป็น Work Package ส่งงานเป็น Pull Request ผ่านเทสต์อัตโนมัติ และรีวิวก่อนรวม การตัดสินใจเรื่องทิศทาง วัฒนธรรม และความรู้สึกของเกมเป็นของมนุษย์ทุกข้อ และบันทึกไว้ในบันทึกการตัดสินใจ

## The team
| Role | Who | What they do |
|---|---|---|
| Director / owner | Phanthuch (human) | Vision, Thai cultural direction, every design decision, playtests, merges |
| Lead | Claude (cloud) | Design docs, work-package specs, game data and text, reviews, CI, decision log |
| Core + scene engineer | Claude on the owner's PC ("Claude-local") | Godot scenes, controls, camera, UI, combat logic with tests |
| Art | Codex | 2D paper-doll characters, wardrobe, Thai building kit, UI art |
| Earlier | Cursor, Codex | First scenes, camera and controls (Cursor); first core combat logic (Codex) |

## The pipeline
1. **The human decides.** The owner sets the goal ("Thai in every dimension, past meets present"). Open design questions go into `docs/06-decisions.md` as Q-xx, and no agent may answer them for the owner.
2. **The lead writes a spec.** Each piece of work is a numbered Work Package (WP-x.y). It states the files it may touch, the interfaces, the acceptance tests and what not to do.
3. **An agent builds it on its own branch.** Logic is pure, deterministic GDScript with tests. Scenes only call that logic. Numbers live in `data/`, never in code.
4. **CI checks it.** On every push, CI runs all Godot test suites headless, a Python balance simulator that must match the engine to within one damage point, and (from WP-V.16) a check that every player-facing text has both Thai and English.
5. **Review, then the human merges.** The lead reviews each PR against a checklist, and only the owner merges into `main`.

## Numbers (from git, `tools/stats/repo_stats.py`)
<!-- paste the fresh table here before each submission -->
| | |
|---|---|
| Commits | 167 |
| Reviewed merges into main | 50 (14 as GitHub pull requests) |
| Work packages | 47 |
| Automated test suites | 45 |
| Design documents | 17 |
| Decisions logged for the human director | 18 |
| Lines: core logic / scenes+UI / tests | 3194 / 4864 / 6340 |
| Lines: game data / design docs | 568 / 1453 |
(git 2f0b2df, 2026-12-14. There are more lines of tests than of core logic.)

## What AI made and what the human made (honest credits)
- **AI-written:** the code, tests, data files, design docs, Thai/English text drafts and 2D art (Codex). Music and sound come from CC0 sources or AI tools whose licences allow it, each file listed in `assets/audio/LICENSES.md`.
- **Human:** the idea and the world's heart (the founding legend inspired by Nai Khanom Tom, the "no chain binds the unbowed" theme), every approval in the decision log, Thai cultural judgement, and how the game feels in play.
- **Never:** no copied game assets, no real royal names or institutions, no imitation of existing games (AGENTS.md).

## For the trailer and deck
- Timelapse: grey arena (P2) → paper-doll warrior → M1 slice, from a screenshot at each `rc-*` build.
- One slide shows the pipeline diagram above. One slide shows the numbers table, regenerated.
- One sentence: "One person directed it. A team of AIs built it, the way a studio would."
