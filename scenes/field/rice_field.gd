## WP-V.4: greybox rice field. Reuses the arena (player, camera, input, HUD, wardrobe) without the camp
## props, spawns the field enemies from data/defs/flow/rice_field.json, and lets hits take HP on both
## sides (player defeat -> SceneFlow retry). A defeated enemy is removed and comes back after
## respawn_sec at its spot. goal_defeats defeats set the exit flag that moves the showcase on.
extends Node3D

const ARENA := preload("res://scenes/arena/arena_grey.tscn")
const LAYOUT_PATH := "res://data/defs/flow/rice_field.json"

signal enemy_defeated(actor_id: StringName, total: int)

var arena: Node3D
var player: CharacterBody3D
var layout: Dictionary = {}
var enemies := {}             # actor id -> {node, spawn index}
var defeats := 0
var goal_label: Label
var _serial := 0
var _done := false


func _ready() -> void:
	layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	arena = ARENA.instantiate() as Node3D
	arena.name = "Arena"
	add_child(arena)
	for n in ["TrainingDummy", "SoldierSpear", "TeacherWarrior"]:
		var node := arena.get_node_or_null(n)
		if node != null:
			arena.remove_child(node)
			node.queue_free()
	arena.set("dummy", null)
	arena.set("soldier", null)
	player = arena.get_node("Player") as CharacterBody3D
	player.global_position = _vec(layout.get("player_spawn", [0, 0.9, 6]))
	(player.get_node("CombatActor") as CombatActor).takes_damage = true
	var spawns: Array = layout.get("spawns", [])
	for i in spawns.size():
		spawn(i)
	var bus := get_node_or_null("/root/CombatBus")
	if bus != null:
		bus.actor_died.connect(_on_actor_died)
	var look := RustLook.new()
	look.setup(&"region_rice_plain")
	add_child(look)
	var layer := CanvasLayer.new()
	layer.name = "FieldHud"
	add_child(layer)
	goal_label = Label.new()
	goal_label.name = "Goal"
	goal_label.position = Vector2(20, 16)
	goal_label.add_theme_font_size_override("font_size", 22)
	layer.add_child(goal_label)
	_refresh_goal()


## Spawns the enemy of spawn row `index`. Returns the node.
func spawn(index: int) -> EnemyController:
	var row: Dictionary = layout.spawns[index]
	_serial += 1
	var size := _vec(row.get("size", [0.7, 1.6, 0.7]))
	var c: Array = row.get("color", [0.7, 0.3, 0.3])
	var e := FieldEnemy.build(String(row.def), str(_serial), size, Color(c[0], c[1], c[2]), float(row.get("speed", 3.0)))
	arena.add_child(e)
	e.global_position = _vec(row.get("at", [0, 0, 0]))
	if arena.has_method("apply_paper_doll"):
		arena.call("apply_paper_doll", e)
	enemies[e.combat_actor.actor_id] = {"node": e, "spawn": index}
	return e


func _on_actor_died(actor_id: StringName) -> void:
	if not enemies.has(actor_id):
		return
	var entry: Dictionary = enemies[actor_id]
	enemies.erase(actor_id)
	defeats += 1
	_refresh_goal()
	enemy_defeated.emit(actor_id, defeats)
	# Bound methods, not lambdas: the timers belong to the SceneTree and may fire after this field
	# (and the enemy) are gone; a bound callable on a freed object is dropped quietly (V.17 bug bash).
	get_tree().create_timer(float(layout.get("remove_after_sec", 1.2)), false).timeout.connect(_remove_body.bind(weakref(entry.node)))
	get_tree().create_timer(float(layout.get("respawn_sec", 6.0)), false).timeout.connect(_respawn.bind(entry.spawn))
	if not _done and defeats >= int(layout.get("goal_defeats", 6)):
		_done = true
		var bus := get_node_or_null("/root/CombatBus")
		if bus != null:
			bus.quest_flag_set.emit(StringName(layout.get("exit_flag", "")), true)


func _refresh_goal() -> void:
	var goal := int(layout.get("goal_defeats", 6))
	goal_label.text = tr("FLOW_FIELD_GOAL") % [mini(defeats, goal), goal]


func _vec(v: Variant) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if v is Array and v.size() >= 3 else Vector3.ZERO


func _remove_body(ref: WeakRef) -> void:
	var node := ref.get_ref() as Node
	if node != null:
		node.queue_free()


func _respawn(spawn_index: int) -> void:
	if is_inside_tree():
		spawn(spawn_index)
