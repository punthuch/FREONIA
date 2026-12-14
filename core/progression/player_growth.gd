## C-04: the player's growth in one place (docs/02, docs/10 SYS_PROGRESSION/SYS_MASTERY): character
## level and EXP (CharacterProgression → attribute points), attribute allocation and retraining, and
## mastery lines that rise from landed hits. Pure and deterministic; the scene feeds it events.
## save_data()/load_data() are atomic: a bad block changes nothing.
class_name PlayerGrowth
extends RefCounted

signal leveled_up(level: int)
signal mastery_leveled(mastery_id: StringName, level: int)
signal changed

var attrs: RefCounted                     # core/attributes/character_attributes.gd
var progression: CharacterProgression
var masteries := {}                       # mastery id -> MasteryTrack
var _rewards := {}
var _combat_rules := {}
var _exp_rules := {}

## attrs: the actor's CharacterAttributes. rewards: exp_rewards@1. Returns false (unset) when invalid.
func setup(attributes: RefCounted, exp_rules: Dictionary, rewards: Dictionary, combat_rules: Dictionary) -> bool:
	if attrs != null or attributes == null or not attributes.has_method("allocate"): return false
	if rewards.get("schema") != "exp_rewards@1" or not rewards.get("enemies") is Dictionary: return false
	for id in rewards.enemies:
		var v: Variant = rewards.enemies[id]
		if not WeaponDef.numeric(v) or v < 0 or floor(v) != v: return false
	var prog := CharacterProgression.new()
	if not prog.setup(attributes, exp_rules): return false
	var tracks := {}
	for m in rewards.get("masteries", []):
		var t := MasteryTrack.new()
		if not t.configure(StringName(m), combat_rules): return false
		t.leveled_up.connect(_on_mastery_level)     # method callables: no reference cycle
		tracks[StringName(m)] = t
	attrs = attributes
	progression = prog
	masteries = tracks
	_rewards = rewards
	_combat_rules = combat_rules
	_exp_rules = exp_rules
	progression.leveled_up.connect(_on_level)
	return true

func _on_level(lv: int) -> void:
	leveled_up.emit(lv)

func _on_mastery_level(id: StringName, lv: int) -> void:
	mastery_leveled.emit(id, lv)

func level() -> int:
	return progression.level() if progression != null else 0

func exp_points() -> int:
	return progression.track.points if progression != null else 0

func exp_to_next() -> int:
	return progression.track.exp_to_next() if progression != null else 0

## EXP for defeating an enemy by def id; an instance id like "wild_cock_2" matches its def by prefix.
func exp_for(enemy_id: StringName) -> int:
	var id := String(enemy_id)
	var best := ""
	for key in _rewards.get("enemies", {}):
		if (id == key or id.begins_with(key + "_")) and key.length() > best.length(): best = key
	return int(_rewards.enemies[best]) if best != "" else 0

## Returns levels gained.
func add_exp(amount: int) -> int:
	if progression == null or amount <= 0: return 0
	var gained := progression.add_exp(amount)
	changed.emit()
	return gained

func defeated(enemy_id: StringName) -> int:
	return add_exp(exp_for(enemy_id))

## A landed hit by the player: trains the skill's mastery, or the weapon's for basic attacks.
func record_hit(result: CombatResult, skill: Dictionary, weapon_id: StringName) -> bool:
	var row := skill
	if str(skill.get("mastery", "")) == "":
		var m := str(_rewards.get("weapon_mastery", {}).get(String(weapon_id), ""))
		if m == "": return false
		row = {"mastery": m}
	var t: MasteryTrack = masteries.get(StringName(str(row.mastery)))
	if t == null: return false
	var ok := t.record_hit(result, row)
	if ok: changed.emit()
	return ok

func mastery_level(id: StringName) -> int:
	var t: MasteryTrack = masteries.get(id)
	return t.level if t != null else 0

## Spends points on several attributes at once ({id: count}); all or nothing.
func allocate_many(plan: Dictionary) -> bool:
	if attrs == null: return false
	var before: Dictionary = attrs.save_data()
	for id in plan:
		var n: Variant = plan[id]
		if not WeaponDef.numeric(n) or n < 0 or floor(n) != n:
			attrs.load_data(before)
			return false
		for _i in int(n):
			if not attrs.allocate(String(id)):
				attrs.load_data(before)
				return false
	changed.emit()
	return true

func retrain() -> void:
	if attrs == null: return
	attrs.retrain()
	changed.emit()

func save_data() -> Dictionary:
	var ms := {}
	for id in masteries: ms[String(id)] = {"level": masteries[id].level, "xp": masteries[id].xp}
	return {"attributes": attrs.save_data(), "progression": progression.save_data(), "mastery": ms}

## Atomic: validates everything on copies first, then commits.
func load_data(data: Dictionary) -> bool:
	if attrs == null or not data.get("attributes") is Dictionary or not data.get("progression") is Dictionary \
			or not data.get("mastery", {}) is Dictionary:
		return false
	var probe: RefCounted = attrs.get_script().new()
	if not probe.load_data(data.attributes): return false
	var prog := CharacterProgression.new()
	if not prog.setup(probe, _exp_rules) or not prog.load_data(data.progression): return false
	var tracks := {}
	for id in masteries:
		var row: Variant = data.mastery.get(String(id), {"level": 0, "xp": 0})
		if not row is Dictionary: return false
		var t := MasteryTrack.new()
		if not t.configure(id, _combat_rules, int(row.get("level", -1)), int(row.get("xp", -1))): return false
		tracks[id] = t
	# Commit.
	attrs.load_data(data.attributes)
	progression.track.level = prog.track.level
	progression.track.points = prog.track.points
	for id in tracks:
		masteries[id].level = tracks[id].level
		masteries[id].xp = tracks[id].xp
	changed.emit()
	return true
