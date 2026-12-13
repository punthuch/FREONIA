## WP-4.S (SYS_EFFECT, docs/03): status effects on one actor. Fixed 60 Hz ticks (accumulator),
## all timers in whole ticks for determinism. Each status@1 row sets duration, max stacks,
## refresh rule, tags (for cleanse/immunity), optional DoT, modifiers, control flags,
## post-expiry immunity and a PvP diminishing-returns group. The scene applies DoT damage
## (signal dot_tick) and reads can_move/can_act/can_use_skills/modifier().
class_name EffectManager
extends RefCounted

const REFRESH := ["refresh", "stack", "extend", "ignore"]
const FLAGS := ["no_move", "no_act", "no_skill", "feared"]
const MODIFIERS := ["move_speed_pct", "armor_pct", "damage_dealt_pct", "heal_received_pct"]

signal applied(status_id: StringName, stacks: int)
signal expired(status_id: StringName)
signal removed(status_id: StringName)
signal dot_tick(status_id: StringName, amount: int, source: StringName)

var actor_id: StringName = &""
var pvp := false
var hz := 60
var _defs := {}          # id -> status@1 row
var _active := {}        # id -> {"ticks", "stacks", "source", "dot_left"}
var _immune_until := {}  # id -> tick when post-expiry immunity ends
var _immune := {}        # id or tag -> true (permanent, e.g. bosses)
var _dr := {}            # pvp_dr group -> Array[int] application ticks
var _dr_window := 0
var _dr_steps: Array = [1.0]
var _now := 0
var _acc := 0.0

static func valid_def(row: Variant) -> bool:
	if not row is Dictionary or row.get("schema") != "status@1": return false
	if not row.get("id") is String or row.id.is_empty() or not row.get("label_key") is String or row.label_key.is_empty(): return false
	if not WeaponDef.numeric(row.get("duration_sec")) or row.duration_sec <= 0: return false
	if not _whole(row.get("max_stacks"), 1) or not row.get("refresh") in REFRESH: return false
	if not row.get("tags") is Array: return false
	for t in row.tags:
		if not t is String or t.is_empty(): return false
	if row.has("dot"):
		var d: Variant = row.dot
		if not d is Dictionary or not _whole(d.get("per_stack"), 1) or not WeaponDef.numeric(d.get("tick_sec")) or d.tick_sec <= 0: return false
	if row.has("modifiers"):
		if not row.modifiers is Dictionary or row.modifiers.is_empty(): return false
		for k in row.modifiers:
			if not k in MODIFIERS or not WeaponDef.numeric(row.modifiers[k]) or row.modifiers[k] < -1 or row.modifiers[k] > 1: return false
	if row.has("flags"):
		if not row.flags is Array or row.flags.is_empty(): return false
		for f in row.flags:
			if not f in FLAGS: return false
	if row.has("immunity_sec") and (not WeaponDef.numeric(row.immunity_sec) or row.immunity_sec < 0): return false
	if row.has("pvp_dr") and (not row.pvp_dr is String or row.pvp_dr.is_empty()): return false
	return true

static func valid_rules(rules: Variant) -> bool:
	if not rules is Dictionary or rules.get("schema") != "status_rules@1" or not _whole(rules.get("hz"), 1): return false
	var dr: Variant = rules.get("pvp_dr")
	if not dr is Dictionary or not WeaponDef.numeric(dr.get("window_sec")) or dr.window_sec <= 0: return false
	if not dr.get("steps") is Array or dr.steps.is_empty() or dr.steps[0] != 1: return false
	var last := 1.0
	for s in dr.steps:
		if not WeaponDef.numeric(s) or s < 0 or s > last: return false
		last = s
	return true

static func _whole(v: Variant, minimum: int) -> bool:
	return WeaponDef.numeric(v) and v >= minimum and floor(v) == v

func setup(rows: Array, rules: Dictionary, id: StringName, pvp_mode: bool = false) -> bool:
	if not _defs.is_empty() or rows.is_empty() or not valid_rules(rules): return false
	var pending := {}
	for row in rows:
		if not valid_def(row) or pending.has(StringName(row.id)): return false
		pending[StringName(row.id)] = row.duplicate(true)
	_defs = pending
	actor_id = id
	pvp = pvp_mode
	hz = int(rules.hz)
	_dr_window = _ticks(rules.pvp_dr.window_sec)
	_dr_steps = rules.pvp_dr.steps.duplicate()
	return true

func _ticks(sec: float) -> int:
	return maxi(1, roundi(sec * hz))

## Permanent immunity to a status id or a tag (e.g. a boss immune to "cc").
func set_immune(id_or_tag: StringName, on: bool = true) -> void:
	if on: _immune[id_or_tag] = true
	else: _immune.erase(id_or_tag)

func is_immune(id: StringName) -> bool:
	if not _defs.has(id): return true
	if _immune.has(id) or _immune_until.get(id, -1) > _now: return true
	for t in _defs[id].tags:
		if _immune.has(StringName(t)): return true
	return false

## Applies `id` from `source`. Returns false when unknown, immune, ignored (refresh "ignore"
## while active) or reduced to 0 by PvP diminishing returns.
func apply(id: StringName, source: StringName = &"", duration_sec: float = -1.0) -> bool:
	if is_immune(id): return false
	var def: Dictionary = _defs[id]
	var base := float(def.duration_sec) if duration_sec <= 0.0 else duration_sec
	var ticks := _ticks(base)
	if _active.has(id) and def.refresh == "ignore": return false
	if pvp and def.has("pvp_dr"):
		var group: String = def.pvp_dr
		var times: Array = _dr.get(group, []).filter(func(t: int) -> bool: return _now - t < _dr_window)
		var mult: float = _dr_steps[mini(times.size(), _dr_steps.size() - 1)]
		if mult <= 0.0:
			_dr[group] = times
			return false
		ticks = maxi(1, roundi(ticks * mult))
		times.append(_now)
		_dr[group] = times
	if not _active.has(id):
		_active[id] = {"ticks": ticks, "stacks": 1, "source": source, "dot_left": _dot_ticks(def)}
	else:
		var a: Dictionary = _active[id]
		match String(def.refresh):
			"refresh": a.ticks = maxi(a.ticks, ticks)
			"stack":
				a.stacks = mini(a.stacks + 1, int(def.max_stacks))
				a.ticks = ticks
			"extend": a.ticks = mini(a.ticks + ticks, ticks * int(def.max_stacks))
		a.source = source
	applied.emit(id, _active[id].stacks)
	return true

func _dot_ticks(def: Dictionary) -> int:
	return _ticks(def.dot.tick_sec) if def.has("dot") else 0

## Removes one status (no immunity afterwards). Returns true if it was active.
func remove(id: StringName) -> bool:
	if not _active.erase(id): return false
	removed.emit(id)
	return true

## Removes every active status whose id or tag is listed. Returns how many were removed.
func cleanse(ids_or_tags: Array) -> int:
	var count := 0
	for id in _active.keys():
		var tags: Array = _defs[id].tags
		if String(id) in ids_or_tags or StringName(id) in ids_or_tags or tags.any(func(t: String) -> bool: return t in ids_or_tags or StringName(t) in ids_or_tags):
			if remove(id): count += 1
	return count

func clear() -> void:
	for id in _active.keys(): remove(id)

func has(id: StringName) -> bool: return _active.has(id)
func stacks(id: StringName) -> int: return _active.get(id, {}).get("stacks", 0)
func remaining(id: StringName) -> float: return float(_active.get(id, {}).get("ticks", 0)) / hz
func active_ids() -> Array: return _active.keys()

func _flag(flag: String) -> bool:
	for id in _active:
		if flag in _defs[id].get("flags", []): return true
	return false

func can_move() -> bool: return not _flag("no_move") and not _flag("feared")
func can_act() -> bool: return not _flag("no_act")
func can_use_skills() -> bool: return can_act() and not _flag("no_skill")
func is_feared() -> bool: return _flag("feared")

## Sum of a modifier over active statuses (e.g. move_speed_pct -0.3). Not scaled by stacks.
func modifier(key: String) -> float:
	var total := 0.0
	for id in _active: total += float(_defs[id].get("modifiers", {}).get(key, 0.0))
	return total

## Fixed-step update: converts real delta into whole 60 Hz ticks.
func tick(delta: float) -> void:
	if _defs.is_empty() or not is_finite(delta) or delta <= 0: return
	_acc += delta * hz
	var steps := floori(_acc + 1e-9)
	_acc -= steps
	for _i in steps: step()

## One 60 Hz tick: DoT ticks first, then expiry (a DoT whose last tick lands on expiry still deals it).
func step() -> void:
	_now += 1
	for id in _active.keys():
		var a: Dictionary = _active[id]
		var def: Dictionary = _defs[id]
		if def.has("dot"):
			a.dot_left -= 1
			if a.dot_left <= 0:
				a.dot_left = _dot_ticks(def)
				dot_tick.emit(id, int(def.dot.per_stack) * a.stacks, a.source)
		a.ticks -= 1
		if a.ticks <= 0:
			_active.erase(id)
			if def.has("immunity_sec") and def.immunity_sec > 0: _immune_until[id] = _now + _ticks(def.immunity_sec)
			expired.emit(id)
