## WP-3.10 core half: the wai khru ritual and its pre-fight buff (docs/09, SYS_WAIKRU).
## Hold for ritual_sec (a hit or letting go cancels it); on completion the buff runs for
## duration_sec and the cooldown (cooldown_sec) starts. Every number lives in
## data/defs/effects/wai_khru.json (waikru@1). The scene drives start/release/notify_hit/tick
## and plays the animation; it never computes the bonus itself.
class_name WaiKhru
extends RefCounted

const Rounding = preload("res://core/math/rounding.gd")
const EPSILON := 1e-9
const KEYS := ["ritual_sec", "duration_sec", "cooldown_sec", "damage_pct", "poise_bonus"]

signal ritual_started
signal ritual_cancelled(reason: StringName)  # &"hit" or &"released"
signal buff_started
signal buff_ended

var id: StringName = &""
var ritual_sec := 0.0
var duration_sec := 0.0
var cooldown_sec := 0.0
var damage_pct := 0.0
var poise_bonus := 0

var _ritual_left := 0.0
var _buff_left := 0.0
var _cooldown_left := 0.0
var _poise: PoiseTracker

static func valid_def(def: Variant) -> bool:
	if not def is Dictionary or def.get("schema") != "waikru@1" or not def.get("id") is String or def.id.is_empty(): return false
	if not def.get("label_key") is String or def.label_key.is_empty(): return false
	for key in KEYS:
		if not WeaponDef.numeric(def.get(key)): return false
	if def.ritual_sec <= 0 or def.duration_sec <= 0 or def.cooldown_sec < 0: return false
	if def.damage_pct < 0 or def.damage_pct > 1: return false
	return def.poise_bonus >= 0 and float(def.poise_bonus) == floorf(def.poise_bonus)

## Accepts one valid def; optional `poise` receives poise_bonus while the buff runs.
func setup(def: Dictionary, poise: PoiseTracker = null) -> bool:
	if not id.is_empty() or not valid_def(def): return false
	id = StringName(def.id)
	ritual_sec = float(def.ritual_sec)
	duration_sec = float(def.duration_sec)
	cooldown_sec = float(def.cooldown_sec)
	damage_pct = float(def.damage_pct)
	poise_bonus = int(def.poise_bonus)
	_poise = poise
	return true

func in_ritual() -> bool: return _ritual_left > 0.0
func buff_active() -> bool: return _buff_left > 0.0
func cooldown_left() -> float: return _cooldown_left
func buff_left() -> float: return _buff_left
## 0..1 while holding, for the scene's progress ring.
func ritual_progress() -> float:
	return 0.0 if not in_ritual() else clampf(1.0 - _ritual_left / ritual_sec, 0.0, 1.0)

func can_start() -> bool:
	return not id.is_empty() and not in_ritual() and _cooldown_left <= 0.0

func start() -> bool:
	if not can_start(): return false
	_ritual_left = ritual_sec
	ritual_started.emit()
	return true

## Letting go of the hold before the ritual ends cancels it (no buff, no cooldown).
func release() -> void:
	if in_ritual(): _cancel(&"released")

## Any landed hit on the performer during the ritual cancels it. Returns true if it did.
func notify_hit(result: CombatResult) -> bool:
	if not in_ritual() or result == null or not result.hit: return false
	_cancel(&"hit")
	return true

func tick(delta: float) -> void:
	if id.is_empty() or not is_finite(delta) or delta <= 0: return
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)
		if _cooldown_left <= EPSILON: _cooldown_left = 0.0
	if buff_active():
		_buff_left -= delta
		if _buff_left <= EPSILON: _end_buff()
	if in_ritual():
		_ritual_left -= delta
		if _ritual_left <= EPSILON: _complete()

func damage_multiplier() -> float:
	return 1.0 + damage_pct if buff_active() else 1.0

## Scales an attacker's resolved hit while the buff runs (per component, ADR-003 rounding).
## Called by the owner of the attacker after CombatResolver.resolve; returns true if changed.
func scale_damage(result: CombatResult) -> bool:
	if not buff_active() or result == null or not result.hit or result.damage <= 0: return false
	var total := 0
	var parts: Array[Dictionary] = []
	for part in result.components:
		var amount := Rounding.round_away(float(part.get("amount", 0)) * damage_multiplier())
		total += amount
		parts.append(part.merged({"amount": amount}, true))
	if parts.is_empty(): total = Rounding.round_away(result.damage * damage_multiplier())
	result.components = parts
	result.damage = total
	return true

## Clears every timer and removes the buff (e.g. on death or leaving the area).
func reset() -> void:
	if in_ritual(): _cancel(&"reset")
	if buff_active(): _end_buff()
	_cooldown_left = 0.0

func _cancel(reason: StringName) -> void:
	_ritual_left = 0.0
	ritual_cancelled.emit(reason)

func _complete() -> void:
	_ritual_left = 0.0
	_buff_left = duration_sec
	_cooldown_left = cooldown_sec
	if _poise != null: _poise.set_bonus(poise_bonus)
	buff_started.emit()

func _end_buff() -> void:
	_buff_left = 0.0
	if _poise != null: _poise.set_bonus(0)
	buff_ended.emit()
