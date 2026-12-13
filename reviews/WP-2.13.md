# Review request — WP-2.13 Auto-attack logic
- Agent: CLAUDE (CORE role)
- Branch / commit: claude/WP-2.13-auto-attack from origin/main 4df98eb (implementation ccc67e4)
- Depends on: WP-2.4 (ActionStateMachine), WP-2.5 (ComboResolver)

## What changed
- `core/actions/auto_attack.gd` (RefCounted, per actor): `setup(fsm, combo, action_id)`, `engage(target)`, `update(t, target_alive, in_range) -> combo_id` once per physics tick, `command_family(family, t) -> combo_id`, `cancel()`, signal `stopped(reason)` with target_dead / out_of_range / player_command.
- Auto starts the family-A action only when the FSM is idle (it never cancels recovery), and pushes atk_a into the actor's shared ComboResolver. A manual family press stops auto and continues the same chain, so auto A, A + manual D = muay_monkey_sky (docs/09).
- No STA: the FSM refuses the start; auto stays engaged and resumes when STA is back.
- No new data: cadence comes from the action's own windup/active/recovery (jab = 24 ticks = 0.4 s).

## Files changed (`git diff --stat origin/main...HEAD`, before this file)
```
 core/actions/auto_attack.gd        |  57 ++++++++++++++++
 core/actions/auto_attack.gd.uid    |   1 +
 tests/core/test_auto_attack.gd     | 135 +++++++++++++++++++++++++++++++++++++
 tests/core/test_auto_attack.gd.uid |   1 +
 4 files changed, 194 insertions(+)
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
res://tests/core/test_auto_attack.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Auto-attack failures: 0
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
- [x] A,A (auto) + D (manual) = muay_monkey_sky (test_auto_attack)
- [x] Cycles family A while in range, one start per idle FSM, 3 jabs in 72 ticks (test_auto_attack)
- [x] Stops on target death, out of range, player command; one signal each (test_auto_attack)
- [x] Gap > 0.6 s breaks the chain; A (auto) + B, A (manual) = tiger pounce (test_auto_attack)

## Out of scope / not touched
scenes/, ui/, game/. Click-to-target, pathing toward the target, and range computation are SCENE work; the scene passes `in_range` and `target_alive` each tick.

## Open questions / decisions needed (→ docs/06)
- Auto-attack resumes only after a new `engage()`; it does not restart by itself after a manual combo.
