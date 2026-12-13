class_name ActorResources
extends RefCounted

const Rounding = preload("res://core/math/rounding.gd")

const MAX_KEYS := {&"hp":"max_hp", &"mp":"max_mp", &"sta":"max_stamina"}
var dead: bool = false
var _actor: StringName
var _events: Object
var _maxima := {}
var _amounts := {}
var _rates := {}
var _fractions := {}
var _step: float
var _elapsed: float = 0.0
var _delay: float
var _remaining: float = 0.0

func setup(actor: StringName, stats: Dictionary, rules: Dictionary, emitter: Object) -> bool:
	if not _maxima.is_empty() or not _valid_stats(stats): return false
	if emitter == null or not emitter.has_signal("resource_changed") or not emitter.has_signal("actor_died"): return false
	if not rules.get("regen_per_sec") is Dictionary: return false
	for key in MAX_KEYS:
		var rate: Variant = rules.regen_per_sec.get(key)
		if not WeaponDef.numeric(rate) or rate < 0: return false
	for key in ["resource_step", "sta_regen_delay"]:
		if not WeaponDef.numeric(rules.get(key)) or rules[key] < 0: return false
	if rules.resource_step == 0: return false
	_actor = actor
	_events = emitter
	_rates = rules.regen_per_sec.duplicate()
	_step = rules.resource_step
	_delay = rules.sta_regen_delay
	for key in MAX_KEYS:
		_maxima[key] = stats[MAX_KEYS[key]]
		_amounts[key] = _maxima[key]
		_fractions[key] = 0.0
	return true

func _valid_stats(stats: Dictionary) -> bool:
	for field in MAX_KEYS.values():
		if typeof(stats.get(field)) != TYPE_INT or stats[field] <= 0: return false
	return true

func current(key: StringName) -> int:
	return _amounts.get(key, 0)

func maximum(key: StringName) -> int:
	return _maxima.get(key, 0)

func update_maxima(stats: Dictionary) -> bool:
	if _maxima.is_empty() or not _valid_stats(stats): return false
	var old := _amounts.duplicate()
	var prior_max := _maxima.duplicate()
	for key in MAX_KEYS:
		var limit: int = stats[MAX_KEYS[key]]
		if limit == maximum(key): continue
		var scaled := Rounding.round_away(float(current(key)) * limit / maximum(key))
		_amounts[key] = maxi(1, scaled) if key == &"hp" and not dead else scaled
		_maxima[key] = limit
		if current(key) == limit: _fractions[key] = 0.0
	_publish(old, prior_max)
	return true

func _publish(old: Dictionary, prior_max: Dictionary) -> void:
	for key in MAX_KEYS:
		if old[key] != current(key) or prior_max[key] != maximum(key):
			_events.emit_signal(&"resource_changed", _actor, key, current(key), maximum(key))

func spend(key: StringName, amount: Variant) -> bool:
	return spend_many({key: amount})

func spend_many(costs: Dictionary) -> bool:
	if dead or _maxima.is_empty(): return false
	for key in costs:
		if key not in [&"mp", &"sta"] or typeof(costs[key]) != TYPE_INT: return false
		if costs[key] < 0 or costs[key] > current(key): return false
	var old := _amounts.duplicate()
	for key in costs:
		_amounts[key] -= costs[key]
	if costs.get(&"sta", 0) > 0:
		_remaining = _delay + _elapsed
	_publish(old, _maxima)
	return true

func take_damage(amount: Variant) -> bool:
	if dead or _maxima.is_empty() or typeof(amount) != TYPE_INT or amount < 0: return false
	var old := _amounts.duplicate()
	_amounts.hp = maxi(0, current(&"hp") - amount)
	dead = _amounts.hp == 0
	_publish(old, _maxima)
	if dead: _events.emit_signal(&"actor_died", _actor)
	return true

func heal(amount: Variant) -> bool:
	if dead or _maxima.is_empty() or typeof(amount) != TYPE_INT or amount < 0: return false
	var old := _amounts.duplicate()
	_amounts.hp += mini(amount, maximum(&"hp") - current(&"hp"))
	if _amounts.hp == _maxima.hp: _fractions.hp = 0.0
	_publish(old, _maxima)
	return true

func revive(ratio: Variant) -> bool:
	if not dead or not WeaponDef.numeric(ratio) or ratio <= 0 or ratio > 1: return false
	var old := _amounts.duplicate()
	_amounts = _maxima.duplicate()
	_amounts.hp = maxi(1, Rounding.round_away(_maxima.hp * ratio))
	dead = false
	_remaining = 0.0
	_elapsed = 0.0
	for key in MAX_KEYS: _fractions[key] = 0.0
	_publish(old, _maxima)
	return true

func tick(delta: float) -> void:
	if dead or _maxima.is_empty() or not is_finite(delta) or delta <= 0: return
	_elapsed += delta
	while _elapsed + 1e-10 >= _step:
		_elapsed = maxf(0, _elapsed - _step)
		var old := _amounts.duplicate()
		for key in MAX_KEYS:
			if key == &"sta" and _remaining > 1e-10: continue
			_fractions[key] += _rates[key] * _step
			var gain := floori(_fractions[key] + 1e-10)
			_amounts[key] = mini(current(key) + gain, maximum(key))
			_fractions[key] = 0.0 if current(key) == maximum(key) else maxf(0, _fractions[key] - gain)
		_remaining = maxf(0, _remaining - _step)
		_publish(old, _maxima)
