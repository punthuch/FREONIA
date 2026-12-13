## SaveGame v2 (WP-3.7, docs/13): one document for every P3 system, loaded atomically.
## save_data() -> {"version":2, "attributes":{v1}, "progression":{}, "classes":{}, "loadout":{},
## "inventory":{}, "quests":{}, "flags":{}}. load_data(): if any block is wrong, nothing changes:
## live systems are snapshotted, blocks applied in dependency order, and on the first failure
## every already-applied system is restored from its snapshot.
class_name SaveGame
extends RefCounted

const VERSION := 2
const BLOCKS := ["attributes", "progression", "classes", "loadout", "inventory", "quests", "flags"]

var _attrs: RefCounted
var _progression: CharacterProgression
var _classes: ClassBook
var _loadout: Loadout
var _inventory: Inventory
var _quests: QuestRunner
var _known_skills: Callable

## known_skills: Callable returning the learned skill ids the loadout may hold.
func setup(attrs: RefCounted, progression: CharacterProgression, classes: ClassBook, loadout: Loadout,
		inventory: Inventory, quests: QuestRunner, known_skills: Callable) -> bool:
	if _attrs != null: return false
	for part in [attrs, progression, classes, loadout, inventory, quests]:
		if part == null: return false
	if not attrs.has_method("load_data") or not known_skills.is_valid(): return false
	_attrs = attrs
	_progression = progression
	_classes = classes
	_loadout = loadout
	_inventory = inventory
	_quests = quests
	_known_skills = known_skills
	return true

func save_data() -> Dictionary:
	if _attrs == null: return {}
	var quest_state := _quests.save_data()
	return {"version": VERSION, "attributes": _attrs.save_data(), "progression": _progression.save_data(),
		"classes": _classes.save_data(), "loadout": _loadout.save_data(), "inventory": _inventory.save_data(),
		"quests": quest_state.quests, "flags": quest_state.flags}

func load_data(data: Dictionary) -> bool:
	if _attrs == null or not _whole(data.get("version")) or int(data.version) != VERSION: return false
	if data.size() != BLOCKS.size() + 1: return false
	for key in BLOCKS:
		if not data.get(key) is Dictionary: return false
	var clean: Dictionary = _ints(data)
	var backup := save_data()
	var steps := [
		func(d: Dictionary) -> bool: return _attrs.load_data(d.attributes),
		func(d: Dictionary) -> bool: return _progression.load_data(d.progression),
		func(d: Dictionary) -> bool: return _classes.load_data(d.classes),
		func(d: Dictionary) -> bool: return _loadout.load_data(d.loadout, _known_skills.call()),
		func(d: Dictionary) -> bool: return _inventory.load_data(d.inventory, _attrs),
		func(d: Dictionary) -> bool: return _quests.load_data({"quests": d.quests, "flags": d.flags}),
	]
	for i in steps.size():
		if steps[i].call(clean): continue
		# Restore every system (attributes first, so inventory re-applies its modifiers).
		for step in steps: step.call(backup)
		return false
	return true

func to_json() -> String:
	return JSON.stringify(save_data(), "  ")

func load_json(text: String) -> bool:
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary: return false
	return load_data(parser.data)

## Writes atomically: temp file first, then rename over the target.
func save_to(path: String) -> bool:
	if _attrs == null: return false
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	file.store_string(to_json())
	file.close()
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK: return false
	return DirAccess.rename_absolute(temp, path) == OK

func load_from(path: String) -> bool:
	return FileAccess.file_exists(path) and load_json(FileAccess.get_file_as_string(path))

# JSON numbers are floats; whole finite floats become ints so every system sees TYPE_INT.
static func _ints(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key in value: out[key] = _ints(value[key])
		return out
	if value is Array:
		return value.map(func(v: Variant) -> Variant: return _ints(v))
	if value is float and _whole(value): return int(value)
	return value

static func _whole(value: Variant) -> bool:
	return WeaponDef.numeric(value) and is_finite(value) and floor(value) == value
