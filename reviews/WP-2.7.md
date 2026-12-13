# Review request — WP-2.7 Strike quality + poise
- Agent: CLAUDE (CORE role while Codex is rate-limited)
- Branch / commit: claude/WP-2.7-quality-poise from 4df98eb (contract 3b8f8d1, implementation 50e7c4f)
- Depends on: WP-1.3, WP-1.6a

## What changed
- contract (3b8f8d1, approved in the LEAD edge-case ruling): `CombatContext.defender_in_break: bool = false`, `CombatBus.poise_broken(actor_id)`, docs/13 updated.
- Resolver: collect eligible qualities (hint, seeded crit, break floor), keep the highest by docs/03 order glancing < normal < critical < weak_point < perfect. No multiplicative stacking. Assisted perfect becomes normal first, then may crit.
- Crit: `ctx.rng.randf() < rules.crit_base` (0.05), drawn exactly once, only when hit and not parried. Miss and parry never touch rng. Null rng returns null.
- `core/combat/poise_tracker.gd` (RefCounted, per actor): max from derived poise (30+END+PWR). `apply(result)` reduces by poise_damage, breaks at exactly 0, sets `broke_poise`, emits `broken(actor_id)` for the scene to relay to CombatBus. Break lasts `poise_break_sec` (1.5), then refills at once. Hits in a break do not reduce, re-break or extend. Outside a break, `poise_reset_sec` (3.0) without a hit refills. Parry, miss and zero-poise hits never reduce.
- Rules: `crit_base`, `poise_break_sec`, `poise_reset_sec` in combat_rules.json; DefRegistry validates (crit 0..1, durations > 0).
- WP-1.3 test: "rng untouched" replaced by "exactly one draw"; table pins crit_base=0. Mirror fixture carries `crit_base: 0` + `crit_note`; export_fixtures.py emits them.

## Files changed (`git diff --stat main...HEAD`, before this file)
```
 core/combat/combat_resolver.gd    |  16 ++++-
 core/combat/poise_tracker.gd      |  74 +++++++++++++++++++
 core/combat/poise_tracker.gd.uid  |   1 +
 core/contracts/combat_bus.gd      |   1 +
 core/contracts/combat_context.gd  |   1 +
 core/weapons/def_registry.gd      |   3 +-
 data/defs/rules/combat_rules.json |   3 +
 docs/13-interfaces.md             |   2 +
 tests/core/test_damage.gd         |  11 ++-
 tests/core/test_poise.gd          | 119 ++++++++++++++++++++++++++++++
 tests/core/test_poise.gd.uid      |   1 +
 tests/core/test_quality.gd        | 147 ++++++++++++++++++++++++++++++++++++++
 tests/core/test_quality.gd.uid    |   1 +
 tests/sim/fixtures/mirror.json    |   2 +
 tests/sim/test_mirror.gd          |   2 +
 tools/sim/export_fixtures.py      |   6 +-
 16 files changed, 385 insertions(+), 5 deletions(-)
```
`git diff --check main...HEAD` exit 0

## Tests run (exact commands + output + exit code)
Godot 4.7.2 console, APPDATA=$TEMP, PYTHONUTF8=1. Mirror table rows omitted here (all 15 delta 0; Thai shows garbled in the Git Bash console only).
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
res://tests/core/test_poise.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Poise failures: 0
res://tests/core/test_quality.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Quality failures: 0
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
| Level | Build | HP | Armor | Python | Godot | Delta | Hits | TTK seconds |
|---|---|---|---|---|---|---|---|---|
Mirror cases: 15, max delta: 0, failures: 0
Suites: 15, failures: 0
```

## Acceptance criteria (docs/11 + LEAD spec)
- [x] Highest eligible quality, no stacking (test_quality)
- [x] Assisted perfect → normal, may still crit (test_quality)
- [x] Crit with fixed seeds 28 (crit) / 1 (no crit) (test_quality)
- [x] Break at exactly 0, signal once (test_poise)
- [x] Break window 1.5 s by tick 89/90, refill after; 3 s reset by tick 179/180 (test_poise)
- [x] Break bonus raises to critical, never stacks with crit/weak_point/perfect (test_quality)
- [x] Parry does not reduce poise and does not touch rng (test_poise, test_quality)

## Out of scope / not touched
scenes/, ui/, game/. Wiring PoiseTracker into CombatActor (set defender_in_break, relay poise_broken) is SCENE work. tools/sim/export_fixtures.py was not re-run (only syntax-checked); the fixture was edited to add the two fields.

## Open questions / decisions needed (→ docs/06)
- Quality on a parried hit stays the hint (no crit/break floor); damage is 0 either way.
- A landed hit with 0 poise damage still resets the 3 s idle timer.
