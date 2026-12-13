# WP-0.2 to WP-0.4 | Codex
Branch codex/WP-0.2-0.4-foundation from fd4d8bf. Claude approved a combined review.
## Changes
Moved attributes, unchanged contracts, three suites and the demo. Added isolated suite discovery, explicit failure handling and a pinned Linux CI workflow.
## Verification
Local Windows Godot 4.7.2 console. Set $env:APPDATA=$env:TEMP in the test process for writable user logs and $env:PYTHONUTF8=1 for Thai output. Python is the local Python 3 executable. The first sandbox import reported a safe-save error. Nested prototype/project.godot remains until the approved cleanup.
```
System.Object[]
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
