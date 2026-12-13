# WP-2.12 | Cursor
Branch `cursor/WP-2.12-click-move-ro` stacked on `cursor/WP-2.3-isometric-camera` (PR #17).
## Changes
Click-to-move via `NavigationAgent3D` + flat arena nav bake; click enemy → chase then core `AutoAttack` in range; WASD/dodge cancel path. LMB is `click_primary` (no longer instant jab). Manual `atk_a` notifies combo only after ASM start (or on buffered windup). Combo finishing hits pass combo `result_skill` into `CombatActor.resolve_against` (game/, not core/). RO camera RMB remains WP-2.3. No `core/` edits.
## Files
```
 data/defs/movement/player.json          | click_stop_distance, auto_attack_range
 game/player/click_to_move.gd            | ClickToMove + combo_finished(result_skill)
 game/player/player_controller.gd        | nav wish, WASD/dodge cancel
 game/player/arena_player.gd             | punch/combo LEAD fixes; resolve skill_id
 game/combat_nodes/combat_actor.gd       | resolve_against(..., skill_id) SCENE param
 game/world/arena_nav_bake.gd            | flat navmesh bake
 scenes/arena/arena_grey.gd              | ensure nav region
 tests/scenes/test_click_move_wp212.gd   | headless acceptance + combo buffer rules
 reviews/WP-2.12.md                      | this report
```
## Verification
```
godot --headless --path . --script tests/run_all.gd
```
Exact trailing result (Godot 4.7.2 stable):
```
Suites: 26, failures: 0
```

## Acceptance
- [x] Click ground walks toward point (NavigationAgent3D present + target set)
- [x] WASD cancels path
- [x] Click enemy walks into range then auto-attacks (family A / jab)
- [x] Dodge cancels path/auto
- [x] Failed punch start does not advance combo notify
- [x] Late-recovery buffer press starts next after recovery and notifies on windup
- [x] Combo finish resolves with combo result_skill (SCENE skill_id param)
- [x] RO camera APIs still present (stacked on WP-2.3 InputMap split)
- [x] No core/ edits
## Out-of-range re-chase (RO feel)
Core `AutoAttack` treats `out_of_range` as a hard stop. SCENE therefore engages AutoAttack only while in `auto_attack_range`, and when the target leaves range it **keeps** the attack engagement + click chase without feeding OOR into core — re-engage ticks resume once back in range. Matches docs/09 RO click-target feel; intentional divergence from core's stop-on-OOR.
## Contract changes
none (`CombatActor.resolve_against` optional `skill_id` is SCENE API)
## Open questions
- Teacher NPC interact (dialogue then `QuestRunner.notify_talk`) lives on Claude WP-3.8 / scene NPC wiring — not in this arena PR. Ask Claude to own that order on teacher scene.
## Next step
Await LEAD re-review on PR #18; do not start WP-2.9 until coordinator confirms enemy-ai on main.
