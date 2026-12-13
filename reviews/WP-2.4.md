# WP-2.4 | Codex
Branch codex/WP-2.4-action-fsm from 7bfa41d
## Changes
Action state machine with fixed tick conversion, injected costs, phase events, single 9-tick buffer and cancel by ID or family. Corrected Q-10 per lead. Separate contract commit action@2.
## Files
```
 core/actions/action_state_machine.gd     | 100 +++++++++++++++++++++++++++++++
 core/actions/action_state_machine.gd.uid |   1 +
 data/defs/actions/dodge_roll.json        |   5 ++
 data/defs/actions/muay_kick_teep.json    |   5 ++
 data/defs/rules/combat_rules.json        |   4 +-
 docs/06-decisions.md                     |   4 +-
 tests/core/test_action_state.gd          |  82 +++++++++++++++++++++++++
 tests/core/test_action_state.gd.uid      |   1 +
 8 files changed, 200 insertions(+), 2 deletions(-)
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
| 1 | เธเธฑเธเธกเธงเธขเธเธฅเธฑเธ (PWR) | 190 | 8 | 21 | 21 | 0 | 10 | 4.50 |
| 1 | เธชเธกเธ”เธธเธฅ | 190 | 8 | 21 | 21 | 0 | 10 | 4.50 |
| 1 | เธชเธฒเธขเธ–เธถเธ (END) | 190 | 8 | 21 | 21 | 0 | 10 | 4.50 |
| 10 | เธเธฑเธเธกเธงเธขเธเธฅเธฑเธ (PWR) | 283 | 38 | 50 | 50 | 0 | 6 | 2.70 |
| 10 | เธชเธกเธ”เธธเธฅ | 237 | 37 | 43 | 43 | 0 | 6 | 2.70 |
| 10 | เธชเธฒเธขเธ–เธถเธ (END) | 404 | 49 | 39 | 39 | 0 | 11 | 4.95 |
| 30 | เธเธฑเธเธกเธงเธขเธเธฅเธฑเธ (PWR) | 429 | 104 | 97 | 97 | 0 | 5 | 2.25 |
| 30 | เธชเธกเธ”เธธเธฅ | 363 | 104 | 85 | 85 | 0 | 5 | 2.25 |
| 30 | เธชเธฒเธขเธ–เธถเธ (END) | 673 | 126 | 72 | 72 | 0 | 10 | 4.50 |
| 50 | เธเธฑเธเธกเธงเธขเธเธฅเธฑเธ (PWR) | 526 | 168 | 138 | 138 | 0 | 4 | 1.80 |
| 50 | เธชเธกเธ”เธธเธฅ | 435 | 168 | 120 | 120 | 0 | 4 | 1.80 |
| 50 | เธชเธฒเธขเธ–เธถเธ (END) | 873 | 199 | 102 | 102 | 0 | 9 | 4.05 |
| 100 | เธเธฑเธเธกเธงเธขเธเธฅเธฑเธ (PWR) | 839 | 338 | 163 | 163 | 0 | 6 | 2.70 |
| 100 | เธชเธกเธ”เธธเธฅ | 631 | 329 | 152 | 152 | 0 | 5 | 2.25 |
| 100 | เธชเธฒเธขเธ–เธถเธ (END) | 1000 | 350 | 145 | 145 | 0 | 7 | 3.15 |
Mirror cases: 15, max delta: 0, failures: 0
Suites: 11, failures: 0
exit 0
```
- [x] Acceptance tests passed locally on Godot 4.7.2.
See scope above. Awaiting lead review.
