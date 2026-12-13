## Classes and teachers (WP-3.2, SYS_CLASS, docs/01/00). One active class; switching keeps every
## earned class level; a class never studied starts at level 1. Teachers grant their class
## once their required trials are passed. Class levels use LevelTrack with the "class" curve.
class_name ClassBook
extends RefCounted

signal class_changed(class_id: StringName)
signal class_leveled_up(class_id: StringName, level: int)

var active: StringName = &""
var _known_classes := {}    # class@1 ids available in data
var _tracks := {}           # class id -> LevelTrack (studied classes only)
var _curve := {}

func setup(class_rows: Array, exp_rules: Dictionary) -> bool:
	if not _curve.is_empty() or class_rows.is_empty(): return false
	if exp_rules.get("schema") != "exp_rules@1" or not LevelTrack.valid_curve(exp_rules.get("class")): return false
	var known := {}
	for row in class_rows:
		if not valid_class(row) or known.has(row.id): return false
		known[StringName(row.id)] = row.duplicate(true)
	_known_classes = known
	_curve = exp_rules["class"].duplicate()
	return true

func studied(class_id: StringName) -> bool:
	return _tracks.has(class_id)

func class_level(class_id: StringName = &"") -> int:
	var id := active if class_id == &"" else class_id
	return _tracks[id].level if _tracks.has(id) else 0

## Switches the active class; the old class keeps its level and EXP.
func switch_to(class_id: StringName) -> bool:
	if _curve.is_empty() or not _known_classes.has(class_id): return false
	if class_id == active: return true
	if not _tracks.has(class_id):
		var track := LevelTrack.new()
		if not track.configure(_curve): return false
		_tracks[class_id] = track
	active = class_id
	class_changed.emit(class_id)
	return true

## A teacher (teacher@1) teaches its class when all requires_trials are passed.
func can_learn_from(teacher: Dictionary, passed_trials: Array) -> bool:
	if not valid_teacher(teacher) or not _known_classes.has(StringName(teacher["class"])): return false
	for trial in teacher.requires_trials:
		if not trial in passed_trials: return false
	return true

func learn_from(teacher: Dictionary, passed_trials: Array) -> bool:
	return can_learn_from(teacher, passed_trials) and switch_to(StringName(teacher["class"]))

## Class EXP goes to the active class only. Returns levels gained.
func add_class_exp(amount: int) -> int:
	if not _tracks.has(active): return 0
	var track: LevelTrack = _tracks[active]
	var before := track.level
	var gained := track.add_exp(amount)
	for lv in range(before + 1, track.level + 1): class_leveled_up.emit(active, lv)
	return gained

## SaveGame v2 block "classes": {"active", "levels": {id: {"level","exp"}}}.
func save_data() -> Dictionary:
	var levels := {}
	for id in _tracks: levels[String(id)] = _tracks[id].save_data()
	return {"active": String(active), "levels": levels}

## Atomic; no signals.
func load_data(data: Dictionary) -> bool:
	if _curve.is_empty() or not data.get("active") is String or not data.get("levels") is Dictionary: return false
	var tracks := {}
	for key in data.levels:
		var entry: Variant = data.levels[key]
		if not key is String or not _known_classes.has(StringName(key)) or not entry is Dictionary: return false
		for field in ["level", "exp"]:
			var value: Variant = entry.get(field)
			if not WeaponDef.numeric(value) or floor(value) != value: return false
		var track := LevelTrack.new()
		if not track.configure(_curve, int(entry.level), int(entry.exp)): return false
		tracks[StringName(key)] = track
	var next := StringName(data.active)
	if next != &"" and not tracks.has(next): return false
	_tracks = tracks
	active = next
	return true

static func valid_class(row: Variant) -> bool:
	return row is Dictionary and row.get("schema") == "class@1" and row.get("id") is String \
		and row.id.begins_with("class_") and row.get("label_key") is String and row.get("loadout") is String

static func valid_teacher(row: Variant) -> bool:
	if not row is Dictionary or row.get("schema") != "teacher@1": return false
	if not row.get("id") is String or row.id.is_empty() or not row.get("class") is String: return false
	for key in ["requires_trials", "trials"]:
		if not row.get(key) is Array: return false
		for trial in row[key]:
			if not trial is String or trial.is_empty(): return false
	return true
