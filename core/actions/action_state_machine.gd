class_name ActionStateMachine
extends RefCounted

const Rounding = preload("res://core/math/rounding.gd")
const PHASES := [&"windup", &"active", &"recovery"]
var _actions := {}
var _actor: StringName
var _resources: Object
var _events: Object
var _hz: int
var _window: int
var _phase: StringName = &"idle"
var _action: StringName = &""
var _queued: StringName = &""
var _left: int = 0
var _elapsed: float = 0.0

func setup(actor: StringName, resources: Object, emitter: Object, rules: Dictionary, rows: Array) -> bool:
	if not _actions.is_empty() or rows.is_empty(): return false
	if resources == null or not resources.has_method("spend_many"): return false
	if emitter == null or not emitter.has_signal("action_phase_changed"): return false
	for key in ["action_hz", "buffer_ticks"]:
		if not WeaponDef.numeric(rules.get(key)) or rules[key] < 0 or floor(rules[key]) != rules[key]: return false
	if rules.action_hz <= 0: return false
	var pending := {}
	for row in rows:
		if not row is Dictionary or row.get("schema") != "action@2": return false
		for key in ["id", "family"]:
			if not row.get(key) is String or row[key].is_empty(): return false
		if pending.has(row.id) or not row.get("cost") is Dictionary: return false
		for key in ["tags", "cancel_into"]:
			if not row.get(key) is Array: return false
			for entry in row[key]:
				if not entry is String: return false
		var action: Dictionary = row.duplicate(true)
		for key in PHASES:
			if not WeaponDef.numeric(row.get(key)) or row[key] < 0: return false
			action[key] = maxi(1, Rounding.round_away(row[key] * rules.action_hz))
		for key in row.cost:
			var amount: Variant = row.cost[key]
			if key not in ["mp","sta"] or not WeaponDef.numeric(amount) or amount < 0 or floor(amount) != amount: return false
			action.cost[key] = int(amount)
		pending[row.id] = action
	_actions = pending
	_hz = int(rules.action_hz)
	_window = int(rules.buffer_ticks)
	_actor = actor
	_resources = resources
	_events = emitter
	return true

func phase() -> StringName:
	return _phase

## contract (WP-2.8): ticks elapsed in the current phase; 0 on the tick a phase is entered and while idle.
func phase_tick() -> int:
	return 0 if _phase == &"idle" else phase_length_ticks() - _left

## contract (WP-2.8): total ticks of the current phase from ActionDef data; 0 while idle.
func phase_length_ticks() -> int:
	return 0 if _phase == &"idle" else int(_actions[_action][_phase])

## contract (WP-2.8): id of the running action; &"" while idle.
func action_id() -> StringName:
	return &"" if _phase == &"idle" else _action

func can_cancel_into(id: StringName) -> bool:
	if not _actions.has(id) or _phase not in [&"windup", &"recovery"]: return false
	var target: Dictionary = _actions[id]
	if "dodge" in target.tags: return true
	var allowed: Array = _actions[_action].cancel_into
	return _phase == &"recovery" and (String(id) in allowed or target.family in allowed)

func buffer(id: StringName) -> void:
	if _phase == &"recovery" and _left <= _window and _actions.has(id):
		_queued = id

func start(id: StringName) -> bool:
	if not _actions.has(id): return false
	if _phase != &"idle" and not can_cancel_into(id):
		buffer(id)
		return false
	if not _resources.spend_many(_actions[id].cost): return false
	_queued = &""
	_action = id
	_enter(&"windup")
	return true

func _enter(next: StringName) -> void:
	var changed := _phase != next
	_phase = next
	_left = 0 if next == &"idle" else _actions[_action][next]
	if changed: _events.emit_signal(&"action_phase_changed", _actor, _action, next)

func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0: return
	_elapsed += delta * _hz
	var steps := floori(_elapsed + 1e-9)
	_elapsed = maxf(0, _elapsed - steps)
	while steps > 0 and _phase != &"idle":
		var consumed := mini(steps, _left)
		steps -= consumed
		_left -= consumed
		if _left > 0: break
		match _phase:
			&"windup": _enter(&"active")
			&"active": _enter(&"recovery")
			&"recovery":
				var pending := _queued
				_queued = &""
				_enter(&"idle")
				if pending != &"" and _phase == &"idle": start(pending)
