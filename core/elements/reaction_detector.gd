## WP-4.R (SYS_ELEMENT, docs/03): elemental reactions. Each target carries one element "aura"
## from the last non-neutral landed hit (aura_sec). A landed hit of another element whose
## unordered pair matches a reaction@1 row triggers it, unless the target's internal cooldown
## (icd_sec, draft 2 s) is running. Owner = attacker of the hit that triggers it. Triggering
## consumes the aura and starts the cooldown. Data: data/defs/reactions/*.json and
## data/defs/rules/reaction_rules.json. Pure logic; the scene applies bonus damage / statuses.
class_name ReactionDetector
extends RefCounted

const Rounding = preload("res://core/math/rounding.gd")
const EPSILON := 1e-9
const STATUS_IDS := ["burn", "bleed", "poison", "slow", "stagger", "stun", "fear", "curse", "seal", "root", "armor_break", "weaken"]

signal reaction_triggered(reaction: Dictionary)

var icd_sec := 0.0
var aura_sec := 0.0
var _by_pair := {}         # "a|b" (sorted) -> reaction row
var _targets := {}         # target id -> {"element", "aura_left", "applier", "icd_left"}

static func valid_row(row: Variant, elements: Array) -> bool:
	if not row is Dictionary or row.get("schema") != "reaction@1": return false
	if not row.get("id") is String or not row.id.begins_with("reaction_"): return false
	if not row.get("label_key") is String or row.label_key.is_empty() or row.label_key != row.label_key.to_upper(): return false
	var pair: Variant = row.get("elements")
	if not pair is Array or pair.size() != 2 or pair[0] == pair[1]: return false
	for e in pair:
		if not e is String or e == "neutral" or not e in elements: return false
	if not WeaponDef.numeric(row.get("bonus_pct")) or row.bonus_pct < 0 or row.bonus_pct > 5: return false
	if row.has("status"):
		var s: Variant = row.status
		if not s is Dictionary or not s.get("id") in STATUS_IDS or not WeaponDef.numeric(s.get("sec")) or s.sec <= 0: return false
	if row.has("cleanse"):
		if not row.cleanse is Array or row.cleanse.is_empty(): return false
		for id in row.cleanse:
			if not id in STATUS_IDS: return false
	return true

static func pair_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

## rows: reaction@1 rows; rules: reaction_rules@1; elements: combat_rules.elements.list.
func setup(rows: Array, rules: Dictionary, elements: Array) -> bool:
	if not _by_pair.is_empty() or rows.is_empty() or rules.get("schema") != "reaction_rules@1": return false
	for key in ["icd_sec", "aura_sec"]:
		if not WeaponDef.numeric(rules.get(key)) or rules[key] < 0: return false
	if rules.aura_sec <= 0: return false
	var pending := {}
	var ids := {}
	for row in rows:
		if not valid_row(row, elements) or ids.has(row.id): return false
		var key := pair_key(row.elements[0], row.elements[1])
		if pending.has(key): return false
		ids[row.id] = true
		pending[key] = row.duplicate(true)
	_by_pair = pending
	icd_sec = float(rules.icd_sec)
	aura_sec = float(rules.aura_sec)
	return true

func aura(target: StringName) -> StringName:
	var t: Dictionary = _targets.get(target, {})
	return t.get("element", &"") if t.get("aura_left", 0.0) > 0.0 else &""

func cooldown_left(target: StringName) -> float:
	return _targets.get(target, {}).get("icd_left", 0.0)

## Feed every CombatBus.combat_event. Each non-neutral component of a landed, unparried hit
## is applied in component order; a hit triggers at most one reaction (the cooldown starts).
## Returns the reaction dictionary or {}.
func on_combat_event(event: CombatEvent) -> Dictionary:
	if event == null or event.context == null or event.result == null: return {}
	var r := event.result
	if not r.hit or r.parried: return {}
	var out := {}
	for part in r.components:
		var found := apply_element(event.context.defender_id, event.context.attacker_id, StringName(str(part.get("element", "neutral"))), r.damage)
		if out.is_empty(): out = found
	return out

## One element touching a target. `hit_damage` is the triggering hit's final damage (for bonus).
func apply_element(target: StringName, attacker: StringName, element: StringName, hit_damage: int = 0) -> Dictionary:
	if element == &"neutral" or element == &"" or target == &"": return {}
	var t: Dictionary = _targets.get(target, {"element": &"", "aura_left": 0.0, "applier": &"", "icd_left": 0.0})
	_targets[target] = t
	var current: StringName = t.element if t.aura_left > 0.0 else &""
	if current != &"" and current != element:
		var row: Dictionary = _by_pair.get(pair_key(String(current), String(element)), {})
		if not row.is_empty() and t.icd_left <= 0.0:
			t.element = &""
			t.aura_left = 0.0
			t.applier = &""
			t.icd_left = icd_sec
			var reaction := {"id": StringName(row.id), "label_key": row.label_key, "target": target, "owner": attacker,
				"aura": current, "trigger": element, "bonus_damage": Rounding.round_away(maxf(0.0, hit_damage) * row.bonus_pct),
				"status": row.get("status", {}).duplicate(), "cleanse": row.get("cleanse", []).duplicate()}
			reaction_triggered.emit(reaction)
			return reaction
	# No reaction: the new element becomes (or refreshes) the aura.
	t.element = element
	t.aura_left = aura_sec
	t.applier = attacker
	return {}

func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0: return
	for id in _targets.keys():
		var t: Dictionary = _targets[id]
		if t.aura_left > 0.0:
			t.aura_left -= delta
			if t.aura_left <= EPSILON:
				t.aura_left = 0.0
				t.element = &""
		if t.icd_left > 0.0:
			t.icd_left = maxf(0.0, t.icd_left - delta)
			if t.icd_left <= EPSILON: t.icd_left = 0.0
		if t.aura_left <= 0.0 and t.icd_left <= 0.0: _targets.erase(id)

## Drop a target's state (death, despawn).
func forget(target: StringName) -> void:
	_targets.erase(target)
