# WP-4.B | Agent: Claude (LEAD, CORE fill-in)
Base claude/WP-4.2-skill-trees a0f9a00 (stacked only to keep docs/06 appends in order), branch claude/WP-4.B-bosses

## Scope
Boss mechanics core for P4: HP-threshold phases, phase transition hold, enrage, phase-driven enemy actions, and the
offline schedule for อสูรเจ้าถิ่น (SYS_WORLD_BOSS). No boss content: which creature and where is an owner question
(docs/06 Q-18). Tests use a fixture row only.

## Changed files
- core/ai/boss_director.gd (BossDirector), core/ai/world_boss_spawner.gd (WorldBossSpawner)
- core/ai/enemy_brain.gd: additive set_actions(ids, telegraph_sec); nothing else changed
- tests/core/test_boss.gd
- docs/13: optional enemy@1 "boss" block and APIs; docs/06: Q-18

## Commands run + exact output
~~~
godot --headless --path . --import
godot --headless --path . --script tests/core/test_boss.gd
Boss failures: 0
godot --headless --path . --script tests/run_all.gd
Suites: 39, failures: 0
~~~

## Acceptance
15 invalid boss blocks with readable errors, setup once, unset inert, forward-only phases, skip to the deepest
phase, death and bad max ignored, phase damage through attacker_damage_mult for the boss only, transition hold and
its end, enrage counting engaged time only and pausing during transitions, enrage stacking with phase damage and
shortening telegraphs, reset, bad and huge deltas, zero transition. EnemyBrain picks only the phase's actions with the
phase's telegraph. World boss: validation, first-spawn delay to the tick, single spawn while alive, respawn in range,
duplicate kill ignored, same seed gives the same schedule.

## Contract changes
None in core/contracts (uses Q-11 attacker_damage_mult).

## Open questions
docs/06 Q-18: first boss creature, region, Thai name and numbers.

## Next step
Owner picks the first boss. Cursor: a boss node feeds on_health/advance, relays phase actions to EnemyBrain,
skips attacks and ignores poise while transitioning(), shows the announcement from WorldBossSpawner.spawned.
