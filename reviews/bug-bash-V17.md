# WP-V.17 bug bash: M1 showcase, menu to credits

Date: 2026-12-14. Branch line: claude/WP-V.1-game-flow (local only).

## How it was played
- `tools/qa/qa_m1_playthrough.gd` plays the whole showcase headless at a fixed 60 fps:
  - it presses Start and skips the intro;
  - it continues past the village;
  - it talks the camp lesson through with the teacher;
  - it dies once in the field and retries, opens judge mode, then clears the field goal;
  - it breaks the boss's three chains and frees it;
  - it lets the ending run out and reaches the credits.
- It prints one line per step and `issues: N`.
- `tools/qa/qa_admin_sweep.gd` covers the admin room.
- Command: `godot --headless --path . --fixed-fps 60 --script res://tools/qa/qa_m1_playthrough.gd`

Result after the fixes: every step was reached, `issues: 0`, and the log had no engine ERROR.

## Found and fixed
| # | Where | What | Fix |
|---|---|---|---|
| 1 | Rice field | A defeat just before leaving the field left SceneTree timers whose lambdas captured the freed enemy. They logged "Lambda capture ... was freed" during the boss fight. | The timers now call bound methods, and the body is held by a weakref. `test_field_wpv4` gained a leave-right-after-a-defeat check, and it fails on the old code. |
| 2 | Wardrobe panel | At 1280 wide the panel ran 4 px off the right edge. | Fixed in V.15: the panel is anchored to the right edge. |

## Noted, not changed
- **Start pressed during the fade is ignored.** SceneFlow refuses `next()` while a change is running, so the press does nothing and the player has to press again. Queueing presses could skip a step on a double press, so I kept the refusal. The fade lasts 0.4 s.
- **Parry, combo and spar trials need timed input.** The playthrough passes them through the trial hook. A person should play them once in a real window (owner playtest).
- **The cutscene lines are drafts** until the owner approves them (docs/17 D-3).
- **Pronunciation audio is missing** from the glossary (V.14).
