class_name DefRegistry
extends RefCounted

var _weapons: Dictionary = {}
var _divisor: float
var skills: Dictionary = {}
var combos: Dictionary = {}
var combat_rules: Dictionary = {}
## Readable reason for the last skill schema rejection (WP-2.6); "" otherwise.
var load_error: String = ""

func load_defs(root: String = "res://data/defs") -> bool:
	load_error = ""
	var directory := root.path_join("weapons")
	if not DirAccess.dir_exists_absolute(directory): return false
	var rows: Array = []
	for file in DirAccess.get_files_at(directory):
		if file.ends_with(".json"):
			rows.append(_read(directory.path_join(file)))
	var rules := _read(root.path_join("rules/combat_rules.json"))
	var skill_dir := root.path_join("skills")
	if not DirAccess.dir_exists_absolute(skill_dir): return false
	var pending := {}
	for file in DirAccess.get_files_at(skill_dir):
		if not file.ends_with(".json"): continue
		var skill := _read(skill_dir.path_join(file))
		if skill.get("schema") != "skill@1" or skill.get("id") != file.get_basename(): return false
		if not skill.get("parryable") is bool: return false
		for key in ["multiplier", "flat", "poise_damage"]:
			if not WeaponDef.numeric(skill.get(key)) or skill[key] < 0: return false
		if floor(skill.poise_damage) != skill.poise_damage: return false
		if not ElementMatrix.valid_rules(rules.get("elements")) or not valid_skill_elements(skill, rules.elements):
			load_error = "%s: element/components must use combat_rules.elements and ratios summing to 1" % skill.id
			return false
		if skill.has("kind"):
			load_error = SkillExecutor.active_error(skill)
			if not load_error.is_empty(): return false
		pending[skill.id] = skill
	if not pending.has_all(["basic", "warrior_crocodile_tail"]): return false
	for key in ["armor_constant", "assist_multiplier", "poise_break_sec", "poise_reset_sec"]:
		if not WeaponDef.numeric(rules.get(key)) or rules[key] <= 0: return false
	if not WeaponDef.numeric(rules.get("crit_base")) or rules.crit_base < 0 or rules.crit_base > 1: return false
	if not _valid_table(rules.get("quality"), ["miss", "glancing", "normal", "critical", "weak_point", "perfect"]): return false
	if not _valid_table(rules.get("defense"), ["none", "guard", "shield", "parry_window"]): return false
	if not MasteryTrack.valid_rules(rules): return false
	var combo_dir := root.path_join("combos")
	if not DirAccess.dir_exists_absolute(combo_dir): return false
	var combo_rows: Array = []
	for file in DirAccess.get_files_at(combo_dir):
		if file.ends_with(".json"): combo_rows.append(_read(combo_dir.path_join(file)))
	var accepted := parse_combos(combo_rows, pending)
	if accepted.is_empty() or not configure(rules, rows): return false
	combos = accepted
	skills = pending
	combat_rules = rules
	return true

static func parse_combos(rows: Array, available: Dictionary) -> Dictionary:
	var seen := {}
	var result := {}
	for row in rows:
		if not row is Dictionary or row.get("schema") != "combo@1": return {}
		if not row.get("id") is String or row.id.is_empty() or result.has(row.id): return {}
		if not available.has(row.get("result_skill")): return {}
		if not WeaponDef.numeric(row.get("max_gap")) or row.max_gap <= 0: return {}
		if not row.get("sequence") is Array or row.sequence.is_empty(): return {}
		for family in row.sequence:
			if family not in ["atk_a", "atk_b", "atk_c", "atk_d"]: return {}
		var key := ",".join(row.sequence)
		if seen.has(key): return {}
		seen[key] = true
		result[row.id] = row.duplicate(true)
	return result

const DAMAGE_TYPES := ["slash", "pierce", "impact", "blast", "arcane", "spiritual"]

## skill@1 element (optional, default neutral) and optional components
## [{"type", "element", "ratio"}] whose ratios sum to 1 (docs/03 multi-type damage).
static func valid_skill_elements(skill: Dictionary, elements: Dictionary) -> bool:
	if skill.has("element") and not ElementMatrix.is_element(StringName(str(skill.element)), elements): return false
	if not skill.has("components"): return true
	if not skill.components is Array or skill.components.is_empty(): return false
	var total := 0.0
	for part in skill.components:
		if not part is Dictionary or not part.get("type") in DAMAGE_TYPES: return false
		if not part.get("element") is String or not ElementMatrix.is_element(StringName(part.element), elements): return false
		if not WeaponDef.numeric(part.get("ratio")) or part.ratio <= 0: return false
		total += part.ratio
	return absf(total - 1.0) <= 0.001

## Components of a hit: the skill's own list, else one component of the weapon's damage type
## and the skill's element (neutral by default).
static func skill_components(skill: Dictionary, weapon_type: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if skill.has("components"):
		for part in skill.components:
			out.append({"type": StringName(part.type), "element": StringName(part.element), "ratio": float(part.ratio)})
	else:
		out.append({"type": weapon_type, "element": StringName(str(skill.get("element", "neutral"))), "ratio": 1.0})
	return out

func _valid_table(table: Variant, keys: Array) -> bool:
	if not table is Dictionary or table.size() != keys.size(): return false
	for key in keys:
		if not WeaponDef.numeric(table.get(key)) or table[key] < 0: return false
	return true

func damage_type(id: String) -> StringName:
	return StringName(_weapons[id].damage_type) if _weapons.has(id) else &""

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return {}
	return parser.data

func configure(rules: Dictionary, rows: Array) -> bool:
	if rules.get("schema") != "rules@1" or rows.is_empty(): return false
	if not WeaponDef.numeric(rules.get("mastery_divisor")) or rules.mastery_divisor <= 0: return false
	var pending := {}
	for row in rows:
		if not row is Dictionary: return false
		var item := WeaponDef.parse(row)
		if item == null or pending.has(item.id): return false
		pending[item.id] = item
	_weapons = pending
	skills = {}
	combos = {}
	combat_rules = {}
	_divisor = rules.mastery_divisor
	return true

func attack(id: String, effective: Dictionary, mastery: Variant) -> Variant:
	var item: WeaponDef = _weapons.get(id)
	return item.attack(effective, mastery, _divisor) if item != null else null
