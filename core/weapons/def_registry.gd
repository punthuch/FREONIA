class_name DefRegistry
extends RefCounted

var _weapons: Dictionary = {}
var _divisor: float

func load_defs(root: String = "res://data/defs") -> bool:
	var directory := root.path_join("weapons")
	if not DirAccess.dir_exists_absolute(directory): return false
	var rows: Array = []
	for file in DirAccess.get_files_at(directory):
		if file.ends_with(".json"):
			rows.append(_read(directory.path_join(file)))
	return configure(_read(root.path_join("rules/combat_rules.json")), rows)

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
	_divisor = rules.mastery_divisor
	return true

func attack(id: String, effective: Dictionary, mastery: Variant) -> Variant:
	var item: WeaponDef = _weapons.get(id)
	return item.attack(effective, mastery, _divisor) if item != null else null
