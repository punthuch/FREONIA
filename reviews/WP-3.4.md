# Review request — WP-3.4 Quest runner + Dialogue runner
- Agent: CLAUDE (CORE role)
- Branch: claude/WP-3.4-quest-dialogue from origin/main 0da1f48

## What changed
- `core/quests/quest_runner.gd` (QuestRunner, quest@1 as in docs/13): `start`, `notify_talk(npc)`, `notify_trial(trial, passed)` (only a pass advances), `apply_action("start_quest_step:<step>")` from dialogue (starts the quest if needed, moves forward only, refuses an ambiguous step id), `set_flag` (stored and emitted as `CombatBus.quest_flag_set`), `completed(id, rewards)`. Reward flags are applied here; reward EXP/mastery are reported for the caller to hand to progression and mastery. Save/atomic load for the "quests" and "flags" blocks.
- `core/dialogue/dialogue_runner.gd` (DialogueRunner, dialogue@1 as in docs/13): `start`, `current()` (keys only), `advance`, `choose(i)`; signals `node_entered`, `action_requested`, `flag_requested`, `finished`. Validation: unique node ids, every `next` exists, text keys are upper-case localization keys, choice nodes have no `next`.
- No new schemas: both follow the docs/13 examples. Supported step types: talk(target), trial(trial). Supported action: start_quest_step:<step_id>. Quest/dialogue content files stay with LEAD (WP-3.8); tests use the docs/13 examples inline.

## Files changed
```
 core/dialogue/dialogue_runner.gd      |  93 ++++++++++++++++++++
 core/dialogue/dialogue_runner.gd.uid  |   1 +
 core/quests/quest_runner.gd           | 158 ++++++++++++++++++++++++++++++++++
 core/quests/quest_runner.gd.uid       |   1 +
 tests/core/test_quest_dialogue.gd     | 140 ++++++++++++++++++++++++++++++
 tests/core/test_quest_dialogue.gd.uid |   1 +
 6 files changed, 394 insertions(+)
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
res://tests/core/test_quality.gd exit 0
Quality failures: 0
res://tests/core/test_quest_dialogue.gd exit 0
Quest/dialogue failures: 0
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
Suites: 21, failures: 0
```

## Acceptance
- [x] Full warrior_first_lesson flow: dialogue choice sets a flag on the bus, n3 starts the trial step, a failed or other trial is ignored, a pass moves to report, talking to the teacher completes with rewards and the reward flag (test_quest_dialogue)
- [x] No repeats, never backward, ambiguous action refused (test_quest_dialogue)
- [x] Save/load round trip, 6 invalid saves rejected (test_quest_dialogue)
- [x] 12 quest and 11 dialogue schema rejections (test_quest_dialogue)

## Open questions
- Should docs/13 list the supported step types and dialogue actions? I left docs/13 alone here to avoid conflicts with the WP-3.2/3.3 doc edits.

## Update after LEAD ruling (2026-12-13)
- docs/13 now lists the supported quest step types, rewards and dialogue actions (merged latest main first).
