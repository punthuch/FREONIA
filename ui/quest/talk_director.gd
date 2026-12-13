## WP-3.5 glue: what happens when the player interacts with an NPC. Picks the dialogue of the
## quest step that is waiting on this NPC (read BEFORE notify_talk, docs/13), then reports the talk.
## For a quest not yet started whose giver is this NPC, it opens steps[0].dialogue; that dialogue's
## action starts the quest. Logic stays in QuestRunner; this only routes ids.
class_name TalkDirector
extends RefCounted

var quests: QuestRunner
var _quest_rows: Array = []
var _dialogues := {}      # dialogue id -> dialogue@1 row

func setup(runner: QuestRunner, quest_rows: Array, dialogue_rows: Array) -> bool:
	if runner == null or quest_rows.is_empty(): return false
	quests = runner
	_quest_rows = quest_rows
	for row in dialogue_rows:
		if DialogueRunner.valid_def(row): _dialogues[String(row.id)] = row
	return true

## The dialogue@1 row the player should see when talking to `npc_id` now ({} = nothing to say).
func dialogue_for(npc_id: StringName) -> Dictionary:
	for quest in _quest_rows:
		var id := StringName(quest.id)
		if quests.is_completed(id): continue
		var step: Dictionary = {}
		if quests.is_active(id):
			for s in quest.steps:
				if s.id == String(quests.current_step(id)): step = s
		elif quest.giver == String(npc_id):
			step = quest.steps[0]
		if step.get("type") == "talk" and step.get("target") == String(npc_id) and _dialogues.has(step.get("dialogue", "")):
			return _dialogues[step.dialogue]
	return {}

## Call when the player interacts: returns a ready DialogueRunner wired to the quests
## (actions + flags), already told about the talk, or null when the NPC has nothing to say.
func talk_to(npc_id: StringName) -> DialogueRunner:
	var row := dialogue_for(npc_id)
	if row.is_empty(): return null
	quests.notify_talk(npc_id)
	var runner := DialogueRunner.new()
	if not runner.setup(row): return null
	runner.action_requested.connect(_on_action)
	runner.flag_requested.connect(_on_flag)
	return runner

func _on_action(action: String) -> void: quests.apply_action(action)
func _on_flag(flag: StringName) -> void: quests.set_flag(flag)
