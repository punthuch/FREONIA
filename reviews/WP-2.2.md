# WP-2.2 | Cursor
Branch `cursor/wp-2.2-player-controller-eac2` from `4df98eb` (then LEAD REQUEST CHANGES on `df0f8d5`).
## Changes
PlayerController walk/sprint/facing from `data/defs/movement/player.json` (`movement@1`: walk 4 / sprint 6.5 / accel 30 / turn_rate 720 / dodge 4 m). Dodge via `CombatActor` → `ActionStateMachine.start(&"dodge_roll")` + STA spend; player hurtbox i-frames on active ticks `[round_away(from*60)..round_away(to*60))`. Jab still scene-timer with TODO(WP-2.8) to move onto the same ASM. No `core/` edits.
## Files
```
 data/defs/movement/player.json          | new movement@1
 data/defs/rules/player_move_rules.json  | removed (wrong path/values)
 game/combat_nodes/combat_actor.gd       | resources + ASM ownership
 game/player/player_controller.gd        | ASM dodge, accel, turn, hurtbox
 game/player/arena_player.gd             | TODO WP-2.8 jab→ASM
 scenes/arena/arena_grey.gd              | InputRouter dodge wiring
 scenes/arena/arena_grey.tscn            | player Hurtbox layer 6
 tests/scenes/test_player_controller_wp22.gd | STA/iframe/fps/tunables
 reviews/WP-2.2.md                       | this report
```
## Verification
```
godot --headless --path . --script tests/run_all.gd
```
Exact trailing result (Godot 4.7.2 stable):
```
WP-2.2 measured physics FPS (arena, 120 frames avg): 66.62
WP-2.2 player controller tests passed
… Single-hit scene tests passed …
Mirror cases: 15, max delta: 0, failures: 0
Suites: 14, failures: 0
```
LEAD review addressed: blocking 1–7 and should-fix 8–11 from https://github.com/punthuch/FREONIA/pull/1#pullrequestreview-6321317525
