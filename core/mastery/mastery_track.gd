## One mastery line (WP-2.6), level 0..mastery_cap. +1 xp per landed, unparried, non-miss hit
## with a skill of this mastery. xp_to_next = mastery_xp_base + mastery_xp_per_level * level (rules, draft).
## At the cap further xp is rejected silently.
class_name MasteryTrack
extends RefCounted

signal leveled_up(mastery_id: StringName, level: int)

var mastery_id: StringName = &""
var level: int = 0
var xp: int = 0
var _cap: int = 0
var _base: int = 0
var _per_level: int = 0

func configure(id: StringName, rules: Dictionary, start_level: int = 0, start_xp: int = 0) -> bool:
	if id == &"" or not valid_rules(rules): return false
	var cap := int(rules.mastery_cap)
	if start_level < 0 or start_level > cap or start_xp < 0: return false
	var base := int(rules.mastery_xp_base)
	var per := int(rules.mastery_xp_per_level)
	if start_level == cap and start_xp != 0: return false
	if start_level < cap and start_xp >= base + per * start_level: return false
	mastery_id = id
	level = start_level
	xp = start_xp
	_cap = cap
	_base = base
	_per_level = per
	return true

func xp_to_next() -> int:
	return 0 if level >= _cap else _base + _per_level * level

## Returns true when xp was gained. `skill` is the SkillDef row used for the hit.
func record_hit(result: CombatResult, skill: Dictionary) -> bool:
	if result == null or not result.hit or result.parried or result.quality == &"miss": return false
	if StringName(str(skill.get("mastery", ""))) != mastery_id: return false
	return add_xp(1)

func add_xp(amount: int) -> bool:
	if _cap <= 0 or amount <= 0 or level >= _cap: return false
	xp += amount
	while level < _cap and xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		leveled_up.emit(mastery_id, level)
	if level >= _cap: xp = 0
	return true

static func valid_rules(rules: Dictionary) -> bool:
	for key in ["mastery_cap", "mastery_xp_base", "mastery_xp_per_level"]:
		var value: Variant = rules.get(key)
		if not WeaponDef.numeric(value) or value < 0 or floor(value) != value: return false
	return rules.mastery_cap > 0 and rules.mastery_cap <= 100 and rules.mastery_xp_base > 0
