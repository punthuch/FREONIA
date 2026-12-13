# WP-0.1 | Cursor (SCENE)
Branch cursor/WP-0.1-skeleton, implementation a2f3cc5 on main e23696b
tested by owner/Codex, Cursor shell denied
## Changes
Forward+, 8 named physics layers, boot version output and proposed ADR-001. No prototype changes. Claude approved empty placeholders only in core, tests and docs/qa.
## Files
```
 .gitignore                         | 33 +++++++++++++++++++++++++++++++++
 assets/audio/.gdkeep               |  0
 assets/fonts/.gdkeep               |  0
 assets/models/.gdkeep              |  0
 assets/textures/.gdkeep            |  0
 core/actions/.gdkeep               |  0
 core/attributes/.gdkeep            |  0
 core/classes/.gdkeep               |  0
 core/combat/.gdkeep                |  0
 core/combo/.gdkeep                 |  0
 core/contracts/.gdkeep             |  0
 core/dialogue/.gdkeep              |  0
 core/effects/.gdkeep               |  0
 core/elements/.gdkeep              |  0
 core/inventory/.gdkeep             |  0
 core/loadout/.gdkeep               |  0
 core/mastery/.gdkeep               |  0
 core/progression/.gdkeep           |  0
 core/quests/.gdkeep                |  0
 core/resources/.gdkeep             |  0
 core/save/.gdkeep                  |  0
 core/skills/.gdkeep                |  0
 core/weapons/.gdkeep               |  0
 data/content/.gdkeep               |  0
 data/defs/.gdkeep                  |  0
 docs/adr/ADR-001-engine-version.md | 29 +++++++++++++++++++++++++++++
 docs/qa/.gdkeep                    |  0
 game/camera/.gdkeep                |  0
 game/combat_nodes/.gdkeep          |  0
 game/enemies/.gdkeep               |  0
 game/player/.gdkeep                |  0
 game/world/.gdkeep                 |  0
 project.godot                      | 31 +++++++++++++++++++++++++++++++
 reviews/.gdkeep                    |  0
 scenes/arena/.gdkeep               |  0
 scenes/boot/boot.gd                | 14 ++++++++++++++
 scenes/boot/boot.tscn              |  6 ++++++
 scenes/field_01/.gdkeep            |  0
 scenes/training_ground/.gdkeep     |  0
 tests/core/.gdkeep                 |  0
 tests/scenes/.gdkeep               |  0
 tests/sim/.gdkeep                  |  0
 ui/dialogue/.gdkeep                |  0
 ui/hud/.gdkeep                     |  0
 ui/menus/.gdkeep                   |  0
 ui/theme/.gdkeep                   |  0
 46 files changed, 113 insertions(+)
```
## Verification
Godot console 4.7.2, process APPDATA set to TEMP for writable logs.
```
godot --headless --path . --quit
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

The Legend of the Unbound — boot
Godot version: 4.7.2-stable
Engine.get_version_info(): { "major": 4, "minor": 7, "patch": 2, "hex": 263938, "status": "stable", "build": "official", "hash": "ed1daf0bf001b61586d9930840f2f1394092c079", "timestamp": 0, "string": "4.7.2-stable (official)" }
exit 0
godot --headless --path prototype --script tests/test_attributes.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Attribute tests passed
exit 0
godot --headless --path prototype --script tests/test_derived.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Derived tests passed
exit 0
godot --headless --path prototype --script tests/test_contracts.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Contract stub tests passed
exit 0
```
## Acceptance
- [x] Boot and all prototype tests exit 0
- [x] Folder layout and Godot ignore rules
- [x] Physics layers match docs/13
No contract changes. ADR-001 remains proposed.
