## Quest runner (WP-3.4, quest@1 in docs/13). Tracks started quests step by step, owns the
## story flags, and reports rewards. It does not apply EXP/mastery itself: the caller hands
## `completed`'s rewards to progression (WP-3.1) and mastery (WP-2.6). Flags go to the injected
## emitter's quest_flag_set (CombatBus).
class_name QuestRunner
extends RefCounted

const STEP_TYPES := {"talk": "target", "trial": "trial"}

signal quest_started(quest_id: StringName)
signal step_changed(quest_id: StringName, step_id: StringName)
signal completed(quest_id: StringName, rewards: Dictionary)

var _defs := {}          # quest id -> quest@1 row
var _state := {}         # quest id -> {"step": int, "done": bool}
var _flags := {}         # flag -> Variant
var _emitter: Object

func setup(rows: Array, emitter: Object) -> bool:
	if not _defs.is_empty() or rows.is_empty() or emitter == null or not emitter.has_signal("quest_flag_set"): return false
	var defs := {}
	for row in rows:
		if not valid_def(row) or defs.has(row.id): return false
		defs[StringName(row.id)] = row.duplicate(true)
	_defs = defs
	_emitter = emitter
	return true

func start(quest_id: StringName) -> bool:
	if not _defs.has(quest_id) or _state.has(quest_id): return false
	_state[quest_id] = {"step": 0, "done": false}
	quest_started.emit(quest_id)
	step_changed.emit(quest_id, current_step(quest_id))
	return true

func is_active(quest_id: StringName) -> bool:
	return _state.has(quest_id) and not _state[quest_id].done

func is_completed(quest_id: StringName) -> bool:
	return _state.has(quest_id) and _state[quest_id].done

func current_step(quest_id: StringName) -> StringName:
	if not is_active(quest_id): return &""
	return StringName(_defs[quest_id].steps[_state[quest_id].step].id)

## Player talked to an NPC: advances every active quest whose current step is talk(target).
func notify_talk(npc_id: StringName) -> void:
	_advance_matching("talk", String(npc_id))

## A trial finished (TrialRunner.finished): only a pass advances trial(trial) steps.
func notify_trial(trial_id: StringName, passed: bool) -> void:
	if passed: _advance_matching("trial", String(trial_id))

## Dialogue node actions (dialogue@1 "action"). Supported: "start_quest_step:<step_id>".
## Starts the owning quest if needed and moves it forward to that step (never backward).
## Returns false for unknown or unusable actions.
func apply_action(action: String) -> bool:
	if not action.begins_with("start_quest_step:"): return false
	var step := action.trim_prefix("start_quest_step:")
	var target := &""
	for id in _defs:
		if _step_index(id, step) >= 0 and not is_completed(id):
			if target != &"": return false   # ambiguous between active quests
			target = id
	if target == &"": return false
	var index := _step_index(target, step)
	if not _state.has(target): start(target)
	if _state[target].step > index: return false
	if _state[target].step == index: return true
	_state[target].step = index
	step_changed.emit(target, current_step(target))
	return true

func set_flag(flag: StringName, value: Variant = true) -> void:
	if flag == &"": return
	_flags[flag] = value
	_emitter.emit_signal(&"quest_flag_set", flag, value)

func flag(flag_id: StringName) -> Variant:
	return _flags.get(flag_id)

func _advance_matching(kind: String, value: String) -> void:
	for id in _defs:
		if not is_active(id): continue
		var step: Dictionary = _defs[id].steps[_state[id].step]
		if step.type == kind and step[STEP_TYPES[kind]] == value: _advance(id)

func _advance(id: StringName) -> void:
	var state: Dictionary = _state[id]
	state.step += 1
	if state.step < _defs[id].steps.size():
		step_changed.emit(id, current_step(id))
		return
	state.done = true
	state.step = _defs[id].steps.size()
	var rewards: Dictionary = _defs[id].get("rewards", {}).duplicate(true)
	for f in rewards.get("flags", {}): set_flag(StringName(f), rewards.flags[f])
	completed.emit(id, rewards)

func _step_index(id: StringName, step: String) -> int:
	var steps: Array = _defs[id].steps
	for i in steps.size():
		if steps[i].id == step: return i
	return -1

## SaveGame v2 blocks: "quests" {id: {"step", "done"}} and "flags" {flag: value}.
func save_data() -> Dictionary:
	var quests := {}
	for id in _state: quests[String(id)] = {"step": _state[id].step, "done": _state[id].done}
	var flags := {}
	for f in _flags: flags[String(f)] = _flags[f]
	return {"quests": quests, "flags": flags}

## Atomic; no signals.
func load_data(data: Dictionary) -> bool:
	if _defs.is_empty() or not data.get("quests") is Dictionary or not data.get("flags") is Dictionary: return false
	var state := {}
	for key in data.quests:
		var entry: Variant = data.quests[key]
		if not key is String or not _defs.has(StringName(key)) or not entry is Dictionary: return false
		var step: Variant = entry.get("step")
		var size: int = _defs[StringName(key)].steps.size()
		if not WeaponDef.numeric(step) or floor(step) != step or step < 0 or not entry.get("done") is bool: return false
		if entry.done != (step == size) or step > size: return false
		state[StringName(key)] = {"step": int(step), "done": entry.done}
	var flags := {}
	for key in data.flags:
		var value: Variant = data.flags[key]
		if not key is String or key.is_empty(): return false
		if not (value is bool or value is String or WeaponDef.numeric(value)): return false
		flags[StringName(key)] = value
	_state = state
	_flags = flags
	return true

## quest@1 (docs/13): steps with unique ids of type talk(target) or trial(trial); optional rewards.
static func valid_def(row: Variant) -> bool:
	if not row is Dictionary or row.get("schema") != "quest@1": return false
	if not row.get("id") is String or row.id.is_empty() or not row.get("giver") is String: return false
	if not row.get("steps") is Array or row.steps.is_empty(): return false
	var seen := {}
	for step in row.steps:
		if not step is Dictionary or not step.get("id") is String or step.id.is_empty() or seen.has(step.id): return false
		seen[step.id] = true
		if not STEP_TYPES.has(step.get("type")): return false
		var field: String = STEP_TYPES[step.type]
		if not step.get(field) is String or step[field].is_empty(): return false
	var rewards: Variant = row.get("rewards", {})
	if not rewards is Dictionary: return false
	for key in rewards:
		if key not in ["exp", "mastery", "flags"]: return false
	if rewards.has("exp") and (not WeaponDef.numeric(rewards.exp) or rewards.exp < 0 or floor(rewards.exp) != rewards.exp): return false
	for key in ["mastery", "flags"]:
		if rewards.has(key) and not rewards[key] is Dictionary: return false
	for m in rewards.get("mastery", {}):
		var amount: Variant = rewards.mastery[m]
		if not WeaponDef.numeric(amount) or amount < 0 or floor(amount) != amount: return false
	return true
