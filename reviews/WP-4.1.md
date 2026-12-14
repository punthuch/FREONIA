# WP-4.1 | Agent: Claude (LEAD, CORE fill-in)
Base origin/main 659659b, branch claude/WP-4.1-class-resources

## Scope
Owner approved the P4 class tree proposal and the element cycle on 2026-12-14. This WP records that and adds the class
resources for Hunter, Sorcerer, Sage and Artisan (SYS_CLASS_RES). The Warrior's จิตนักรบ is Codex's WP-4.C
(FightingSpirit) and is not touched here; ClassResource uses the same API shape (setup, on_combat_event, spend,
advance, revive, resource_changed) so the scene can relay both the same way.

## Changed files
- core/resources/class_resource.gd (ClassResource) and tests/core/test_class_resource.gd
- data/defs/class_resources/{hunter_instinct,sorcerer_mystic,sage_essence,artisan_mechanical}.json (class_resource@1)
- data/content/localization/strings.csv: RES_* labels from docs/03 (appended)
- docs/06: Q-12 closed, Q-15 approved (1 and 2; 3 to 5 open), new Q-16 for resource drafts
- docs/13: class_resource@1 schema and ClassResource API (data schemas section)
- docs/proposals/4.0-class-trees.md: status ACCEPTED

## Commands run + exact output
~~~
godot --headless --path . --import
godot --headless --path . --script tests/core/test_class_resource.gd
ClassResource failures: 0
godot --headless --path . --script tests/run_all.gd
Suites: 37, failures: 0
~~~
A copy of the suite with two expectations changed failed both, so the checks run.

## Acceptance
Invalid rules rejected (schema, non-integer or negative numbers, unknown gain keys, decay and regen together), setup
once, owner filtering, once per event instance, critical qualities, break, element hits counted once, reactions only
for their owner (also wired to the real ReactionDetector), parry, struck interrupting meditation, decay delay and
restart, still-only regen with delay, constant regen, cap, atomic spend, death freeze, revive, huge and invalid delta,
irregular frame times equal fixed steps.

## Contract changes
None in core/contracts. docs/13 gains a data schema section only.

## Open questions
docs/06 Q-16 (resource identities and numbers). Q-15 items 3 to 5 (secret arts, Thai skill names, firearm mastery).

## Next step
Cursor: one ClassResource per non-warrior actor, relay CombatBus combat_event/combo_triggered/actor_died,
ReactionDetector.reaction_triggered, movement state and resource_changed. Skill costs in these resources come with the
skill tree data (next P4 core WP).
