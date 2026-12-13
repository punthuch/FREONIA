# WP-3.8 Warrior teacher quest and trial data (LEAD)

## Content
- Teacher: `npc_teacher_warrior` = ครูมวย, at ลานฝึกมวยประจำหมู่บ้าน (`LOC_TRAINING_YARD`). It is a generic village setting with no main-story plot and no real names.
- Quest `warrior_first_lesson` (`data/content/quests/`) has 4 lessons, each opened by a talk step with its own dialogue:
  1. Basic punches: `trial_punch_basic_5`, 5 landed `basic` hits on `training_dummy`, no time limit.
  2. Parry practice: `trial_parry_3` (existing), 3 parries within 90 s.
  3. First combo: `trial_combo_monkey_sky`, 1 landed `warrior_monkey_sky` hit on the dummy.
  4. Final spar: `trial_spar_dummy`, break the dummy's poise within 120 s.
  5. Report back. Rewards are unchanged from docs/13: 120 EXP, muay_thai +5, flag `learned_basic_muay`.
- 5 dialogues (`data/content/dialogue/dlg_warrior_lesson_*.json`) and `data/content/localization/strings.csv` (`keys,th,en`, Thai primary). That is 22 keys, each with Thai and English.
- The teacher's offered trials are now all 4. `requires_trials` is still empty.

## Schema additions (docs/13)
These are optional `label_key` on quest@1 and trial@1, and optional `dialogue` on talk steps. Current validators already accept them, so no code changed.

## Needs SCENE (Cursor)
- `combat_actor.gd` always sets `ctx.skill_id = &"basic"`. Lesson 3 only passes once a combo hit reports `skill_id = warrior_monkey_sky`.
- Pick the dialogue from the current talk step before `notify_talk`. Start a TrialRunner when the step becomes a trial step, and restart it after a fail.
- Dialogue text mentions the draft counts (5 punches, 3 parries). If the data changes, update the strings.

## Tests
`tests/core/test_warrior_lessons.gd`: every trial/dialogue/quest file is valid and its id matches its file name. The CSV has a header, unique keys, and Thai+EN for every key. All references resolve: trials offered, dialogue per talk step, every dialogue used, every text key present, action steps exist, actor ids match the arena, and the combo skill matches `muay_monkey_sky`. The whole quest is played with QuestRunner + DialogueRunner + TrialRunner, covering misses and wrong-direction hits, the parry and spar time-limit fail with retry, a jab not counting as the combo, and completion with rewards.

```
godot --headless --path . --script tests/core/test_warrior_lessons.gd → Warrior lessons failures: 0
godot --headless --path . --script tests/run_all.gd                   → Suites: 27, failures: 0 (exit 0)
```
