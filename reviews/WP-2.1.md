# WP-2.1 | Cursor
Branch cursor/WP-2.1-input from 7bfa41d
## Changes
Tested by Codex. InputMap, runtime remap, separate aim axes, LT and LB routing, immediate combat signal and noncombat-only buffer. Physical pad not tested. Mouse raycast deferred to 2.2. Lead authorized docs/06 P-09 and docs/09.
## Files
```
 data/defs/rules/input_rules.json    |   4 +
 docs/06-decisions.md                |   2 +-
 docs/09-player-controls.md          |   2 +-
 game/input/action_catalog.gd        | 170 +++++++++++++++++++++
 game/input/action_catalog.gd.uid    |   1 +
 game/input/input_buffer.gd          |  75 ++++++++++
 game/input/input_buffer.gd.uid      |   1 +
 game/input/input_remap.gd           |  42 ++++++
 game/input/input_remap.gd.uid       |   1 +
 game/input/input_router.gd          | 268 +++++++++++++++++++++++++++++++++
 game/input/input_router.gd.uid      |   1 +
 project.godot                       | 179 ++++++++++++++++++++++
 tests/scenes/test_input_wp21.gd     | 289 ++++++++++++++++++++++++++++++++++++
 tests/scenes/test_input_wp21.gd.uid |   1 +
 14 files changed, 1034 insertions(+), 2 deletions(-)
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
Suites: 11, failures: 0
exit 0
```
- [x] Acceptance tests passed locally on Godot 4.7.2.
See scope above. Awaiting lead review.
