## Enemy decision logic (WP-2.9, decision half). Pure RefCounted, tick-based at action_hz.
## The scene node feeds perception each physics tick and acts on the returned decision:
## move toward the target when `chase`, face it when `face`, and start `start_action` on the
## enemy's ActionStateMachine. Telegraphs are committed: once started, the attack follows
## unless the enemy dies, is staggered (poise break) or loses the target.
class_name EnemyBrain
extends RefCounted

const STATES: Array[StringName] = [&"idle", &"watch", &"chase", &"telegraph", &"attack", &"stagger", &"dead"]

signal state_changed(state: StringName)
signal telegraph_started(action_id: StringName, ticks: int)

var state: StringName = &"idle"
var enemy_id: StringName = &""
var _actions: Array[StringName] = []
var _aggro: float = 0.0
var _reach: float = 0.0
var _telegraph_ticks: int = 0
var _mobile: bool = true
var _attacks: bool = true
var _rng: RandomNumberGenerator
var _hz: int = 0
var _elapsed: float = 0.0
var _left: int = 0
var _chosen: StringName = &""

func setup(row: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> bool:
	if _hz > 0 or rng == null or not valid_def(row): return false
	var hz: Variant = rules.get("action_hz")
	if not WeaponDef.numeric(hz) or hz <= 0 or floor(hz) != hz: return false
	enemy_id = StringName(row.id)
	for id in row.actions: _actions.append(StringName(id))
	_aggro = row.ai.aggro_range
	_reach = row.ai.attack_range
	_mobile = row.ai.get("mobile", true)
	_attacks = row.ai.get("attacks_enabled", true)
	_hz = int(hz)
	_telegraph_ticks = maxi(1, roundi(row.ai.telegraph * _hz))
	_rng = rng
	return true

## Perception per tick: own liveness, target liveness, distance (metres), whether the FSM is idle,
## and whether this enemy is in a poise break. Returns {state, chase, face, start_action}.
func update(delta: float, alive: bool, target_alive: bool, distance: float, fsm_idle: bool,
		staggered: bool = false) -> Dictionary:
	if _hz <= 0: return _decision(&"")
	var steps := 0
	if is_finite(delta) and delta > 0:
		_elapsed += delta * _hz
		steps = floori(_elapsed + 1e-9)
		_elapsed = maxf(0, _elapsed - steps)
	if not alive:
		_enter_state(&"dead")
		return _decision(&"")
	if staggered:
		_enter_state(&"stagger")
		return _decision(&"")
	var sees := target_alive and is_finite(distance) and distance >= 0 and distance <= _aggro
	if not sees:
		_enter_state(&"idle")
		return _decision(&"")
	if state == &"attack":
		if not fsm_idle: return _decision(&"")
		_enter_state(&"watch")
	if state == &"telegraph":
		_left -= steps
		if _left > 0: return _decision(&"")
		_enter_state(&"attack")
		return _decision(_chosen)
	if _attacks and distance <= _reach and fsm_idle and not _actions.is_empty():
		_chosen = _actions[_rng.randi_range(0, _actions.size() - 1)]
		_left = _telegraph_ticks
		_enter_state(&"telegraph")
		telegraph_started.emit(_chosen, _telegraph_ticks)
		return _decision(&"")
	_enter_state(&"chase" if _mobile and distance > _reach else &"watch")
	return _decision(&"")

## WP-4.B: replace the action list and telegraph (seconds), e.g. on a boss phase change.
## A telegraph already running keeps its chosen action. Returns false and changes nothing if invalid.
func set_actions(ids: Array, telegraph_sec: float) -> bool:
	if _hz <= 0 or ids.is_empty() or not is_finite(telegraph_sec) or telegraph_sec < 0: return false
	var next: Array[StringName] = []
	for id in ids:
		if not (id is String or id is StringName) or String(id).is_empty(): return false
		next.append(StringName(id))
	_actions = next
	_telegraph_ticks = maxi(1, roundi(telegraph_sec * _hz))
	return true

func telegraph_ticks_left() -> int:
	return _left if state == &"telegraph" else 0

func _enter_state(next: StringName) -> void:
	if next == state: return
	state = next
	state_changed.emit(next)

func _decision(action: StringName) -> Dictionary:
	var engaged := state in [&"watch", &"chase", &"telegraph", &"attack"]
	return {"state": state, "chase": state == &"chase", "face": engaged, "start_action": action}

## enemy@1 (docs/13) fields used by the brain. ai.mobile and ai.attacks_enabled are optional (default true).
static func valid_def(row: Dictionary) -> bool:
	if row.get("schema") != "enemy@1" or not row.get("id") is String or row.id.is_empty(): return false
	if not row.get("actions") is Array: return false
	for id in row.actions:
		if not id is String or id.is_empty(): return false
	var ai: Variant = row.get("ai")
	if not ai is Dictionary: return false
	for key in ["aggro_range", "attack_range", "telegraph"]:
		if not WeaponDef.numeric(ai.get(key)) or ai[key] < 0: return false
	if ai.aggro_range <= 0 or ai.attack_range > ai.aggro_range: return false
	for key in ["mobile", "attacks_enabled"]:
		if ai.has(key) and not ai[key] is bool: return false
	return true
