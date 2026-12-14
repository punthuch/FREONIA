## WP-4.1: data-driven class resource for Hunter, Sorcerer, Sage and Artisan (docs/03 SYS_CLASS_RES).
## One instance per actor. Gains come from combat events, combos and reactions; a resource either
## decays after a quiet period or regenerates over time (optionally only while standing still).
## Integer amounts, 60 Hz ticks, deterministic. Numbers are drafts in data/defs/class_resources/.
## C-01 (LEAD 2026-12-14): the Warrior's จิตนักรบ is warrior_spirit here too (res "spirit"); the WP-4.C
## FightingSpirit prototype never reached main and is superseded.
class_name ClassResource
extends RefCounted

signal resource_changed(actor_id: StringName, res: StringName, current: int, maximum: int)

const GAIN_KEYS := ["hit", "critical", "break", "element_hit", "struck", "parry", "combo", "reaction"]
const CRIT_QUALITIES := [&"critical", &"weak_point", &"perfect"]

var current: int:
	get: return _value
var maximum: int:
	get: return _max
var res_id: StringName:
	get: return _res
var class_id: StringName:
	get: return _class

var _value := 0
var _max := 0
var _initial := 0
var _hz := 0
var _res: StringName
var _class: StringName
var _owner: StringName
var _gain: Dictionary[String, int] = {}
var _decay_delay := 0      # ticks
var _decay_rate := 0       # units per second
var _regen_rate := 0       # units per second
var _still_only := false
var _still_delay := 0      # ticks
var _ready := false
var _dead := false
var _moving := false
var _fraction := 0.0
var _idle_ticks := 0       # ticks since last combat activity (decay)
var _still_ticks := 0      # ticks standing still (regen)
var _acc := 0              # rate * ticks remainder, divided by hz
var _seen: Dictionary[int, WeakRef] = {}

static func _int(v: Variant, allow_zero := true) -> Variant:
	if typeof(v) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(v) or v != int(v) or v < 0: return null
	if int(v) == 0 and not allow_zero: return null
	return int(v)

## rules: one class_resource@1 row. Returns false (and stays unset) on any invalid field.
func setup(actor: StringName, rules: Dictionary) -> bool:
	if actor == &"" or _ready or rules.get("schema") != "class_resource@1": return false
	for key in ["id", "res", "class_id", "label_key"]:
		if typeof(rules.get(key)) != TYPE_STRING or String(rules[key]).is_empty(): return false
	var mx: Variant = _int(rules.get("maximum"), false)
	var ini: Variant = _int(rules.get("initial"))
	var hz: Variant = _int(rules.get("hz"), false)
	if mx == null or ini == null or hz == null or ini > mx: return false
	var gain_in: Variant = rules.get("gain", {})
	if not gain_in is Dictionary: return false
	var gain: Dictionary[String, int] = {}
	for key in GAIN_KEYS: gain[key] = 0
	for key in gain_in:
		var n: Variant = _int(gain_in[key])
		if not key is String or not GAIN_KEYS.has(key) or n == null: return false
		gain[key] = n
	var decay: Variant = rules.get("decay", {"delay_sec": 0, "per_sec": 0})
	var regen: Variant = rules.get("regen", {"per_sec": 0, "still_only": false, "still_delay_sec": 0})
	if not decay is Dictionary or not regen is Dictionary: return false
	var d_delay: Variant = _int(decay.get("delay_sec"))
	var d_rate: Variant = _int(decay.get("per_sec"))
	var r_rate: Variant = _int(regen.get("per_sec"))
	var s_delay: Variant = _int(regen.get("still_delay_sec", 0))
	var still: Variant = regen.get("still_only", false)
	if d_delay == null or d_rate == null or r_rate == null or s_delay == null or typeof(still) != TYPE_BOOL: return false
	# A resource either drains when idle or refills over time, never both.
	if d_rate > 0 and r_rate > 0: return false
	_owner = actor
	_res = StringName(rules.res)
	_class = StringName(rules.class_id)
	_max = mx
	_initial = ini
	_hz = hz
	_gain = gain
	_decay_delay = d_delay * hz
	_decay_rate = d_rate
	_regen_rate = r_rate
	_still_only = still
	_still_delay = s_delay * hz
	_value = ini
	_ready = true
	return true

func _change(value: int) -> void:
	var next := clampi(value, 0, _max)
	if next != _value:
		_value = next
		resource_changed.emit(_owner, _res, _value, _max)

## Combat involvement: restarts the decay timer even when the gain is 0.
func _activity(gain: int) -> void:
	_idle_ticks = 0
	if _decay_rate > 0: _acc = 0
	_change(_value + gain)

func on_combat_event(event: CombatEvent) -> void:
	if _dead or not _ready or not event or not event.context or not event.result: return
	var attacking := event.context.attacker_id == _owner
	var defending := event.context.defender_id == _owner
	if not attacking and not defending: return
	var id := event.get_instance_id()
	if _seen.has(id): return
	for previous in _seen.keys():
		if _seen[previous].get_ref() == null: _seen.erase(previous)
	_seen[id] = weakref(event)
	var r := event.result
	var gain := 0
	if attacking and r.hit and not r.parried:
		gain = _gain.critical if CRIT_QUALITIES.has(r.quality) else _gain.hit
		if r.broke_poise: gain += _gain["break"]
		for part in r.components:
			if StringName(part.get("element", &"neutral")) != &"neutral":
				gain += _gain.element_hit
				break
	elif defending and r.parried:
		gain = _gain.parry
	elif defending and r.hit and r.damage > 0:
		gain = _gain.struck
		_still_ticks = 0   # being hit breaks meditation
	_activity(gain)

func on_combo_triggered(actor_id: StringName, _combo_id: StringName) -> void:
	if not _dead and _ready and actor_id == _owner: _activity(_gain.combo)

## Relay ReactionDetector.reaction_triggered. Only the reaction's owner gains.
func on_reaction(reaction: Dictionary) -> void:
	if not _dead and _ready and reaction.get("owner") == _owner: _activity(_gain.reaction)

func on_actor_died(actor_id: StringName) -> void:
	if _ready and actor_id == _owner: _dead = true

func revive() -> void:
	if not _dead: return
	_dead = false
	_idle_ticks = 0
	_still_ticks = 0
	_acc = 0
	_fraction = 0.0
	_change(_initial)

## Scene reports whether the actor is moving (for still-only regeneration).
func set_moving(moving: bool) -> void:
	if moving and not _moving: _still_ticks = 0
	_moving = moving

## C-01: sets the value directly (clamped), e.g. carried between scenes. No effect while dead.
func restore(value: int) -> void:
	if _ready and not _dead: _change(value)

func spend(amount: Variant) -> bool:
	if _dead or not _ready or typeof(amount) != TYPE_INT or amount <= 0 or amount > _value: return false
	_change(_value - amount)
	return true

## delta in seconds; converted to whole 60 Hz ticks with a carried remainder.
func advance(delta: float) -> void:
	if _dead or not _ready or not is_finite(delta) or delta <= 0: return
	# Cap one call so a huge delta cannot overflow; more than this always saturates.
	var cap := float(_decay_delay + _still_delay) / _hz + float(_max) + 2.0
	_fraction += minf(delta, cap) * _hz
	var steps := floori(_fraction + 1e-9)
	_fraction -= steps
	if steps <= 0: return
	if _decay_rate > 0:
		var before := _idle_ticks
		var active := maxi(0, before + steps - maxi(before, _decay_delay))
		_idle_ticks = mini(before + steps, _decay_delay + 1)
		if active > 0 and _value > 0:
			_acc += active * _decay_rate
			@warning_ignore("integer_division")
			var loss := _acc / _hz
			_acc %= _hz
			_change(_value - loss)
	elif _regen_rate > 0:
		var active := steps
		if _still_only:
			if _moving:
				_still_ticks = 0
				return
			var before := _still_ticks
			_still_ticks = mini(_still_ticks + steps, _still_delay + 1)
			active = maxi(0, before + steps - maxi(before, _still_delay))
		if active > 0 and _value < _max:
			_acc += active * _regen_rate
			@warning_ignore("integer_division")
			var gain := _acc / _hz
			_acc %= _hz
			_change(_value + gain)
		elif _value >= _max:
			_acc = 0
