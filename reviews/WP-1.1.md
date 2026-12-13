# WP-1.1 | Codex
Branch codex/WP-1.1-attributes from a1ad569
## Changes
13 named cases. Reject overflow and invalid saves atomically. Strict integer load_data, bounded integral conversion only in load_json. No changed signal for no-ops per Claude.
## Files
```
 core/attributes/character_attributes.gd |  37 +++++++--
 tests/core/test_attribute_rules.gd      | 128 ++++++++++++++++++++++++++++++++
 tests/core/test_attribute_rules.gd.uid  |   1 +
 tests/core/test_attributes.gd           |   2 +-
 4 files changed, 160 insertions(+), 8 deletions(-)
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
Suites: 4, failures: 0
exit 0
```
- [x] Acceptance tests passed locally on Godot 4.7.2.
No contract changes. Awaiting lead review.
