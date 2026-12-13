# Review request — WP-3.2 Class, Teacher and Trial logic
- Agent: CLAUDE (CORE role)
- Branch: claude/WP-3.2-class-trial, **stacked on claude/WP-3.1-progression** (needs LevelTrack). Merge WP-3.1 first; the PR diff against main then shows only this WP.

## What changed
- `core/trials/trial_runner.gd` (TrialRunner): runs one trial@1 from docs/13. Counts matching `combat_event` payloads to `count` within `time_limit` (0 = none); `finished(trial_id, passed)`; restart resets progress; `abandon()`. Filter keys: parried, hit, broke_poise (bool) and quality, defender, attacker, skill (string). Unknown keys are rejected at load.
- `core/classes/class_book.gd` (ClassBook): one active class; `switch_to` keeps every earned class level and EXP; a never-studied class starts at 1 (docs/01). Class EXP goes to the active class only, on the "class" curve (1–50). Teachers (`teacher@1`) teach their class once `requires_trials` are passed. Save/atomic load ("classes" block).
- Data: `trial_parry_3` exactly as docs/13; `class_warrior` (`class@1`: id, label_key, loadout); `npc_teacher_warrior` (`teacher@1`: class, requires_trials [], trials [trial_parry_3]). No lore or names beyond docs/07 and docs/13 ids.

## Files changed (vs claude/WP-3.1-progression)
```
 core/classes/class_book.gd                  | 100 +++++++++++++++++++
 core/classes/class_book.gd.uid              |   1 +
 core/trials/trial_runner.gd                 |  81 +++++++++++++++
 core/trials/trial_runner.gd.uid             |   1 +
 data/defs/classes/class_warrior.json        |   1 +
 data/defs/teachers/npc_teacher_warrior.json |   1 +
 data/defs/trials/trial_parry_3.json         |   1 +
 tests/core/test_class_trial.gd              | 150 ++++++++++++++++++++++++++++
 tests/core/test_class_trial.gd.uid          |   1 +
 9 files changed, 337 insertions(+)
```
`git diff --check` exit 0

## Tests (Godot 4.7.2 headless, APPDATA=$TEMP)
```
godot --headless --path . --import   (exit 0)
godot --headless --path . --script tests/run_all.gd   (exit 0)
res://tests/assets/test_placeholder_assets.gd exit 0
Placeholder asset checks, failures: 0
res://tests/core/test_action_state.gd exit 0
Action failures: 0
res://tests/core/test_attribute_rules.gd exit 0
Attribute cases: 13, failures: 0
res://tests/core/test_attributes.gd exit 0
Attribute tests passed
res://tests/core/test_auto_attack.gd exit 0
Auto-attack failures: 0
res://tests/core/test_class_trial.gd exit 0
Class/trial failures: 0
res://tests/core/test_combo.gd exit 0
Combo failures: 0
res://tests/core/test_contracts.gd exit 0
Contract stub tests passed
res://tests/core/test_damage.gd exit 0
Damage failures: 0
res://tests/core/test_defense.gd exit 0
Defense failures: 0
res://tests/core/test_derived.gd exit 0
Derived tests passed
res://tests/core/test_enemy_brain.gd exit 0
Enemy AI failures: 0
res://tests/core/test_poise.gd exit 0
Poise failures: 0
res://tests/core/test_progression.gd exit 0
Progression failures: 0
res://tests/core/test_quality.gd exit 0
Quality failures: 0
res://tests/core/test_resources.gd exit 0
Resource failures: 0
res://tests/core/test_scaling.gd exit 0
Scaling failures: 0
res://tests/core/test_skills.gd exit 0
Skill failures: 0
res://tests/scenes/test_input_wp21.gd exit 0
WP-2.1 input scene tests passed
res://tests/scenes/test_player_controller_wp22.gd exit 0
WP-2.2 player controller tests passed
res://tests/scenes/test_single_hit.gd exit 0
Single-hit scene tests passed
res://tests/sim/test_mirror.gd exit 0
Mirror cases: 15, max delta: 0, failures: 0
Suites: 22, failures: 0
```

## Acceptance
- [x] "parry 3 times": only parried hits on the player count; pass on the 3rd; nothing after finishing (test_class_trial)
- [x] Time limit: running at 89.99 s, failed at 90 s; restart and abandon (test_class_trial)
- [x] Switching classes preserves levels and EXP; new class at 1; EXP to the active class only (test_class_trial)
- [x] Teacher gating by required trials; unknown class rejected (test_class_trial)
- [x] Save/load round trip, 5 invalid saves rejected; schema rejection for trials, classes, teachers (test_class_trial)

## Open questions (new schemas → docs/13 by LEAD)
- `class@1` and `teacher@1` are new minimal schemas; please add them to docs/13 or adjust.
- `requires_trials` for the warrior teacher is empty (the first class needs no trial). trial_parry_3 is listed under `trials` and unlocks loadout slot 3 (WP-3.3).
- Class rank (ศิษย์ใหม่ → ปรมาจารย์) source is not defined yet. Loadout.refresh takes the rank as input.

## Update after LEAD ruling (2026-12-13)
- class@1 and teacher@1 approved and documented in docs/13 (with the trial@1 filter keys), placed apart from the loadout example so this merges cleanly with WP-3.3.
