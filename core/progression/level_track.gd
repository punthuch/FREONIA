## One level line with an EXP curve (WP-3.1): character 1..100 or class 1..50 (docs/02).
## exp_to_next(level) = round(base * level ^ exponent) from exp_rules (draft). At max level
## EXP is 0 and further EXP is rejected silently.
class_name LevelTrack
extends RefCounted

const Rounding = preload("res://core/math/rounding.gd")

signal leveled_up(level: int)

var level: int = 1
var points: int = 0
var max_level: int = 0
var _base: float = 0.0
var _exponent: float = 0.0

func configure(curve: Dictionary, start_level: int = 1, start_exp: int = 0) -> bool:
	if not valid_curve(curve): return false
	var top := int(curve.max_level)
	if start_level < 1 or start_level > top or start_exp < 0: return false
	if start_level == top and start_exp != 0: return false
	if start_level < top and start_exp >= _need(curve.base, curve.exponent, start_level): return false
	max_level = top
	_base = curve.base
	_exponent = curve.exponent
	level = start_level
	points = start_exp
	return true

func exp_to_next() -> int:
	return 0 if max_level <= 0 or level >= max_level else _need(_base, _exponent, level)

## Adds EXP; returns levels gained. Emits leveled_up once per level.
func add_exp(amount: int) -> int:
	if max_level <= 0 or amount <= 0 or level >= max_level: return 0
	var gained := 0
	points += amount
	while level < max_level and points >= exp_to_next():
		points -= exp_to_next()
		level += 1
		gained += 1
		leveled_up.emit(level)
	if level >= max_level: points = 0
	return gained

func save_data() -> Dictionary:
	return {"level": level, "exp": points}

static func _need(base: float, exponent: float, at: int) -> int:
	return maxi(1, Rounding.round_away(base * pow(at, exponent)))

static func valid_curve(curve: Variant) -> bool:
	if not curve is Dictionary: return false
	var top: Variant = curve.get("max_level")
	if not WeaponDef.numeric(top) or top < 2 or floor(top) != top: return false
	if not WeaponDef.numeric(curve.get("base")) or curve.base <= 0: return false
	return WeaponDef.numeric(curve.get("exponent")) and curve.exponent >= 0 and curve.exponent <= 4
