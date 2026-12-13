# WP-2.5 | Codex
Branch codex/WP-2.5-combo from 33a771e
## Changes
Four combo@1 definitions and result skills. 12-tick FSM window, suffix resolution and malformed sequence rejection. Registry rejects duplicates and missing skills. Thai mirror rows recaptured from direct test_mirror.gd.
## Files
```
 core/combo/combo_resolver.gd                 | 41 ++++++++++++++++++++++++++++
 core/combo/combo_resolver.gd.uid             |  1 +
 core/weapons/def_registry.gd                 | 28 ++++++++++++++++++-
 data/defs/combos/muay_elephant_quake.json    |  1 +
 data/defs/combos/muay_monkey_sky.json        |  1 +
 data/defs/combos/muay_naga_tail.json         |  1 +
 data/defs/combos/muay_tiger_pounce.json      |  1 +
 data/defs/rules/combat_rules.json            |  2 +-
 data/defs/skills/warrior_elephant_quake.json |  1 +
 data/defs/skills/warrior_monkey_sky.json     |  1 +
 data/defs/skills/warrior_naga_tail.json      |  1 +
 data/defs/skills/warrior_tiger_pounce.json   |  1 +
 tests/core/test_action_state.gd              |  8 +++---
 tests/core/test_combo.gd                     | 41 ++++++++++++++++++++++++++++
 tests/core/test_combo.gd.uid                 |  1 +
 15 files changed, 124 insertions(+), 6 deletions(-)
```
## Verification
```
godot --headless --path . --import (exit 0)
godot --headless --path . --script tests/run_all.gd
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
res://tests/core/test_resources.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Resource failures: 0
res://tests/core/test_scaling.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Scaling failures: 0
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
| 1 | นักมวยพลัง (PWR) | 190 | 8 | 21 | 21 | 0 | 10 | 4.50 |
| 1 | สมดุล | 190 | 8 | 21 | 21 | 0 | 10 | 4.50 |
| 1 | สายถึก (END) | 190 | 8 | 21 | 21 | 0 | 10 | 4.50 |
| 10 | นักมวยพลัง (PWR) | 283 | 38 | 50 | 50 | 0 | 6 | 2.70 |
| 10 | สมดุล | 237 | 37 | 43 | 43 | 0 | 6 | 2.70 |
| 10 | สายถึก (END) | 404 | 49 | 39 | 39 | 0 | 11 | 4.95 |
| 30 | นักมวยพลัง (PWR) | 429 | 104 | 97 | 97 | 0 | 5 | 2.25 |
| 30 | สมดุล | 363 | 104 | 85 | 85 | 0 | 5 | 2.25 |
| 30 | สายถึก (END) | 673 | 126 | 72 | 72 | 0 | 10 | 4.50 |
| 50 | นักมวยพลัง (PWR) | 526 | 168 | 138 | 138 | 0 | 4 | 1.80 |
| 50 | สมดุล | 435 | 168 | 120 | 120 | 0 | 4 | 1.80 |
| 50 | สายถึก (END) | 873 | 199 | 102 | 102 | 0 | 9 | 4.05 |
| 100 | นักมวยพลัง (PWR) | 839 | 338 | 163 | 163 | 0 | 6 | 2.70 |
| 100 | สมดุล | 631 | 329 | 152 | 152 | 0 | 5 | 2.25 |
| 100 | สายถึก (END) | 1000 | 350 | 145 | 145 | 0 | 7 | 3.15 |
Mirror cases: 15, max delta: 0, failures: 0
Suites: 12, failures: 0
exit 0
```
- [x] Acceptance tests passed locally on Godot 4.7.2.
See scope above. Awaiting lead review.
