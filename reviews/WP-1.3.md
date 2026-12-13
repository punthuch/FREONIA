# WP-1.3 | Codex
Branch codex/WP-1.3-damage-engine from af81ffd
## Changes
Claude approved defender_armor and docs/13 separately. Registered existing CombatBus. Changed only test_single_hit bus lookup because CombatActor prioritizes the autoload. Neutral component, deterministic quality, parry, assist, armor and final rounding per proposed ADR-003. Element, resistance, barrier and poise break are stubs. Cursor next migrates the arena bridge.
## Files
```
 core/combat/combat_resolver.gd               | 41 +++++++++++++++++++
 core/combat/combat_resolver.gd.uid           |  1 +
 core/weapons/def_registry.gd                 | 36 +++++++++++++++-
 data/defs/rules/combat_rules.json            |  9 +++-
 data/defs/skills/basic.json                  |  1 +
 data/defs/skills/warrior_crocodile_tail.json |  1 +
 docs/adr/ADR-003-rounding.md                 |  5 +++
 project.godot                                |  4 ++
 tests/core/test_damage.gd                    | 61 ++++++++++++++++++++++++++++
 tests/core/test_damage.gd.uid                |  1 +
 tests/scenes/test_single_hit.gd              |  2 +-
 11 files changed, 159 insertions(+), 3 deletions(-)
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
res://tests/core/test_damage.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Damage failures: 0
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
Suites: 7, failures: 0
exit 0
```
- [x] Acceptance tests passed locally on Godot 4.7.2.
See scope above. Awaiting lead review.
