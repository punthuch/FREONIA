# WP-2.12 | Cursor
Branch `cursor/WP-2.12-click-move-ro` stacked on `cursor/WP-2.3-isometric-camera` (`248794e`).
## Changes
Click-to-move via `NavigationAgent3D` + flat arena nav bake; click enemy → chase then core `AutoAttack` in range; WASD/dodge cancel path. LMB is `click_primary` (no longer instant jab). RO camera RMB remains WP-2.3. No `core/` edits.
## Files
```
 data/defs/movement/player.json          | click_stop_distance, auto_attack_range
 game/player/click_to_move.gd            | new ClickToMove
 game/player/player_controller.gd        | nav wish, WASD/dodge cancel
 game/player/arena_player.gd             | LMB→click move; manual atk_a notifies AutoAttack
 game/world/arena_nav_bake.gd            | flat navmesh bake
 scenes/arena/arena_grey.gd              | ensure nav region
 tests/scenes/test_click_move_wp212.gd   | headless acceptance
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
- [x] RO camera APIs still present (stacked on WP-2.3)
- [x] No core/ edits
## Contract changes
none
## Open questions
none
## Next step
Await coordinator before WP-2.9 (needs Claude enemy-ai merge).
