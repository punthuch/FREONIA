## Skill loadout (WP-3.3, docs/01, docs/10 SYS_LOADOUT). A fixed number of slots from loadout@1 data;
## each slot unlocks by default, by reaching a rank, or by passing a trial. Unlocks are permanent
## and emit CombatBus.loadout_slot_unlocked(slot_index) on the injected emitter.
class_name Loadout
extends RefCounted

var id: StringName = &""
var _ranks: Array[String] = []
var _slots := {}            # index -> {"rule": "default"|"rank"|"trial", "value": String}
var _order: Array[int] = []
var _unlocked := {}         # index -> true
var _equipped := {}         # index -> StringName skill id
var _emitter: Object

## row = loadout@1, ranks = Loadout.rank_ids(progression_rules) (lowest first), emitter needs loadout_slot_unlocked.
func configure(row: Dictionary, ranks: Array, emitter: Object) -> bool:
	if id != &"" or emitter == null or not emitter.has_signal("loadout_slot_unlocked"): return false
	if not valid_ranks(ranks) or not valid_def(row, ranks): return false
	id = StringName(row.id)
	_emitter = emitter
	for rank in ranks: _ranks.append(rank)
	for slot in row.slots:
		var index := int(slot.index)
		_order.append(index)
		if slot.has("unlock"): _slots[index] = {"rule": "default", "value": ""}
		elif slot.has("unlock_rank"): _slots[index] = {"rule": "rank", "value": slot.unlock_rank}
		else: _slots[index] = {"rule": "trial", "value": slot.unlock_trial}
		if _slots[index].rule == "default": _unlocked[index] = true
	_order.sort()
	return true

func slot_indices() -> Array[int]:
	return _order.duplicate()

func is_unlocked(index: int) -> bool:
	return _unlocked.has(index)

## Re-checks rank and trial rules. Returns newly unlocked indices (ascending) and emits one signal each.
## Unknown ranks unlock nothing. Already-unlocked slots never re-emit.
func refresh(rank: String, passed_trials: Array) -> Array[int]:
	var fresh: Array[int] = []
	if id == &"": return fresh
	var level := _ranks.find(rank)
	for index in _order:
		if _unlocked.has(index): continue
		var slot: Dictionary = _slots[index]
		var ok := false
		if slot.rule == "rank": ok = level >= 0 and level >= _ranks.find(slot.value)
		elif slot.rule == "trial": ok = slot.value in passed_trials
		if ok:
			_unlocked[index] = true
			fresh.append(index)
	for index in fresh: _emitter_emit(index)
	return fresh

## Puts a known skill into an unlocked slot. A skill can occupy one slot only; equipping it
## elsewhere moves it. `known` is the actor's learned skill ids.
func equip(index: int, skill_id: StringName, known: Array) -> bool:
	if not _unlocked.has(index) or skill_id == &"": return false
	if not (skill_id in known or String(skill_id) in known): return false
	for other in _equipped.keys():
		if _equipped[other] == skill_id: _equipped.erase(other)
	_equipped[index] = skill_id
	return true

func clear(index: int) -> bool:
	return _equipped.erase(index)

func skill_at(index: int) -> StringName:
	return _equipped.get(index, &"")

func equipped() -> Array[StringName]:
	var out: Array[StringName] = []
	for index in _order:
		if _equipped.has(index): out.append(_equipped[index])
	return out

## Save block for SaveGame v2 ("loadout"): {"id", "unlocked":[int], "equipped":{"<index>": skill}}.
func save_data() -> Dictionary:
	var unlocked: Array = []
	for index in _order:
		if _unlocked.has(index): unlocked.append(index)
	var slots := {}
	for index in _equipped: slots[str(index)] = String(_equipped[index])
	return {"id": String(id), "unlocked": unlocked, "equipped": slots}

## Atomic: on any invalid field nothing changes. Restores without emitting signals.
func load_data(data: Dictionary, known: Array) -> bool:
	if id == &"" or data.get("id") != String(id): return false
	if not data.get("unlocked") is Array or not data.get("equipped") is Dictionary: return false
	var unlocked := {}
	for value in data.unlocked:
		if not WeaponDef.numeric(value) or floor(value) != value or not _slots.has(int(value)): return false
		unlocked[int(value)] = true
	for index in _order:
		if _slots[index].rule == "default": unlocked[index] = true
	var equipped := {}
	var seen := {}
	for key in data.equipped:
		if not key is String or not key.is_valid_int(): return false
		var index: int = key.to_int()
		var skill: Variant = data.equipped[key]
		if not unlocked.has(index) or not skill is String or skill.is_empty() or seen.has(skill): return false
		if not (skill in known or StringName(skill) in known): return false
		seen[skill] = true
		equipped[index] = StringName(skill)
	_unlocked = unlocked
	_equipped = equipped
	return true

func _emitter_emit(index: int) -> void:
	_emitter.emit_signal(&"loadout_slot_unlocked", index)

## Rank ids (lowest first) from progression_rules@1 ({"ranks":[{"id","label_th"}]}); [] if invalid.
static func rank_ids(rules: Dictionary) -> Array:
	if rules.get("schema") != "progression_rules@1" or not rules.get("ranks") is Array: return []
	var ids := []
	for rank in rules.ranks:
		if not rank is Dictionary or not rank.get("id") is String or not rank.id.begins_with("rank_"): return []
		if not rank.get("label_th") is String or rank.label_th.is_empty(): return []
		ids.append(rank.id)
	return ids if valid_ranks(ids) else []

static func valid_ranks(ranks: Array) -> bool:
	if ranks.is_empty(): return false
	var seen := {}
	for rank in ranks:
		if not rank is String or rank.is_empty() or seen.has(rank): return false
		seen[rank] = true
	return true

## loadout@1 (docs/13): slots with unique positive indices, exactly one unlock rule each.
static func valid_def(row: Dictionary, ranks: Array) -> bool:
	if row.get("schema") != "loadout@1" or not row.get("id") is String or row.id.is_empty(): return false
	if not row.get("slots") is Array or row.slots.is_empty(): return false
	var seen := {}
	var has_default := false
	for slot in row.slots:
		if not slot is Dictionary: return false
		var index: Variant = slot.get("index")
		if not WeaponDef.numeric(index) or index < 1 or floor(index) != index or seen.has(int(index)): return false
		seen[int(index)] = true
		var rules := 0
		for key in ["unlock", "unlock_rank", "unlock_trial"]:
			if slot.has(key): rules += 1
		if rules != 1: return false
		if slot.has("unlock"):
			if slot.unlock != "default": return false
			has_default = true
		elif slot.has("unlock_rank"):
			if not slot.unlock_rank in ranks: return false
		elif not slot.unlock_trial is String or slot.unlock_trial.is_empty(): return false
	return has_default
