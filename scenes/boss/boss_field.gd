## WP-V.3: greybox boss field for ควายป่าคลั่งโซ่. Reuses the arena (player, camera, input, HUD, wardrobe)
## without the training dummy, spear soldier and teacher, places the boss from data/defs/flow/boss_field.json,
## shows the boss bar, and lets the player take damage (defeat -> SceneFlow retry). When the boss is freed:
## banner, then the exit flag moves the showcase on (SceneFlow step "boss").
extends Node3D

const ARENA := preload("res://scenes/arena/arena_grey.tscn")
const LAYOUT_PATH := "res://data/defs/flow/boss_field.json"

var arena: Node3D
var player: CharacterBody3D
var boss: BossController
var bar: BossBar
var layout: Dictionary = {}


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
	player.global_position = _vec(layout.get("player_spawn", [0, 0.9, 5]))
	(player.get_node("CombatActor") as CombatActor).takes_damage = true
	boss = BossController.build(String(layout.get("boss", "")))
	arena.add_child(boss)
	boss.global_position = _vec(layout.get("boss_spawn", [0, 0, -5]))
	boss.spawn_point = boss.global_position
	boss.leash_range = float(layout.get("leash_range", 24.0))
	var overlay := arena.get_node_or_null("CombatDebugOverlay")
	if overlay != null:
		overlay.set("_target", boss)
	var look := RustLook.new()
	look.setup(&"region_rice_plain")
	add_child(look)
	bar = BossBar.new()
	bar.name = "BossBar"
	add_child(bar)
	bar.bind(boss)
	boss.freed.connect(_on_freed)


func _vec(v: Variant) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if v is Array and v.size() >= 3 else Vector3.ZERO


func _on_freed(_boss_id: StringName) -> void:
	bar.show_banner(String(boss.row.boss.get("freed_key", "")), float(layout.get("banner_sec", 4.0)))
	get_tree().create_timer(float(layout.get("next_delay_sec", 6.0)), false).timeout.connect(_finish)


func _finish() -> void:
	var bus := get_node_or_null("/root/CombatBus")
	if bus != null and is_inside_tree():
		bus.quest_flag_set.emit(StringName(layout.get("exit_flag", "")), true)
