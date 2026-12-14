## WP-4.B: boss phases and enrage (P4 bosses, docs/11). Pure RefCounted, 60 Hz ticks.
## Reads the optional "boss" block of an enemy@1 row. The scene reports HP after each hit and
## engaged time; the director moves forward through HP-threshold phases (never back), holds the
## boss during a phase transition (no attacks, poise immune), and enrages after a combat timer.
## Each phase sets the action list and telegraph the EnemyBrain uses (EnemyBrain.set_actions).
## Damage bonuses go through CombatContext.attacker_damage_mult (Q-11) via apply_to(ctx).
class_name BossDirector
extends RefCounted

signal phase_changed(boss_id: StringName, phase_id: StringName, index: int)
signal transition_ended(boss_id: StringName, phase_id: StringName)
signal enraged(boss_id: StringName)

var boss_id: StringName = &""
var phase_index := 0
var enrage_active := false

var _phases: Array[Dictionary] = []
var _hz := 0
var _transition_ticks := 0
var _transition_left := 0
var _enrage_ticks := 0          # 0 = no enrage
var _enrage_pct := 0.0
var _enrage_telegraph_scale := 1.0
var _engaged_ticks := 0
var _fraction := 0.0

## "" when the row's boss block is valid, else a readable reason.
static func boss_error(row: Variant) -> String:
	if not row is Dictionary or not EnemyBrain.valid_def(row): return "boss: not a valid enemy@1 row"
	var id: String = row.id
	var b: Variant = row.get("boss")
	if not b is Dictionary: return "%s: missing boss block" % id
	var phases: Variant = b.get("phases")
	if not phases is Array or phases.is_empty(): return "%s: boss.phases must be a non-empty array" % id
	var last := 2.0
	var ids := {}
	for i in phases.size():
		var p: Variant = phases[i]
		if not p is Dictionary or not p.get("id") is String or p.id.is_empty(): return "%s: phase %d needs an id" % [id, i]
		if ids.has(p.id): return "%s: duplicate phase %s" % [id, p.id]
		ids[p.id] = true
		var hp: Variant = p.get("hp_at_or_below")
		if not _num(hp) or hp <= 0 or hp > 1: return "%s: %s hp_at_or_below must be in (0, 1]" % [id, p.id]
		if i == 0 and hp != 1: return "%s: the first phase must start at hp_at_or_below 1" % id
		if hp >= last: return "%s: %s threshold must be lower than the previous phase" % [id, p.id]
		last = hp
		if not p.get("actions") is Array or p.actions.is_empty(): return "%s: %s needs actions" % [id, p.id]
		for a in p.actions:
			if not a is String or a.is_empty(): return "%s: %s has a bad action id" % [id, p.id]
		if not _num(p.get("telegraph")) or p.telegraph < 0: return "%s: %s telegraph must be >= 0 seconds" % [id, p.id]
		if not _num(p.get("damage_pct", 0.0)) or p.get("damage_pct", 0.0) < 0 or p.get("damage_pct", 0.0) > 5:
			return "%s: %s damage_pct must be 0..5" % [id, p.id]
	if not _num(b.get("transition_sec")) or b.transition_sec < 0: return "%s: boss.transition_sec must be >= 0" % id
	if b.has("enrage"):
		var e: Variant = b.enrage
		if not e is Dictionary or not _num(e.get("after_sec")) or e.after_sec <= 0: return "%s: enrage.after_sec must be > 0" % id
		if not _num(e.get("damage_pct")) or e.damage_pct < 0 or e.damage_pct > 5: return "%s: enrage.damage_pct must be 0..5" % id
		if not _num(e.get("telegraph_scale")) or e.telegraph_scale <= 0 or e.telegraph_scale > 1:
			return "%s: enrage.telegraph_scale must be in (0, 1]" % id
	return ""

static func _num(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(v)

## hz: action_hz from combat rules. Once only.
func setup(row: Dictionary, hz: int) -> bool:
	if _hz > 0 or hz <= 0 or boss_error(row) != "": return false
	for p in row.boss.phases:
		_phases.append({"id": StringName(p.id), "hp": float(p.hp_at_or_below), "actions": p.actions.duplicate(),
			"telegraph": float(p.telegraph), "damage_pct": float(p.get("damage_pct", 0.0))})
	_hz = hz
	_transition_ticks = roundi(float(row.boss.transition_sec) * hz)
	if row.boss.has("enrage"):
		_enrage_ticks = maxi(1, roundi(float(row.boss.enrage.after_sec) * hz))
		_enrage_pct = float(row.boss.enrage.damage_pct)
		_enrage_telegraph_scale = float(row.boss.enrage.telegraph_scale)
	boss_id = StringName(row.id)
	return true

func phase_id() -> StringName:
	return _phases[phase_index].id if _hz > 0 else &""

## True while the phase-change hold runs: the scene skips attacks and treats the boss as poise immune.
func transitioning() -> bool:
	return _transition_left > 0

func actions() -> Array:
	return _phases[phase_index].actions.duplicate() if _hz > 0 else []

## Telegraph seconds for the current phase, shortened while enraged.
func telegraph() -> float:
	if _hz <= 0: return 0.0
	return _phases[phase_index].telegraph * (_enrage_telegraph_scale if enrage_active else 1.0)

## Multiplier on the boss's outgoing damage: (1 + phase) × (1 + enrage).
func damage_multiplier() -> float:
	if _hz <= 0: return 1.0
	return (1.0 + _phases[phase_index].damage_pct) * (1.0 + (_enrage_pct if enrage_active else 0.0))

## Applies the multiplier when the boss is the attacker.
func apply_to(ctx: CombatContext) -> void:
	if ctx != null and _hz > 0 and ctx.attacker_id == boss_id: ctx.attacker_damage_mult *= damage_multiplier()

## Report HP after damage. Moves to the deepest phase whose threshold is reached; never goes back.
## Returns true when the phase changed.
func on_health(hp: int, max_hp: int) -> bool:
	if _hz <= 0 or max_hp <= 0 or hp <= 0: return false
	var frac := float(clampi(hp, 0, max_hp)) / float(max_hp)
	var next := phase_index
	for i in range(phase_index + 1, _phases.size()):
		if frac <= _phases[i].hp + 1e-9: next = i
	if next == phase_index: return false
	phase_index = next
	_transition_left = _transition_ticks
	phase_changed.emit(boss_id, _phases[next].id, next)
	if _transition_left == 0: transition_ended.emit(boss_id, _phases[next].id)
	return true

## delta seconds; engaged = the boss has a target. The enrage timer counts engaged time only and
## pauses during transitions.
func advance(delta: float, engaged: bool) -> void:
	if _hz <= 0 or not is_finite(delta) or delta <= 0: return
	_fraction += minf(delta, 3600.0) * _hz
	var steps := floori(_fraction + 1e-9)
	_fraction = maxf(0.0, _fraction - steps)
	if steps <= 0: return
	if _transition_left > 0:
		var used := mini(steps, _transition_left)
		_transition_left -= used
		steps -= used
		if _transition_left == 0: transition_ended.emit(boss_id, _phases[phase_index].id)
	if engaged and _enrage_ticks > 0 and not enrage_active and steps > 0:
		_engaged_ticks += steps
		if _engaged_ticks >= _enrage_ticks:
			enrage_active = true
			enraged.emit(boss_id)

## Leash or respawn: back to the first phase, timers cleared. No signals.
func reset() -> void:
	phase_index = 0
	enrage_active = false
	_transition_left = 0
	_engaged_ticks = 0
	_fraction = 0.0

func enrage_ticks_left() -> int:
	return maxi(0, _enrage_ticks - _engaged_ticks) if _enrage_ticks > 0 and not enrage_active else 0
