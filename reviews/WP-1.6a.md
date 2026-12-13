# WP-1.6a | Codex
Branch codex/WP-1.6a-derived-v2 from 1939f1d
## Changes
Derived v2 already present in docs/02, code, tests and Python simulator. Added mixed-stat and signed half-rounding regressions. Shared ADR-003 helper in damage, poise, revival and ratio changes. No arena constants needed changing.
## Files
```
 core/combat/combat_resolver.gd    | 10 ++++++----
 core/math/rounding.gd             |  5 +++++
 core/math/rounding.gd.uid         |  1 +
 core/resources/actor_resources.gd |  6 ++++--
 tests/core/test_derived.gd        |  9 +++++++++
 5 files changed, 25 insertions(+), 6 deletions(-)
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

CombatResult attacker=player defender=training_dummy hit=true damage=20 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 20 }]
CombatResult attacker=player defender=training_dummy hit=true damage=20 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 20 }]
Single-hit scene tests passed
Suites: 8, failures: 0
exit 0
```
- [x] Acceptance tests passed locally on Godot 4.7.2.
See scope above. Awaiting lead review.
