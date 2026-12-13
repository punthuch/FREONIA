# WP-1.2 | Codex
Branch codex/WP-1.2-weapon-scaling from c3647c2
## Changes
10 definitions, rules, WeaponDef and atomic DefRegistry. Claude authorized docs/13 schema. Invalid inputs return null, no rounding. Tests cover all 10, mastery limits, missing keys, registry rollback, duplicate IDs and tolerance boundaries. Power 10 is provisional.
## Files
```
 core/weapons/def_registry.gd            | 38 +++++++++++++++++++++++++++++
 core/weapons/def_registry.gd.uid        |  1 +
 core/weapons/weapon_def.gd              | 42 +++++++++++++++++++++++++++++++++
 core/weapons/weapon_def.gd.uid          |  1 +
 data/defs/rules/combat_rules.json       |  1 +
 data/defs/weapons/arcane.json           | 13 ++++++++++
 data/defs/weapons/bow.json              | 14 +++++++++++
 data/defs/weapons/cannon.json           | 14 +++++++++++
 data/defs/weapons/firearm.json          | 14 +++++++++++
 data/defs/weapons/healing.json          | 13 ++++++++++
 data/defs/weapons/muay.json             | 14 +++++++++++
 data/defs/weapons/spear.json            | 14 +++++++++++
 data/defs/weapons/sword_dual.json       | 14 +++++++++++
 data/defs/weapons/sword_single.json     | 14 +++++++++++
 data/defs/weapons/sword_two_handed.json | 13 ++++++++++
 docs/13-interfaces.md                   | 12 ++++++++++
 tests/core/test_scaling.gd              | 41 ++++++++++++++++++++++++++++++++
 tests/core/test_scaling.gd.uid          |  1 +
 18 files changed, 274 insertions(+)
```
## Verification
```
godot --headless --path . --import (exit 0)
godot --headless --path . --script tests/run_all.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

res://tests/core/test_attribute_rules.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Attribute cases: 13, failures: 0
res://tests/core/test_attributes.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Attribute tests passed
res://tests/core/test_contracts.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Contract stub tests passed
res://tests/core/test_derived.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Derived tests passed
res://tests/core/test_scaling.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Scaling failures: 0
res://tests/scenes/test_single_hit.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

CombatResult attacker=player defender=training_dummy hit=true damage=1 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 1 }]
CombatResult attacker=player defender=training_dummy hit=true damage=1 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 1 }]
Single-hit scene tests passed
Suites: 6, failures: 0
exit 0
```
- [x] Acceptance tests passed locally on Godot 4.7.2.
See scope above. Awaiting lead review.
