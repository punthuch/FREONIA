# WP-1.4 | Codex
Branch codex/WP-1.4-resources from 85f03c6
## Changes
ActorResources with injected signals and derived limits. Provisional ratio policy per Claude, half away from zero and min 1 only for living HP. No HP spending. STA starts at 1.1 seconds. Tests include atomicity, revive, fixed ticks and zero resources.
## Files
```
 core/resources/actor_resources.gd     | 126 ++++++++++++++++++++++++++++++++++
 core/resources/actor_resources.gd.uid |   1 +
 data/defs/rules/combat_rules.json     |   5 +-
 tests/core/test_resources.gd          |  73 ++++++++++++++++++++
 tests/core/test_resources.gd.uid      |   1 +
 5 files changed, 205 insertions(+), 1 deletion(-)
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
res://tests/core/test_resources.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Resource failures: 0
res://tests/core/test_scaling.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Scaling failures: 0
res://tests/scenes/test_single_hit.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

CombatResult attacker=player defender=training_dummy hit=true damage=1 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 1 }]
CombatResult attacker=player defender=training_dummy hit=true damage=1 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 1 }]
Single-hit scene tests passed
Suites: 8, failures: 0
exit 0
```
- [x] Acceptance tests passed locally on Godot 4.7.2.
See scope above. Awaiting lead review.
