## WP-V.9: rust / freed state of each region (autoload "WorldState"). Regions come from
## data/defs/flow/regions.json; each starts "rust" and turns "freed" when CombatBus.boss_freed names its
## boss. Carried through the showcase and restored on Retry (SceneFlow "checkpoint" group); the menu
## starts a new run with every region rusted again.
extends Node

signal region_changed(region_id: StringName, state: StringName)

const PATH := "res://data/defs/flow/regions.json"

var regions := {}        # region id -> {"freed_by": boss id}
var look := {}
var states := {}         # region id -> &"rust" | &"freed"


func _ready() -> void:
	add_to_group(&"checkpoint")
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if row is Dictionary and row.get("schema") == "regions@1" and row.get("regions") is Dictionary:
		regions = row.regions
		look = row.get("look", {})
	reset()
	var bus := get_node_or_null("/root/CombatBus")
	if bus != null and bus.has_signal("boss_freed"):
		bus.boss_freed.connect(_on_boss_freed)
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null:
		flow.step_changed.connect(func(step: StringName) -> void:
			if step == &"menu":
				reset())


func reset() -> void:
	states.clear()
	for id in regions:
		states[StringName(id)] = &"rust"


func state(region_id: StringName) -> StringName:
	return states.get(region_id, &"")


func is_freed(region_id: StringName) -> bool:
	return state(region_id) == &"freed"


## Sets a region's state. False for an unknown region or state.
func set_state(region_id: StringName, value: StringName) -> bool:
	if not states.has(region_id) or not value in [&"rust", &"freed"]:
		return false
	if states[region_id] != value:
		states[region_id] = value
		region_changed.emit(region_id, value)
	return true


func _on_boss_freed(boss_id: StringName) -> void:
	for id in regions:
		if String(regions[id].get("freed_by", "")) == String(boss_id):
			set_state(StringName(id), &"freed")


func checkpoint_key() -> String:
	return "world_state"


func checkpoint_save() -> Dictionary:
	var out := {}
	for id in states:
		out[String(id)] = String(states[id])
	return out


func checkpoint_load(data: Dictionary) -> bool:
	for id in data:
		if not states.has(StringName(id)) or not data[id] in ["rust", "freed"]:
			return false
	for id in data:
		states[StringName(id)] = StringName(data[id])
	return true
