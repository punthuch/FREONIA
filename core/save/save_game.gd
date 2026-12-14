## SaveGame v3 (WP-3.7, WP-A.2c, docs/13): one document for every P3 system, loaded atomically.
## save_data() -> {"version":3, "attributes":{v1}, "progression":{}, "classes":{}, "loadout":{},
## "inventory":{}, "quests":{}, "flags":{}, "wardrobe":{}}. v1 and v2 saves migrate on load (v2 gets the
## default wardrobe). The wardrobe is optional: attach_wardrobe(); without one the block is {} and ignored.
## load_data(): if any block is wrong, nothing changes:
## live systems are snapshotted, blocks applied in dependency order, and on the first failure
## every already-applied system is restored from its snapshot.
class_name SaveGame
extends RefCounted

const VERSION := 3
const BLOCKS := ["attributes", "progression", "classes", "loadout", "inventory", "quests", "flags", "wardrobe"]

var _attrs: RefCounted
var _progression: CharacterProgression
var _classes: ClassBook
var _loadout: Loadout
var _inventory: Inventory
var _quests: QuestRunner
var _wardrobe: Wardrobe
var _known_skills: Callable
## Test hook: stop save_to after this many steps (1 temp written, 2 old .bak removed, 3 slot moved to .bak).
var _interrupt_after: int = -1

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

## WP-A.2c: saves and loads this Wardrobe in the "wardrobe" block. Once, after setup.
func attach_wardrobe(wardrobe: Wardrobe) -> bool:
	if _attrs == null or _wardrobe != null or wardrobe == null or wardrobe.slots.is_empty(): return false
	_wardrobe = wardrobe
	return true

func save_data() -> Dictionary:
	if _attrs == null: return {}
	var quest_state := _quests.save_data()
	return {"version": VERSION, "attributes": _attrs.save_data(), "progression": _progression.save_data(),
		"classes": _classes.save_data(), "loadout": _loadout.save_data(), "inventory": _inventory.save_data(),
		"quests": quest_state.quests, "flags": quest_state.flags,
		"wardrobe": _wardrobe.save_data() if _wardrobe != null else {}}

func load_data(data: Dictionary) -> bool:
	if _attrs != null and _whole(data.get("version")) and int(data.version) == 1: data = _migrate_v1(data)
	if _attrs != null and _whole(data.get("version")) and int(data.version) == 2: data = _migrate_v2(data)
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
		func(d: Dictionary) -> bool: return _load_wardrobe(d.wardrobe),
	]
	for i in steps.size():
		if steps[i].call(clean): continue
		# Restore every system (attributes first, so inventory re-applies its modifiers).
		for step in steps: step.call(backup)
		return false
	return true

func _load_wardrobe(block: Dictionary) -> bool:
	if _wardrobe == null: return block.is_empty()
	return _wardrobe.load_data(_wardrobe.default_data() if block.is_empty() else block)

## v2 saves had no wardrobe: an empty block (defaults on load).
func _migrate_v2(v2: Dictionary) -> Dictionary:
	var out := v2.duplicate()
	if out.has("wardrobe"): return {}
	out.version = VERSION
	out.wardrobe = {}
	return out

## v1 saves held only the attributes document. Wrap it into v2 with fresh other blocks
## (progression at the same level with 0 EXP); load_data then validates it like any v2 save.
func _migrate_v1(v1: Dictionary) -> Dictionary:
	return {"version": VERSION, "attributes": v1,
		"progression": {"level": v1.get("level"), "exp": 0},
		"classes": {"active": "", "levels": {}},
		"loadout": {"id": String(_loadout.id), "unlocked": [], "equipped": {}},
		"inventory": {"bag": {}, "equipped": {}}, "quests": {}, "flags": {}, "wardrobe": {}}

func to_json() -> String:
	return JSON.stringify(save_data(), "  ")

func load_json(text: String) -> bool:
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary: return false
	return load_data(parser.data)

## Crash-safe write: (1) write <slot>.tmp, (2) drop the old <slot>.bak, (3) move the current slot
## to <slot>.bak, (4) move .tmp into the slot. At every point either the slot or .bak holds a
## complete earlier save; load_from() falls back to .bak.
func save_to(path: String) -> bool:
	if _attrs == null: return false
	var temp := path + ".tmp"
	var backup := path + ".bak"
	var text := to_json()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	file.store_string(text.left(text.length() / 2) if _interrupt_after == 0 else text)
	file.close()
	if _interrupt_after in [0, 1]: return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup) and DirAccess.remove_absolute(backup) != OK: return false
		if _interrupt_after == 2: return false
		if DirAccess.rename_absolute(path, backup) != OK: return false
	if _interrupt_after == 3: return false
	return DirAccess.rename_absolute(temp, path) == OK

## Loads the slot; if it is missing or fails validation, loads <slot>.bak instead.
func load_from(path: String) -> bool:
	if FileAccess.file_exists(path) and load_json(FileAccess.get_file_as_string(path)): return true
	var backup := path + ".bak"
	return FileAccess.file_exists(backup) and load_json(FileAccess.get_file_as_string(backup))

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
