# WP-1.5 | Cursor
Branch cursor/WP-1.5-hitbox-arena from a1ad569
## Changes
Tested by Codex, Cursor shell denied. LMB arena, isometric camera, dummy, floating number. In-scene CombatBus and stub resolver until integration. Each of two presses produced exactly one event.
## Files
```
 data/defs/actions/muay_punch_jab.json   |  17 ++++
 game/camera/iso_test_camera.gd          |  38 +++++++++
 game/camera/iso_test_camera.gd.uid      |   1 +
 game/combat_nodes/combat_actor.gd       |  78 +++++++++++++++++++
 game/combat_nodes/combat_actor.gd.uid   |   1 +
 game/combat_nodes/hitbox_area.gd        |  54 +++++++++++++
 game/combat_nodes/hitbox_area.gd.uid    |   1 +
 game/combat_nodes/physics_layers.gd     |  12 +++
 game/combat_nodes/physics_layers.gd.uid |   1 +
 game/enemies/training_dummy.gd          |  14 ++++
 game/enemies/training_dummy.gd.uid      |   1 +
 game/player/arena_player.gd             | 133 ++++++++++++++++++++++++++++++++
 game/player/arena_player.gd.uid         |   1 +
 scenes/arena/arena_grey.gd              |  24 ++++++
 scenes/arena/arena_grey.gd.uid          |   1 +
 scenes/arena/arena_grey.tscn            | 116 ++++++++++++++++++++++++++++
 tests/scenes/test_single_hit.gd         |  91 ++++++++++++++++++++++
 tests/scenes/test_single_hit.gd.uid     |   1 +
 ui/hud/floating_damage_number.gd        |  27 +++++++
 ui/hud/floating_damage_number.gd.uid    |   1 +
 ui/hud/floating_damage_number.tscn      |  11 +++
 21 files changed, 624 insertions(+)
```
## Verification
```
godot --headless --path . --import (exit 0)
godot --headless --path . --script tests/run_all.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

res://tests/core/test_attributes.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Attribute tests passed
res://tests/core/test_contracts.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Contract stub tests passed
res://tests/core/test_derived.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Derived tests passed
res://tests/scenes/test_single_hit.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

CombatResult attacker=player defender=training_dummy hit=true damage=1 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 1 }]
CombatResult attacker=player defender=training_dummy hit=true damage=1 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 1 }]
Single-hit scene tests passed
Suites: 4, failures: 0
exit 0
```
- [x] Acceptance tests passed locally on Godot 4.7.2.
No contract changes. Awaiting lead review.
