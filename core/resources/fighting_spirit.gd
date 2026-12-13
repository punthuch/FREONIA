class_name FightingSpirit
extends RefCounted

signal resource_changed(actor_id: StringName, res: StringName, current: int, maximum: int)

var current: int:
	get: return _value

var _value := 0
var _owner: StringName
var _rules: Dictionary[String, int] = {}
var _seen: Dictionary[int, WeakRef] = {}
var _dead := false
var _ticks := 0
var _fraction := 0.0
var _decay := 0

func setup(actor: StringName, rules: Dictionary) -> bool:
	if actor == &"" or not _rules.is_empty() or rules.get("schema") != "fighting_spirit_rules@1":
		return false
	var parsed: Dictionary[String, int] = {}
	for key in ["maximum", "initial", "hit", "critical", "parry", "combo", "break", "hz", "decay_delay", "decay_per_sec"]:
		var n: Variant = rules.get(key)
		if typeof(n) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(n) or n != int(n) or n < 0:
			return false
		if n == 0 and key != "initial":
			return false
		parsed[key] = int(n)
	if parsed.initial > parsed.maximum or parsed.critical < parsed.hit:
		return false
	_rules = parsed
	_owner = actor
	_value = parsed.initial
	return true

func _change(value: int) -> void:
	var next := clampi(value, 0, _rules.maximum)
	if next != _value:
		_value = next
		resource_changed.emit(_owner, &"fspirit", current, _rules.maximum)

func _activity(gain: int) -> void:
	_ticks = 0
	_fraction = 0.0
	_decay = 0
	_change(current + gain)

func on_combat_event(event: CombatEvent) -> void:
	if _dead or _rules.is_empty() or not event or not event.context or not event.result:
		return
	var attacking := event.context.attacker_id == _owner
	if not attacking and event.context.defender_id != _owner:
		return
	var id := event.get_instance_id()
	if _seen.has(id):
		return
	for previous in _seen.keys():
		if _seen[previous].get_ref() == null:
			_seen.erase(previous)
	_seen[id] = weakref(event)
	var result := event.result
	var gain := 0
	if attacking and result.hit and not result.parried:
		gain = _rules.critical if result.quality in [&"critical", &"weak_point", &"perfect"] else _rules.hit
		if result.broke_poise:
			gain += _rules["break"]
	elif event.context.defender_id == _owner and result.parried:
		gain = _rules.parry
	_activity(gain)

func on_combo_triggered(actor_id: StringName, _combo_id: StringName) -> void:
	if not _dead and not _rules.is_empty() and actor_id == _owner:
		_activity(_rules.combo)

func on_actor_died(actor_id: StringName) -> void:
	if actor_id == _owner and not _rules.is_empty():
		_dead = true

func revive() -> void:
	if _dead:
		_dead = false
		_activity(0)
		_change(_rules.initial)

func spend(amount: Variant) -> bool:
	if _dead or typeof(amount) != TYPE_INT or amount <= 0 or amount > current:
		return false
	_change(current - amount)
	return true

func advance(delta: float) -> void:
	if _dead or current == 0 or not is_finite(delta) or delta <= 0:
		return
	var hz: int = _rules.hz
	var delay: int = _rules.decay_delay * hz
	# No elapsed time past exhaustion can affect the next combat event.
	_fraction += minf(delta, _rules.decay_delay + float(current) / _rules.decay_per_sec + 1.0) * hz
	var steps := floori(_fraction + 1e-9)
	_fraction -= steps
	_ticks += steps
	if _ticks <= delay:
		return
	_decay += (_ticks - delay) * _rules.decay_per_sec
	_ticks = delay
	@warning_ignore("integer_division")
	var loss := _decay / hz
	_decay %= hz
	_change(current - loss)
