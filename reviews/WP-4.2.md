# WP-4.2 | Agent: Claude (LEAD, CORE fill-in)
Base claude/WP-4.1-class-resources 3a7b486 (needs its class_resources for a cross-check), branch claude/WP-4.2-skill-trees

## Scope
Skill tree data and unlock rules for Hunter, Sorcerer, Sage and Artisan from the accepted proposal
(docs/proposals/4.0-class-trees.md, docs/06 Q-15). Working English IDs only; no Thai skill names, no secret arts,
no hybrid nodes and no skill@1 numbers until the owner answers Q-15 items 3 to 5.

## Changed files
- core/classes/skill_tree.gd (SkillTree) and tests/core/test_skill_tree.gd
- data/defs/skill_trees/tree_{hunter,sorcerer,sage,artisan}.json (skill_tree@1; 19/16/15/14 nodes, 3 branches each)
- docs/13: skill_tree@1 schema and SkillTree API; docs/06: Q-17

## Commands run + exact output
~~~
godot --headless --path . --import
godot --headless --path . --script tests/core/test_skill_tree.gd
SkillTree failures: 0
godot --headless --path . --script tests/run_all.gd
Suites: 38, failures: 0
~~~
A copy of the suite with one expectation changed failed it, so the checks run.

## Acceptance
Rank gates tiers, class level, per-node mastery, prerequisite chains, unknown rank and bad state types, file-order
unlock list, branch tier, specialization branches, node() copies, 21 invalid-tree cases with readable errors, six
ranks required. Data: four trees, one per class with a class resource, three branches, unique prefixed ids, no
label_key yet, every node reachable, a T1 node in each branch at level 1, every branch reaches tier 4.

## Contract changes
None in core/contracts.

## Open questions
docs/06 Q-17 (no points, tier numbers, prerequisites, specialization depth) and Q-15 items 3 to 5.

## Next step
Owner names skills (Q-15.4) → label_keys; then skill@1 rows with costs in the class resources (WP-4.1) and
loadouts/teachers/trials per class. Cursor: a skill tree UI can read SkillTree.check() reasons.
