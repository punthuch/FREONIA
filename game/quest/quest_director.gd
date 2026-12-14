## WP-3.9 scene glue for the teacher quest: owns the QuestRunner, TalkDirector and the trial
## that the current quest step needs, and the quest UI (DialogueBox, InteractPrompt,
## QuestTracker). Talking to an NPC opens the dialogue of the quest step waiting on that NPC
## (docs/13: read the step before notify_talk). Quest logic stays in core; this only routes.
class_name QuestDirector
extends Node

const QUESTS_DIR := "res://data/content/quests"
const DIALOGUE_DIR := "res://data/content/dialogue"
const TRIALS_DIR := "res://data/defs/trials"
const TEACHERS_DIR := "res://data/defs/teachers"

## Radius in metres within which the player can talk to an NPC.
@export var talk_radius: float = 2.5
@export var player_path: NodePath = NodePath("../Player")
@export var test_disable_input: bool = false

## C-01: a quest trial was passed (SkillCaster unlocks trial-gated loadout slots).
signal trial_passed(trial_id: StringName)

var quests: QuestRunner
var talk: TalkDirector
var trial: TrialRunner
var dialogue_box: DialogueBox
var prompt: InteractPrompt
var tracker: QuestTracker
var nearby_npc: StringName = &""

var _player: Node3D
var _bus: Node
var _quest_rows: Array = []
var _trial_rows := {}        # trial id -> trial@1 row
var _npc_keys := {}          # npc id -> label key


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_bus = get_node_or_null("/root/CombatBus")
	if _bus == null:
		push_error("QuestDirector: CombatBus autoload missing")
		return
	_quest_rows = _read_dir(QUESTS_DIR)
	for row in _read_dir(TRIALS_DIR):
		_trial_rows[String(row.id)] = row
	for row in _read_dir(TEACHERS_DIR):
		_npc_keys[String(row.id)] = String(row.get("label_key", row.id))
	quests = QuestRunner.new()
	if not quests.setup(_quest_rows, _bus):
		push_error("QuestDirector: QuestRunner.setup failed")
		return
	talk = TalkDirector.new()
	talk.setup(quests, _quest_rows, _read_dir(DIALOGUE_DIR))
	quests.step_changed.connect(_on_step_changed)
	_bus.combat_event.connect(_on_combat_event)
	_build_ui()


func _physics_process(delta: float) -> void:
	if trial != null and trial.status == &"running":
		trial.tick(delta)
	_update_nearby()
	if not test_disable_input and InputMap.has_action(&"interact") and Input.is_action_just_pressed(&"interact"):
		interact()


## Talk to the NPC in range. Returns true if a dialogue opened.
func interact() -> bool:
	if nearby_npc == &"" or talk == null or dialogue_box.is_open():
		return false
	var runner := talk.talk_to(nearby_npc)
	if runner == null:
		return false
	var speakers := {}
	for id in _npc_keys:
		speakers[id] = _npc_keys[id]
	return dialogue_box.open(runner, speakers)


## The trial row the given quest step runs, or {} for a talk step.
func trial_for_step(quest_id: StringName, step_id: StringName) -> Dictionary:
	for q in _quest_rows:
		if StringName(q.id) != quest_id:
			continue
		for s in q.steps:
			if StringName(s.id) == step_id and s.type == "trial":
				return _trial_rows.get(String(s.trial), {})
	return {}


func _on_step_changed(quest_id: StringName, step_id: StringName) -> void:
	var row := trial_for_step(quest_id, step_id)
	if row.is_empty():
		return
	if trial != null and trial.status == &"running":
		trial.abandon()
	trial = TrialRunner.new()
	if not trial.start(row):
		trial = null
		return
	trial.finished.connect(_on_trial_finished)
	tracker.bind_trial(trial)


func _on_trial_finished(trial_id: StringName, passed: bool) -> void:
	quests.notify_trial(trial_id, passed)
	if passed:
		trial_passed.emit(trial_id)
	if not passed:
		# A failed timed trial restarts so the player can try again.
		var row: Dictionary = _trial_rows.get(String(trial_id), {})
		trial = TrialRunner.new()
		if not row.is_empty() and trial.start(row):
			trial.finished.connect(_on_trial_finished)
	tracker.bind_trial(trial if trial != null and trial.status == &"running" else null)


func _on_combat_event(event: CombatEvent) -> void:
	if trial != null and trial.status == &"running":
		trial.on_combat_event(event)


func _update_nearby() -> void:
	var best: StringName = &""
	var best_dist := talk_radius
	if _player != null:
		for npc in get_tree().get_nodes_in_group(&"npc"):
			if not (npc is Node3D):
				continue
			var d := (npc as Node3D).global_position.distance_to(_player.global_position)
			if d <= best_dist:
				best_dist = d
				best = StringName(npc.get("npc_id"))
	if best == nearby_npc:
		return
	nearby_npc = best
	if best == &"" or dialogue_box.is_open():
		prompt.hide_prompt()
	else:
		prompt.show_for(best, _npc_keys.get(String(best), String(best)))


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "QuestUI"
	layer.layer = 20
	add_child(layer)
	tracker = QuestTracker.new()
	tracker.name = "QuestTracker"
	tracker.position = Vector2(16, 48)
	layer.add_child(tracker)
	tracker.bind(quests, _quest_rows, _trial_rows.values(), _npc_keys, _bus)
	prompt = InteractPrompt.new()
	prompt.name = "InteractPrompt"
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.position.y -= 160
	layer.add_child(prompt)
	dialogue_box = DialogueBox.new()
	dialogue_box.name = "DialogueBox"
	dialogue_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_box.custom_minimum_size = Vector2(560, 0)
	dialogue_box.position = Vector2(-280, -150)
	layer.add_child(dialogue_box)
	dialogue_box.closed.connect(func(_id: StringName) -> void: nearby_npc = &"")


func _read_dir(path: String) -> Array:
	var out: Array = []
	for file in DirAccess.get_files_at(path):
		if not file.ends_with(".json"):
			continue
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.path_join(file)))
		if row is Dictionary:
			out.append(row)
	return out
