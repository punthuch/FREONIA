# Review request — WP-2.6 Skill & mastery logic
- Agent: CLAUDE (CORE role)
- Branch / commit: claude/WP-2.6-skills from origin/main 4df98eb (implementation f9c6668)
- Depends on: WP-1.4 (ActorResources), WP-2.4 (tick pattern). Merges cleanly with claude/WP-2.7-quality-poise (checked with git merge-tree).

## What changed
- `core/skills/skill_progression.gd`: small read interface `class_level()`, `mastery_level(id)`, injected into the executor (future progression/class systems implement it).
- `core/skills/skill_executor.gd` (per actor): `setup(defs, resources, progression)`; `check(id)` returns &"ok" or the first failing reason (unknown_skill, class_level, mastery, cooldown, cost); `can_use(id)`; `use(id)` spends via `ActorResources.spend_many` (atomic), starts the cooldown, returns {skill_id, windup, active, recovery} for ActionStateMachine, or {} with no side effects. Cooldown in ticks at action_hz (4 s = 240) with the shared accumulator pattern.
- `core/mastery/mastery_track.gd`: one mastery line, level 0..mastery_cap. `record_hit(result, skill)` gives +1 xp for a landed, unparried, non-miss hit with a skill of that mastery. xp_to_next = mastery_xp_base + mastery_xp_per_level × level. Emits `leveled_up(id, level)` for each level, including multi-level gains. At the cap, xp is rejected silently.
- Data: `warrior_crocodile_tail` now carries the full docs/03 example (mastery muay_thai, active, cost stamina 15 / mana 0, timing .3/.15/.4, cooldown 4, requires class level 5 / mastery 15, etc.). Rules add `mastery_cap` 100, `mastery_xp_base` 10, `mastery_xp_per_level` 2 (drafts).
- DefRegistry: a skill with `kind` must pass `SkillExecutor.valid_active`; rules must pass `MasteryTrack.valid_rules`.

## Files changed (`git diff --stat origin/main...HEAD`, before this file)
```
 core/mastery/mastery_track.gd                |  55 +++++++++
 core/mastery/mastery_track.gd.uid            |   1 +
 core/skills/skill_executor.gd                |  97 +++++++++++++++
 core/skills/skill_executor.gd.uid            |   1 +
 core/skills/skill_progression.gd             |  10 ++
 core/skills/skill_progression.gd.uid         |   1 +
 core/weapons/def_registry.gd                 |   2 +
 data/defs/rules/combat_rules.json            |   5 +-
 data/defs/skills/warrior_crocodile_tail.json |   2 +-
 tests/core/test_skills.gd                    | 169 +++++++++++++++++++++++++++
 tests/core/test_skills.gd.uid                |   1 +
 11 files changed, 342 insertions(+), 2 deletions(-)
```
`git diff --check` exit 0

## Tests run (exact commands + output + exit code)
Godot 4.7.2 console, APPDATA=$TEMP, PYTHONUTF8=1. Mirror rows omitted (15 rows, max delta 0).
```
godot --headless --path . --import   (exit 0)
godot --headless --path . --script tests/run_all.gd   (exit 0)
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

res://tests/core/test_action_state.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Action failures: 0
res://tests/core/test_attribute_rules.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Attribute cases: 13, failures: 0
res://tests/core/test_attributes.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Attribute tests passed
res://tests/core/test_combo.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Combo failures: 0
res://tests/core/test_contracts.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Contract stub tests passed
res://tests/core/test_damage.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Damage failures: 0
res://tests/core/test_defense.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Defense failures: 0
res://tests/core/test_derived.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Derived tests passed
res://tests/core/test_resources.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Resource failures: 0
res://tests/core/test_scaling.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Scaling failures: 0
res://tests/core/test_skills.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Skill failures: 0
res://tests/scenes/test_input_wp21.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

WP-2.1 input scene tests passed
res://tests/scenes/test_single_hit.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

CombatResult attacker=player defender=training_dummy hit=true damage=20 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 20 }]
CombatResult attacker=player defender=training_dummy hit=true damage=20 quality=normal parried=false components=[{ "type": &"impact", "element": &"neutral", "amount": 20 }]
Single-hit scene tests passed
res://tests/sim/test_mirror.gd exit 0
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Python source: f201b285135afb978f23fe077a5c73453707ee54
|---|---|---|---|---|---|---|---|---|
Mirror cases: 15, max delta: 0, failures: 0
Suites: 14, failures: 0
```

## Acceptance criteria
- [x] warrior_crocodile_tail per docs/03: 15 STA, 0 MP, 4 s cooldown, class level 5, mastery 15 (test_skills)
- [x] Cooldown boundaries per tick: 239 still cooling, 240 ready; 3.99 s leaves 1 tick (test_skills)
- [x] Insufficient cost: nothing spent, no cooldown, {} returned (test_skills)
- [x] Requirement failures at class level 4 and mastery 14, with no side effects (test_skills)
- [x] Mastery level-up, multi-level signals, cap 100 rejects silently (test_skills)
- [x] Schema rejection cases for active skills and mastery rules (test_skills)

## Out of scope / not touched
scenes/, ui/, game/. Wiring the executor into CombatActor/FSM. Passive skills, max_level of a skill, mastery persistence (save system).

## Open questions / decisions needed (→ docs/06)
- A parried hit gives no mastery xp (treated as "not landed").
- Combo result skills (monkey_sky etc.) have no kind/cost/cooldown yet, so the executor ignores them.

## Update after LEAD rulings (2026-12-13)
- Resource IDs are hp/mp/sta everywhere: skill@1 cost keys are now `sta`/`mp` (crocodile tail data, loader, docs/03, docs/13). Old `stamina`/`mana` keys are rejected; `SkillExecutor.active_error()` and `DefRegistry.load_error` give a readable reason (e.g. `cost key "stamina" was renamed to "sta"`). Tested in test_skills.
