## Per-actor poise state (WP-2.7). The resolver stays pure; this object owns the mutable pool.
## Scene code relays `broken` to CombatBus.poise_broken and sets
## CombatContext.defender_in_break from in_break() before resolving the next hit.
class_name PoiseTracker
extends RefCounted

const Derived = preload("res://core/attributes/derived_stats.gd")
const EPSILON := 1e-9

signal broken(actor_id: StringName)

var actor_id: StringName = &""
var maximum: int = 0
var current: int = 0
var _break_sec: float = 0.0
var _reset_sec: float = 0.0
var _break_left: float = 0.0
var _idle: float = 0.0
var _base: int = 0
var bonus: int = 0

## Returns false (and keeps the tracker unusable) for invalid input.
func configure(id: StringName, attrs: Dictionary, rules: Dictionary) -> bool:
	for key in ["poise_break_sec", "poise_reset_sec"]:
		if not WeaponDef.numeric(rules.get(key)) or rules[key] <= 0: return false
	for key in ["END", "PWR"]:
		if not attrs.get(key) is int: return false
	var pool: int = Derived.calculate(_with_defaults(attrs)).poise
	if pool <= 0: return false
	actor_id = id
	_base = pool
	bonus = 0
	maximum = pool
	current = pool
	_break_sec = rules.poise_break_sec
	_reset_sec = rules.poise_reset_sec
	_break_left = 0.0
	_idle = 0.0
	return true

## Temporary extra poise (e.g. the wai khru buff). Raising it adds the difference to the
## current pool; lowering it clamps the pool to the new maximum. Negative values are ignored.
func set_bonus(amount: int) -> bool:
	if _base <= 0 or amount < 0: return false
	var diff := amount - bonus
	bonus = amount
	maximum = _base + amount
	current = clampi(current + maxi(diff, 0), 0, maximum)
	return true

func in_break() -> bool:
	return _break_left > 0.0

## Applies a resolved hit. Sets result.broke_poise and emits `broken` when the pool reaches 0.
## Misses, parries and hits during a break never reduce poise; a break is never extended.
func apply(result: CombatResult) -> bool:
	if maximum <= 0 or result == null or not result.hit or result.parried or in_break(): return false
	_idle = 0.0
	if result.poise_damage <= 0: return false
	current = maxi(0, current - result.poise_damage)
	if current > 0: return false
	result.broke_poise = true
	_break_left = _break_sec
	broken.emit(actor_id)
	return true

## Break ends after poise_break_sec and refills at once; outside a break, poise_reset_sec
## without being hit refills the pool.
func tick(delta: float) -> void:
	if maximum <= 0 or not is_finite(delta) or delta <= 0: return
	if in_break():
		_break_left -= delta
		if _break_left <= EPSILON: _refill()
		return
	if current >= maximum: return
	_idle += delta
	if _idle + EPSILON >= _reset_sec: _refill()

func _refill() -> void:
	_break_left = 0.0
	_idle = 0.0
	current = maximum

# Derived.calculate reads every attribute; poise only depends on END and PWR.
static func _with_defaults(attrs: Dictionary) -> Dictionary:
	var full := {"PWR":0, "SPD":0, "END":0, "FOC":0, "MND":0, "KNO":0, "DEX":0, "INS":0}
	full.merge(attrs, true)
	return full
