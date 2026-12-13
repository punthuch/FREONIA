## WP-3.5: on-screen quest tracker. One line per active quest: its title and the current
## objective ("talk to X" or the trial with its progress). Driven only by QuestRunner signals,
## the bound TrialRunner and CombatBus.combat_event (progress refresh). Text is keys + tr().
class_name QuestTracker
extends VBoxContainer

var quests: QuestRunner
var trial: TrialRunner
var _rows := {}           # quest id -> quest@1 row
var _trials := {}         # trial id -> trial@1 row
var name_keys := {}       # npc id -> label key
var lines := {}           # quest id -> Label
var last_completed: StringName = &""

func bind(runner: QuestRunner, quest_rows: Array, trial_rows: Array, npc_keys: Dictionary = {}, bus: Object = null) -> void:
	quests = runner
	for q in quest_rows: _rows[StringName(q.id)] = q
	for t in trial_rows: _trials[String(t.id)] = t
	name_keys = npc_keys
	runner.quest_started.connect(_on_quest)
	runner.step_changed.connect(_on_step)
	runner.completed.connect(_on_completed)
	if bus == null: bus = get_node_or_null("/root/CombatBus") if is_inside_tree() else null
	if bus != null and bus.has_signal("combat_event"): bus.combat_event.connect(_on_combat)
	refresh()

## The TrialRunner of the current trial step, so progress can be shown (null to clear).
func bind_trial(runner: TrialRunner) -> void:
	trial = runner
	refresh()

func objective_text(quest_id: StringName) -> String:
	var step_id := String(quests.current_step(quest_id))
	for s in _rows[quest_id].steps:
		if s.id != step_id: continue
		if s.type == "talk":
			return tr("UI_OBJ_TALK").format({"npc": tr(name_keys.get(s.target, s.target))})
		var t: Dictionary = _trials.get(s.trial, {})
		var total := int(t.get("condition", {}).get("count", 0))
		var done := trial.progress if trial != null and trial.trial_id == StringName(s.trial) else 0
		return tr("UI_OBJ_TRIAL").format({"trial": tr(t.get("label_key", s.trial)), "count": done, "total": total})
	return ""

func refresh() -> void:
	if quests == null: return
	for id in _rows:
		var active := quests.is_active(id)
		if active and not lines.has(id):
			var label := Label.new()
			label.name = String(id)
			label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # already translated
			add_child(label)
			lines[id] = label
		if not active and lines.has(id):
			lines[id].queue_free()
			lines.erase(id)
		if active:
			lines[id].text = "%s: %s" % [tr(_rows[id].get("label_key", String(id))), objective_text(id)]

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED: refresh()

func _on_quest(_id: StringName) -> void: refresh()
func _on_step(_id: StringName, _step: StringName) -> void: refresh()
func _on_completed(id: StringName, _rewards: Dictionary) -> void:
	last_completed = id
	refresh()
## Deferred so the trial runner has counted the event first.
func _on_combat(_event: CombatEvent) -> void: refresh.call_deferred()
