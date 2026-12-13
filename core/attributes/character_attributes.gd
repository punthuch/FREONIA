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
	if not Rules.IDS.has(id) or amount <= 0 or permanent(id) + amount > Rules.CAP: return false
	if source != "training" and source != "master": return false
	var target := _training if source == "training" else _master
	target[id] = int(target.get(id, 0)) + amount
	changed.emit()
	return true
func retrain() -> void:
	_allocated.clear()
	changed.emit()
func set_modifier(source_id: String, values: Dictionary) -> bool:
	if source_id.is_empty(): return false
	for id in values:
		if not Rules.IDS.has(id) or typeof(values[id]) != TYPE_INT: return false
	_modifiers[source_id] = values.duplicate(true)
	changed.emit()
	return true
func remove_modifier(source_id: String) -> void:
	_modifiers.erase(source_id)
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
func load_data(data: Dictionary) -> bool:
	if data.get("version") != 1: return false
	var lv = data.get("level")
	if not _whole(lv) or lv < 1 or lv > Rules.MAX_LEVEL: return false
	var groups := []
	for key in ["allocated", "training", "master"]:
		var group = data.get(key)
		if not group is Dictionary: return false
		var clean := {}
		for id in group:
			if not Rules.IDS.has(id) or not _whole(group[id]) or group[id] < 0 or group[id] > 90: return false
			clean[id] = int(group[id])
		groups.append(clean)
	var total := 0
	for id in Rules.IDS:
		var a := int(groups[0].get(id, 0))
		if Rules.BASE + a + int(groups[1].get(id, 0)) + int(groups[2].get(id, 0)) > Rules.CAP: return false
		total += Rules.cost(Rules.BASE + a)
	if total > Rules.budget(int(lv)): return false
	_level = int(lv)
	_allocated = groups[0]
	_training = groups[1]
	_master = groups[2]
	_modifiers.clear()
	changed.emit()
	return true
func _whole(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or (typeof(value) == TYPE_FLOAT and is_finite(value) and floor(value) == value)
