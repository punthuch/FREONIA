# WP-3.5 Dialogue UI, quest tracker and interact prompt (reassigned from SCENE to Claude)

## Scope
All work is in ui/dialogue/ and ui/quest/, plus 5 `UI_*` keys added at the end of strings.csv. The branch includes the merge of WP-3.8 for the teacher data. Nothing in scenes/arena or game/player changed, and project.godot is untouched.

- `TalkDirector` (`ui/quest/talk_director.gd`) handles an interact with an NPC. It picks the dialogue of the quest step waiting on that NPC before `notify_talk` (docs/13). For an unstarted quest it uses the giver's steps[0].dialogue. It wires the runner's actions to `QuestRunner.apply_action` and its flags to `set_flag`. It returns null when the NPC has nothing to say.
- `DialogueBox` (`ui/dialogue/dialogue_box.gd`) shows the speaker name, the line, choice buttons and a continue button. The `interact` action advances. Only one dialogue is open at a time, and it emits `closed(id)`.
- `QuestTracker` (`ui/quest/quest_tracker.gd`) shows one line per active quest as title plus objective. The objective is "talk to X" or the trial name with (n/total). It refreshes from QuestRunner signals and, deferred, from `CombatBus.combat_event`, and re-renders on a language change.
- `InteractPrompt` (`ui/quest/interact_prompt.gd`) shows "[G] คุยกับครูมวย". The key is read from the InputMap.

All text is localization keys and `tr()`. The UI never runs quest or combat rules.

## Needs SCENE (Cursor)
- An NPC interact area should call `prompt.show_for` / `hide_prompt`, and on `interact` call `box.open(director.talk_to(npc))`.
- Start a TrialRunner when a step becomes a trial step, forward CombatBus to it, and call `tracker.bind_trial`.

## Tests
`tests/scenes/test_dialogue_ui_wp35.gd` plays the teacher's first dialogue through the UI. It covers:
- the speaker, the translated line, the continue and choice buttons, and that the choice flag reaches QuestRunner;
- the action starting the punch lesson;
- the tracker showing `บทเรียนจากครูมวย: ออกหมัดเข้าเป้า (0/5)` and counting to 2/5 and then 5/5 via CombatBus, followed by the talk objective;
- the en switch giving `Lessons from the Muay Teacher: Talk to Muay Teacher`;
- the parry dialogue being picked correctly, one dialogue at a time, completion removing the line, a stranger NPC, and the interact prompt.

```
godot --headless --path . --import
godot --headless --path . --script tests/scenes/test_dialogue_ui_wp35.gd → Dialogue UI failures: 0
godot --headless --path . --script tests/run_all.gd                     → Suites: 30, failures: 0 (exit 0)
```
