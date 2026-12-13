## WP-4.E (SYS_ELEMENT, docs/03). Element advantage and type resistance, read from the
## "elements" block of data/defs/rules/combat_rules.json. Pure static helpers used by
## CombatResolver per damage component.
## cycle: each element is strong against the next one (earth→water→fire→wind→earth);
## mutual: pairs strong against each other (divine↔occult); same element (not neutral) = same;
## the reverse of an advantage = reverse; anything else, and neutral, = other.
class_name ElementMatrix
extends RefCounted

const NEUTRAL := &"neutral"

static func valid_rules(block: Variant) -> bool:
	if not block is Dictionary: return false
	var list: Variant = block.get("list")
	if not list is Array or not NEUTRAL in list.map(func(e: Variant) -> StringName: return StringName(str(e))): return false
	for e in list:
		if not e is String or e.is_empty() or list.count(e) != 1: return false
	var cycle: Variant = block.get("cycle")
	if not cycle is Array or cycle.size() < 2: return false
	for e in cycle:
		if not e in list or e == "neutral" or cycle.count(e) != 1: return false
	if not block.get("mutual") is Array: return false
	for pair in block.mutual:
		if not pair is Array or pair.size() != 2 or pair[0] == pair[1]: return false
		for e in pair:
			if not e in list or e == "neutral" or e in cycle: return false
	for key in ["advantage", "reverse", "same", "other"]:
		if not WeaponDef.numeric(block.get(key)) or block[key] < 0: return false
	for key in ["resist_min", "resist_max"]:
		if not WeaponDef.numeric(block.get(key)): return false
	return block.resist_min <= 0 and block.resist_max < 1 and block.resist_min < block.resist_max

static func is_element(id: StringName, block: Dictionary) -> bool:
	return String(id) in block.get("list", [])

## Multiplier for an attack of `attack` element against a target of `defend` element.
static func factor(attack: StringName, defend: StringName, block: Dictionary) -> float:
	if attack == NEUTRAL or defend == NEUTRAL: return float(block.other)
	if attack == defend: return float(block.same)
	if _beats(attack, defend, block): return float(block.advantage)
	if _beats(defend, attack, block): return float(block.reverse)
	return float(block.other)

static func _beats(a: StringName, b: StringName, block: Dictionary) -> bool:
	var cycle: Array = block.cycle
	var i := cycle.find(String(a))
	if i >= 0 and cycle[(i + 1) % cycle.size()] == String(b): return true
	for pair in block.mutual:
		if pair.has(String(a)) and pair.has(String(b)): return true
	return false

## Type resistance multiplier 1 - r, r clamped to [resist_min, resist_max]. null if r is not a number.
static func resist_factor(resist: Dictionary, damage_type: StringName, block: Dictionary) -> Variant:
	var r: Variant = resist.get(String(damage_type), resist.get(damage_type, 0.0))
	if not WeaponDef.numeric(r) or not is_finite(r): return null
	return 1.0 - clampf(float(r), float(block.resist_min), float(block.resist_max))
