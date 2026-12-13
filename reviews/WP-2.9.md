# Review request — WP-2.9 Enemy AI (decision half)
- Agent: CLAUDE (CORE role). Node half is Cursor's.
- Branch / commit: claude/WP-2.9-enemy-ai from origin/main 4df98eb (implementation 614df44)
- Depends on: WP-2.4 (FSM). Does not need WP-2.8 nodes to test.

## What changed
- `core/ai/enemy_brain.gd` (RefCounted, per enemy): `setup(enemy_row, rules, rng)`; `update(delta, alive, target_alive, distance, fsm_idle, staggered=false)` once per physics tick returns {state, chase, face, start_action}. Signals `state_changed`, `telegraph_started(action_id, ticks)` for the node's telegraph VFX.
- States: idle (no target in aggro range), watch (engaged, not moving), chase, telegraph, attack, stagger (poise break), dead.
- Perception: target alive and distance ≤ ai.aggro_range. Leaving aggro range drops the target.
- Telegraph: ai.telegraph seconds in ticks (0.4 s = 24). It starts only when in attack range and the FSM is idle, and is committed: the attack follows even if the target steps out of attack range. Death, stagger or losing the target cancels it.
- Attack choice: uniform over the enemy's `actions` using the injected seeded rng.
- Data: `data/defs/enemies/soldier_spear.json` (the docs/13 example as written), `training_dummy.json` (immobile, slow 1 s telegraphed jab, so the player can practise parry), and draft `spear_thrust` (.35/.15/.40) and `spear_sweep` (.45/.20/.45), inside the docs/03 spear range .75–1.1 s.

## Files changed (`git diff --stat origin/main...HEAD`, before this file)
```
 core/ai/enemy_brain.gd                | 101 +++++++++++++++++++
 core/ai/enemy_brain.gd.uid            |   1 +
 data/defs/actions/spear_sweep.json    |   4 +
 data/defs/actions/spear_thrust.json   |   4 +
 data/defs/enemies/soldier_spear.json  |   3 +
 data/defs/enemies/training_dummy.json |   3 +
 tests/core/test_enemy_brain.gd        | 178 ++++++++++++++++++++++++++++++++++
 tests/core/test_enemy_brain.gd.uid    |   1 +
 8 files changed, 295 insertions(+)
```
`git diff --check` exit 0

## Tests run (exact commands + output + exit code)
Godot 4.7.2 console, APPDATA=$TEMP, PYTHONUTF8=1. Mirror rows omitted (15 rows, max delta 0).
```
godot --headless --path . --import   (exit 0)
godot --headless --path . --script tests/run_all.gd   (exit 0)
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

res://tests/core/test_action_state.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Action failures: 0
res://tests/core/test_attribute_rules.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Attribute cases: 13, failures: 0
res://tests/core/test_attributes.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Attribute tests passed
res://tests/core/test_combo.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Combo failures: 0
res://tests/core/test_contracts.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Contract stub tests passed
res://tests/core/test_damage.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Damage failures: 0
res://tests/core/test_defense.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Defense failures: 0
res://tests/core/test_derived.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Derived tests passed
res://tests/core/test_enemy_brain.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

soldier_spear soak: 18000 ticks, attacks 52, refused 0, longest idle-in-range wait 0 ticks
training_dummy soak: 18000 ticks, attacks 68, refused 0, longest idle-in-range wait 0 ticks
Enemy AI failures: 0
res://tests/core/test_resources.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Resource failures: 0
res://tests/core/test_scaling.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Scaling failures: 0
res://tests/scenes/test_input_wp21.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

WP-2.1 input scene tests passed
res://tests/scenes/test_single_hit.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

CombatResult attacker=player defender=training_dummy hit=true damage=20 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 20 }]
CombatResult attacker=player defender=training_dummy hit=true damage=20 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 20 }]
Single-hit scene tests passed
res://tests/sim/test_mirror.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Python source: f201b285135afb978f23fe077a5c73453707ee54
|---|---|---|---|---|---|---|---|---|
Mirror cases: 15, max delta: 0, failures: 0
Suites: 14, failures: 0
```

## Acceptance criteria
- [x] Perception edges (8.0 vs 8.01), chase, watch when busy in range (test_enemy_brain)
- [x] Telegraph exactly 24 ticks, committed, attack on tick 24, waits for FSM before the next one (test_enemy_brain)
- [x] Cancel on aggro loss, stagger, death; recovery after stagger (test_enemy_brain)
- [x] Seeded, deterministic attack choice using both spear actions (test_enemy_brain)
- [x] Logic half of "fights in a loop for 5 minutes without getting stuck": 18,000-tick seeded soak per enemy with the real ActionStateMachine. No refused starts, no idle-in-range wait. The scene half needs Cursor's nodes.

## Out of scope / not touched
scenes/, ui/, game/ (EnemyController node, navigation, telegraph VFX, hit reactions). Enemy HP/drops/resist use.

## Open questions / decisions needed (→ docs/06)
- `ai.mobile` (optional, default true) is a new key used by the training dummy. docs/13's enemy@1 example should list it if approved.
- Should the training dummy attack at all? I gave it a slow 1 s telegraphed jab for parry practice (trial_parry_3). Set `actions: []` to make it passive; the brain supports that.
- A leash range is not implemented; aggro range is used both to acquire and to drop the target.
- Labels `ENEMY_TRAINING_DUMMY` / `ENEMY_SOLDIER_SPEAR` need strings.csv entries (LEAD content).

## Update after LEAD rulings (2026-12-13)
- `ai.mobile` approved and documented in docs/13 next to the enemy@1 example.
- New `ai.attacks_enabled` (bool, default true): false keeps perception and facing but never telegraphs or attacks. The dummy keeps its 1 s telegraphed jab (`attacks_enabled: true` in data). Tested: 600 ticks in range with the flag off, no telegraph, and bad flag types rejected.
