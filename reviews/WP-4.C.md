# WP-4.C | Agent: Codex
Base origin/main 659659b, codex/WP-4.C-spirit
## Changed files
core/resources/fighting_spirit.gd and UID, data/defs/rules/fighting_spirit_rules.json,
tests/core/test_fighting_spirit.gd and UID, docs/13-interfaces.md, reviews/WP-4.C.md
## Commands run + exact output
Godot 4.7.2 console. Import and suite summaries.
~~~
godot --headless --path . --import
exit 0
godot --headless --path . --script tests/core/test_fighting_spirit.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

FightingSpirit failures: 0
exit 0
godot --headless --path . --script tests/run_all.gd
Suites: 37, failures: 0
exit 0
~~~
## Acceptance
Covered owner filtering, hit quality, instance deduplication, parry, combo, break,
cap, signals, atomic spend, death, revive, irregular delta and ticks 299/300/305/306.
## Contract changes
LEAD authorized docs/13 in 6fe726c. No core/contracts changes.
## Open questions
None for standalone logic. Gains and decay are draft values.
## Next step
LEAD review. Cursor relays events and populates broke_poise after G2. No skill costs connected.
