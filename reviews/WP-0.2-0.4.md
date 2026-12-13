# WP-0.2 to WP-0.4 | Codex
Branch codex/WP-0.2-0.4-foundation from fd4d8bf. Claude approved a combined review.
## Changes
Moved attributes, unchanged contracts, three suites and the demo. Added isolated suite discovery, explicit failure handling and a pinned Linux CI workflow.
## Verification
Local Windows Godot 4.7.2 console. Set $env:APPDATA=$env:TEMP in the test process for writable user logs and $env:PYTHONUTF8=1 for Thai output. Python is the local Python 3 executable. The first sandbox import reported a safe-save error. Nested prototype/project.godot remains until the approved cleanup.
```
godot --headless --path . --import
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

[   0% ] [90m[1mfirst_scan_filesystem[22m | Started Project initialization (5 steps)[39m[0m
[   0% ] [90m[1mfirst_scan_filesystem[22m | Scanning file structure...[39m[0m
WARNING: Detected another project.godot at res://prototype. The folder will be ignored.
   at: _should_skip_directory (editor/file_system/editor_file_system.cpp:3497)
[  16% ] [90m[1mfirst_scan_filesystem[22m | Loading global class names...[39m[0m
[  33% ] [90m[1mfirst_scan_filesystem[22m | Verifying GDExtensions...[39m[0m
[  50% ] [90m[1mfirst_scan_filesystem[22m | Creating autoload scripts...[39m[0m
[  66% ] [90m[1mfirst_scan_filesystem[22m | Initializing plugins...[39m[0m
[  83% ] [90m[1mfirst_scan_filesystem[22m | Starting file scan...[39m[0m
[92m[ DONE ][39m [1mfirst_scan_filesystem[22m
[0m
[   0% ] [90m[1mloading_editor_layout[22m | Started Loading editor (5 steps)[39m[0m
[   0% ] [90m[1mloading_editor_layout[22m | Loading editor layout...[39m[0m
[  16% ] [90m[1mloading_editor_layout[22m | Loading docks...[39m[0m
[92m[ DONE ][39m [1mloading_editor_layout[22m
[0m
exit 0
godot --headless --path . --quit
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

The Legend of the Unbound — boot
Godot version: 4.7.2-stable
Engine.get_version_info(): { "major": 4, "minor": 7, "patch": 2, "hex": 263938, "status": "stable", "build": "official", "hash": "ed1daf0bf001b61586d9930840f2f1394092c079", "timestamp": 0, "string": "4.7.2-stable (official)" }
exit 0
godot --headless --path . tests/scenes/attributes_demo/demo.tscn --quit
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

exit 0
godot --headless --path . --script tests/core/test_attributes.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Attribute tests passed
exit 0
godot --headless --path . --script tests/core/test_derived.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Derived tests passed
exit 0
godot --headless --path . --script tests/core/test_contracts.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Contract stub tests passed
exit 0
Negative control: expected budget temporarily changed from 695 to 694.
godot --headless --path . --script tests/run_all.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

res://tests/core/test_attributes.gd exit 1
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

FAIL at { "source": "res://tests/core/test_attributes.gd", "function": "_initialize", "line": 13 }
Attribute failures: 1
res://tests/core/test_contracts.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Contract stub tests passed
res://tests/core/test_derived.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Derived tests passed
Suites: 3, failures: 1
exit 1
Restored original test.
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
Suites: 3, failures: 0
exit 0
python tools/sim/combat_sim.py
## Duel: hits-to-kill, normal punch (x1.0) vs mirror build, no guard

| level | build | PWR | END | HP | armor | attack | dmg/hit | hits | TTK @0.45s |
|---|---|---|---|---|---|---|---|---|---|
| 1 | นักมวยพลัง (PWR) | 10 | 10 | 190 | 8 | 22 | 21 | 10 | 4.5s |
| 1 | สมดุล | 10 | 10 | 190 | 8 | 22 | 21 | 10 | 4.5s |
| 1 | สายถึก (END) | 10 | 10 | 190 | 8 | 22 | 21 | 10 | 4.5s |
| 10 | นักมวยพลัง (PWR) | 32 | 17 | 283 | 38 | 59 | 50 | 6 | 2.7s |
| 10 | สมดุล | 16 | 15 | 237 | 37 | 50 | 43 | 6 | 2.7s |
| 10 | สายถึก (END) | 19 | 38 | 404 | 49 | 49 | 39 | 11 | 5.0s |
| 30 | นักมวยพลัง (PWR) | 63 | 29 | 429 | 104 | 148 | 97 | 5 | 2.2s |
| 30 | สมดุล | 30 | 29 | 363 | 104 | 130 | 85 | 5 | 2.2s |
| 30 | สายถึก (END) | 31 | 73 | 673 | 126 | 118 | 72 | 10 | 4.5s |
| 50 | นักมวยพลัง (PWR) | 87 | 36 | 526 | 168 | 253 | 138 | 4 | 1.8s |
| 50 | สมดุล | 38 | 37 | 435 | 168 | 222 | 120 | 4 | 1.8s |
| 50 | สายถึก (END) | 40 | 99 | 873 | 199 | 202 | 102 | 9 | 4.0s |
| 100 | นักมวยพลัง (PWR) | 100 | 77 | 839 | 338 | 438 | 163 | 6 | 2.7s |
| 100 | สมดุล | 59 | 59 | 631 | 329 | 403 | 152 | 5 | 2.2s |
| 100 | สายถึก (END) | 100 | 100 | 1000 | 350 | 398 | 145 | 7 | 3.1s |

## Cross-build at level 50 (attacker row vs defender column), hits-to-kill

| attacker \ defender | นักมวยพลัง (PWR) | สมดุล | สายถึก (END) |
|---|---|---|---|
| นักมวยพลัง (PWR) | 4 | 4 | 7 |
| สมดุล | 5 | 4 | 8 |
| สายถึก (END) | 5 | 4 | 9 |

## Strike quality and guard at level 50 (นักมวยพลัง vs สมดุล), damage per hit

| case | dmg |
|---|---|
| glancing | 69 |
| normal | 138 |
| critical | 207 |
| perfect | 275 |
| จระเข้ฟาดหาง x1.8 | 248 |
| normal vs guard .6 | 83 |
| normal vs shield .35 | 48 |

budget(50)=285 budget(100)=695
exit 0
```
## Acceptance
- [x] Three suites run separately and together.
- [x] Deliberate failure returns 1. Restored suite returns 0.
- [x] Local import, boot, demo and simulation.
- [ ] GitHub-hosted job pending remote. Linux installation has not been exercised locally.
## Scope
No interface or game balance changes. Godot generated scenes/boot/boot.gd.uid outside CORE. Left untracked pending lead review.
## Files at 6da4f73
```
 .github/workflows/ci.yml                           | 25 +++++++++++++++
 core/attributes/.gdkeep                            |  0
 {prototype => core}/attributes/attribute_rules.gd  |  0
 .../attributes/attribute_rules.gd.uid              |  0
 .../attributes/character_attributes.gd             |  2 +-
 .../attributes/character_attributes.gd.uid         |  0
 {prototype => core}/attributes/derived_stats.gd    |  0
 .../attributes/derived_stats.gd.uid                |  0
 core/contracts/.gdkeep                             |  0
 {prototype/core => core}/contracts/combat_bus.gd   |  0
 .../core => core}/contracts/combat_bus.gd.uid      |  0
 .../core => core}/contracts/combat_context.gd      |  0
 .../core => core}/contracts/combat_context.gd.uid  |  0
 {prototype/core => core}/contracts/combat_event.gd |  0
 .../core => core}/contracts/combat_event.gd.uid    |  0
 .../contracts/combat_resolver_stub.gd              |  0
 .../contracts/combat_resolver_stub.gd.uid          |  0
 .../core => core}/contracts/combat_result.gd       |  0
 .../core => core}/contracts/combat_result.gd.uid   |  0
 prototype/tests/test_attributes.gd                 | 26 ----------------
 tests/core/.gdkeep                                 |  0
 tests/core/test_attributes.gd                      | 33 ++++++++++++++++++++
 .../tests => tests/core}/test_attributes.gd.uid    |  0
 {prototype/tests => tests/core}/test_contracts.gd  |  0
 .../tests => tests/core}/test_contracts.gd.uid     |  0
 {prototype/tests => tests/core}/test_derived.gd    |  4 +--
 .../tests => tests/core}/test_derived.gd.uid       |  0
 tests/run_all.gd                                   | 36 ++++++++++++++++++++++
 tests/run_all.gd.uid                               |  1 +
 .../scenes/attributes_demo}/demo.gd                |  6 ++--
 .../scenes/attributes_demo}/demo.gd.uid            |  0
 .../scenes/attributes_demo}/demo.tscn              |  2 +-
 32 files changed, 102 insertions(+), 33 deletions(-)
```
