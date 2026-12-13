extends RefCounted
signal changed
const Rules = preload("res://core/attributes/attribute_rules.gd")
var _level := 1
var _allocated := {}
var _training := {}
var _master := {}
var _modifiers := {}
func level() -> int:
	return _level
func set_level(value: int) -> bool:
	if value < _level or value > Rules.MAX_LEVEL:
		return false
	if value == _level: return true
	_level = value
	changed.emit()
	return true
func spent() -> int:
	var total := 0
	for id in Rules.IDS:
		total += Rules.cost(Rules.BASE + int(_allocated.get(id, 0)))
	return total
func remaining() -> int:
	return Rules.budget(_level) - spent()
func permanent(id: String) -> int:
	if not Rules.IDS.has(id): return 0
	return Rules.BASE + int(_allocated.get(id, 0)) + int(_training.get(id, 0)) + int(_master.get(id, 0))
func allocate(id: String) -> bool:
	if not Rules.IDS.has(id) or permanent(id) >= Rules.CAP: return false
	var current := Rules.BASE + int(_allocated.get(id, 0))
	if remaining() < Rules.cost(current + 1) - Rules.cost(current): return false
	_allocated[id] = current + 1 - Rules.BASE
	changed.emit()
	return true
func grant_bonus(id: String, amount: int, source: String) -> bool:
	if not Rules.IDS.has(id) or amount <= 0 or amount > Rules.CAP - permanent(id): return false
	if source != "training" and source != "master": return false
	var target := _training if source == "training" else _master
	target[id] = int(target.get(id, 0)) + amount
	changed.emit()
	return true
func retrain() -> void:
	if _allocated.is_empty(): return
	_allocated.clear()
	changed.emit()
func set_modifier(source_id: String, values: Dictionary) -> bool:
	if source_id.is_empty(): return false
	for id in values:
		if not Rules.IDS.has(id) or typeof(values[id]) != TYPE_INT: return false
	if _modifiers.has(source_id) and _modifiers[source_id] == values: return true
	_modifiers[source_id] = values.duplicate(true)
	changed.emit()
	return true
func remove_modifier(source_id: String) -> void:
	if not _modifiers.erase(source_id): return
	changed.emit()
func effective(id: String) -> int:
	if not Rules.IDS.has(id): return 0
	var value := permanent(id)
	for source in _modifiers.values():
		value += int(source.get(id, 0))
	return maxi(0, value)
func snapshot() -> Dictionary:
	var result := {}
	for id in Rules.IDS: result[id] = effective(id)
	return result
func save_data() -> Dictionary:
	return {"version": 1, "level": _level, "allocated": _allocated.duplicate(), "training": _training.duplicate(), "master": _master.duplicate()}
func load_json(text: String) -> bool:
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary: return false
	var data: Dictionary = parser.data
	if not _normalize(data, "version", 1) or not _normalize(data, "level", Rules.MAX_LEVEL):
		return false
	for key in ["allocated", "training", "master"]:
		if not data.get(key) is Dictionary: return false
		for id in data[key]:
			if not _normalize(data[key], id, Rules.CAP - Rules.BASE): return false
	return load_data(data)

func _normalize(group: Dictionary, key: String, limit: int) -> bool:
	var value: Variant = group.get(key)
	if typeof(value) == TYPE_INT: return true
	if typeof(value) != TYPE_FLOAT or not is_finite(value) or value < 0 or value > limit or floor(value) != value:
		return false
	group[key] = int(value)
	return true

func load_data(data: Dictionary) -> bool:
	if typeof(data.get("version")) != TYPE_INT or data.version != 1: return false
	var lv = data.get("level")
	if typeof(lv) != TYPE_INT or lv < 1 or lv > Rules.MAX_LEVEL: return false
	var groups := []
	for key in ["allocated", "training", "master"]:
		var group = data.get(key)
		if not group is Dictionary: return false
		var clean := {}
		for id in group:
			if not Rules.IDS.has(id) or typeof(group[id]) != TYPE_INT or group[id] < 0 or group[id] > Rules.CAP - Rules.BASE: return false
			clean[id] = int(group[id])
		groups.append(clean)
	var total := 0
	for id in Rules.IDS:
		var a := int(groups[0].get(id, 0))
		if Rules.BASE + a + int(groups[1].get(id, 0)) + int(groups[2].get(id, 0)) > Rules.CAP: return false
		total += Rules.cost(Rules.BASE + a)
	if total > Rules.budget(int(lv)): return false
	if _modifiers.is_empty() and _level == lv and _allocated == groups[0] and _training == groups[1] and _master == groups[2]:
		return true
	_level = int(lv)
	_allocated = groups[0]
	_training = groups[1]
	_master = groups[2]
	_modifiers.clear()
	changed.emit()
	return true
