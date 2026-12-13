class_name WeaponDef
extends RefCounted

const Rules = preload("res://core/attributes/attribute_rules.gd")
const TYPES = ["impact", "slash", "pierce", "blast", "arcane", "spiritual"]
var id: String
var damage_type: String
var power: float
var weights: Dictionary

static func numeric(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value))

static func parse(row: Dictionary) -> WeaponDef:
	for key in ["schema", "id", "name_th", "name_en", "damage_type"]:
		if not row.get(key) is String or row[key].strip_edges().is_empty(): return null
	if row.schema != "weapon@1" or row.damage_type not in TYPES: return null
	if not numeric(row.get("weapon_power")) or row.weapon_power < 0: return null
	if not row.get("weights") is Dictionary: return null
	var total := 0.0
	for key in row.weights:
		var weight: Variant = row.weights[key]
		if key not in Rules.IDS or not numeric(weight) or weight < 0: return null
		total += weight
	if absf(total - 1.0) > 0.001 + 1e-12: return null
	var result := WeaponDef.new()
	result.id = row.id
	result.damage_type = row.damage_type
	result.power = row.weapon_power
	result.weights = row.weights.duplicate()
	return result

## Returns null for invalid input. A valid zero is distinct from rejection.
func attack(effective: Dictionary, mastery: Variant, divisor: float) -> Variant:
	if typeof(mastery) != TYPE_INT or mastery < 0 or mastery > 100: return null
	if not is_finite(divisor) or divisor <= 0: return null
	var base := power
	for key in weights:
		if not numeric(effective.get(key)) or effective[key] < 0: return null
		base += weights[key] * effective[key]
	var value: float = base * (1.0 + mastery / divisor)
	return value if is_finite(value) else null
