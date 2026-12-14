## C-05 art gate helper: the wai khru in the arena for Movie Maker. First an interrupted ritual (a hit
## at 1.5 s), then a full one ending in the buff. Example:
## godot --path . --rendering-method gl_compatibility --fixed-fps 30 --write-movie out.avi --script tools/qa/capture_wai_khru.gd
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i in n: await process_frame


func _run() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	current_scene = arena
	await _frames(10)
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		var e := arena.get_node_or_null(enemy_name)
		if e != null: e.set("test_disable_ai", true)
	var soldier := arena.get_node_or_null("SoldierSpear") as Node3D
	if soldier != null: soldier.global_position = Vector3(30, 0, 30)
	var player: Node3D = arena.get_node("Player")
	player.set("test_move_vector", Vector2.ZERO)
	player.global_position = Vector3(0, player.global_position.y, 0)
	var cam := arena.get_viewport().get_camera_3d()
	if cam != null:
		var to_cam := cam.global_position - player.global_position
		var dir := Vector3(to_cam.x, 0, to_cam.z).normalized().rotated(Vector3.UP, 0.6)
		player.set("test_aim_point", player.global_position + dir * 3.0)
	var w: WaiKhruPerformer = player.get_node("WaiKhru")
	var actor: CombatActor = player.get_node("CombatActor")
	await _frames(20)
	w.test_hold = true
	await _frames(45)
	var ev := CombatEvent.new()
	ev.context = CombatContext.new()
	ev.context.attacker_id = &"soldier_spear"
	ev.context.defender_id = actor.actor_id
	ev.result = CombatResult.new()
	ev.result.hit = true
	root.get_node("CombatBus").combat_event.emit(ev)
	w.test_hold = false
	await _frames(45)
	w.test_hold = true
	await _frames(int(w.wai.ritual_sec * 30) + 60)
	w.test_hold = false
	await _frames(30)
	quit(0)
