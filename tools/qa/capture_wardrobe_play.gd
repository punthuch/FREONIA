## C-06 art gate helper: clothes in the rice field for Movie Maker. Earns the Mor Hom shirt and the Pha
## Khao Ma (banner, worn at once), opens the I wardrobe, then walks a full circle (every view) and
## punches. Example:
## godot --path . --rendering-method gl_compatibility --fixed-fps 30 --write-movie out.avi --script tools/qa/capture_wardrobe_play.gd
extends SceneTree

const FIELD := preload("res://scenes/field/rice_field.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i in n: await process_frame


func _run() -> void:
	var field: Node = FIELD.instantiate()
	root.add_child(field)
	current_scene = field
	await _frames(10)
	for n in field.find_children("*", "CharacterBody3D", true, false):
		if "test_disable_ai" in n: n.set("test_disable_ai", true)
	var player: Node3D = field.get("player")
	var eq: Node = player.get_node("PlayerEquipment")
	var bus := root.get_node("CombatBus")
	player.set("test_move_vector", Vector2.ZERO)
	await _frames(20)
	bus.actor_died.emit(&"wild_cock_1")          # เสื้อม่อฮ่อม
	await _frames(50)
	eq.call("grant", &"muay_shorts_khru")
	await _frames(40)
	eq.call("grant", &"pha_khao_ma_shoulder")
	await _frames(50)
	var panel: Control = field.find_child("EquipmentPanel", true, false)
	if panel != null:
		panel.visible = true
		await _frames(45)
		panel.visible = false
	# Walk a circle: every view.
	for i in 16:
		var a := TAU * i / 16.0
		player.set("test_move_vector", Vector2(cos(a), sin(a)) * 0.6)
		player.set("test_aim_point", player.global_position + Vector3(cos(a), 0, sin(a)) * 3.0)
		await _frames(10)
	player.set("test_move_vector", Vector2.ZERO)
	await _frames(10)
	for fam in [&"atk_a", &"atk_b", &"atk_a"]:
		player.call("request_attack", fam)
		await _frames(18)
	await _frames(20)
	quit(0)
