# WP-4.3 | Agent: Claude (LEAD, CORE fill-in)
Base origin/main d8271e8, branch claude/WP-4.3-draft-content

## Scope
The owner said to continue without answering Q-15 items 3–5 and Q-18, so LEAD applied its recommended DRAFT
defaults and built the content: draft Thai names for every class-tree node, one tier-6 secret art per class
(unlocked only by a teacher-quest flag), separate firearm and cannon masteries, and a first boss
(ควายป่าคลั่งโซ่ in ทุ่งรวงทอง). Everything is marked DRAFT in docs/06 for the owner to change.

## Changed files
- core/classes/skill_tree.gd: kind secret_art (tier 6, needs requires.flag), optional requires.flag on any node,
  optional label_key (SKILL_*); check() returns flag when state.flags lacks a true flag
- data/defs/skill_trees/tree_{hunter,sorcerer,sage,artisan}.json: label_key on all nodes + one secret_art each
- data/defs/enemies/boss_chained_buffalo.json; data/defs/actions/buffalo_{horn_gore,charge,stomp,chain_lash}.json
- data/content/localization/strings.csv: 68 SKILL_* names + boss name + spawn announcement (append only)
- tests/core/test_skill_tree.gd (secret art + flag rules, 7 more invalid cases, names in CSV, one secret per class)
- tests/core/test_boss_content.gd (new: boss row loads into EnemyBrain, BossDirector, WorldBossSpawner, action FSM)
- docs/06 Q-15/Q-17/Q-18 updated, new Q-19 (name list); docs/13 skill_tree@1 + boss content; proposal status line

## Commands run + exact output
~~~
godot --headless --path . --import
godot --headless --path . --script tests/core/test_skill_tree.gd
SkillTree failures: 0
godot --headless --fixed-fps 60 --path . --script tests/core/test_boss_content.gd
Boss content failures: 0
godot --headless --path . --script tests/run_all.gd
Suites: 41, failures: 0
~~~
Sanity: a copy of test_boss_content with the p3 damage expectation changed to 1.4 printed "FAIL p3 damage" and
"Boss content failures: 1".

## Contract changes
None in core/contracts. skill_tree@1 gains optional fields only (existing rows stay valid).

## Open questions
docs/06 Q-15 (3–5 as drafts), Q-18 (first boss draft), Q-19 (Thai names). The boss uses the muay weapon row for
impact damage until creatures get natural-weapon rows. Teacher quests that set the secret-art flags are not written.

## Next step
Owner reviews names and the boss. Cursor: show label_key names in the skill tree UI; a boss scene can load
boss_chained_buffalo.json with the BossDirector wiring from WP-4.B.
