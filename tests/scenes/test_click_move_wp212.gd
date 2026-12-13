## Headless WP-2.12: click-to-move nav path, WASD cancel, click-target auto-attack in range.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")
const MOVE_PATH := "res://data/defs/movement/player.json"

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _async_main()


func _async_main() -> void:
	_check_move_data()
	await _check_ground_click_and_wasd_cancel()
	await _check_click_enemy_auto_attack()
	await _check_ro_camera_still_present()
	if _failed:
		print("WP-2.12 click-to-move tests FAILED")
		quit(1)
		return
	print("WP-2.12 click-to-move tests passed")
	quit(0)


func _check_move_data() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		_fail("movement JSON invalid")
		return
	var d: Dictionary = data
	if float(d.get("auto_attack_range", 0.0)) <= 0.0:
		_fail("auto_attack_range missing")
	if float(d.get("click_stop_distance", 0.0)) <= 0.0:
		_fail("click_stop_distance missing")


func _check_ground_click_and_wasd_cancel() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame
	await physics_frame

	if arena.get_node_or_null("NavigationRegion3D") == null:
		_fail("NavigationRegion3D missing on arena")
		arena.queue_free()
		await process_frame
		return

	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	if player == null or player.get("click_move") == null:
		_fail("player ClickToMove missing")
		arena.queue_free()
		await process_frame
		return

	var click: Node = player.get("click_move")
	click.set("test_disable_input", true)

	var start: Vector3 = player.global_position
	var dest := Vector3(4.0, start.y, 0.0)
	click.call("set_ground_destination", dest, false)
	if not bool(click.call("has_click_move")):
		_fail("set_ground_destination did not activate click move")

	for _i in 90:
		await physics_frame
	var mid: Vector3 = player.global_position
	if mid.x < start.x + 1.0:
		_fail("player did not walk toward click destination (x=%.2f)" % mid.x)

	# WASD cancels path.
	player.set("test_move_vector", Vector2(-1.0, 0.0))
	await physics_frame
	await physics_frame
	if bool(click.call("has_click_move")):
		_fail("WASD did not cancel click path")
	player.set("test_move_vector", Vector2.ZERO)

	arena.queue_free()
	await process_frame


func _check_click_enemy_auto_attack() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame

	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	var dummy: Node3D = arena.get_node("TrainingDummy") as Node3D
	var click: Node = player.get("click_move")
	click.set("test_disable_input", true)

	# Place player far, then click-attack the dummy.
	player.global_position = Vector3(-3.0, 0.9, 0.0)
	player.velocity = Vector3.ZERO
	dummy.global_position = Vector3(1.1, 0.9, 0.0)
	await physics_frame

	var starts: Array[StringName] = []
	var bus: Node = root.get_node("CombatBus")
	if bus != null and bus.has_signal("action_phase_changed"):
		bus.action_phase_changed.connect(func(_a: StringName, id: StringName, phase: StringName) -> void:
			if phase == &"windup":
				starts.append(id)
		)

	click.call("set_attack_destination", dummy)
	if click.call("get_attack_target") == null:
		_fail("click enemy did not set attack target")

	for _i in 180:
		await physics_frame
		if starts.size() >= 1 and player.global_position.distance_to(dummy.global_position) <= float(player.get("auto_attack_range")) + 0.35:
			break

	if player.global_position.distance_to(dummy.global_position) > float(player.get("auto_attack_range")) + 0.5:
		_fail("player did not close to auto-attack range (dist=%.2f)" % player.global_position.distance_to(dummy.global_position))
	if not bool(click.call("is_auto_attacking")) and starts.is_empty():
		_fail("auto-attack never engaged after closing range")
	if starts.is_empty():
		_fail("auto-attack never started jab while in range")

	# Dodge cancels auto + path.
	if player.has_method("request_dodge"):
		player.call("request_dodge", Vector3(0, 0, -1))
		await physics_frame
		await physics_frame
		if bool(click.call("is_auto_attacking")) or bool(click.call("has_click_move")):
			_fail("dodge did not cancel click/auto")

	arena.queue_free()
	await process_frame


func _check_ro_camera_still_present() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	var cam: Camera3D = arena.get_node("IsoTestCamera") as Camera3D
	if cam == null or not cam.has_method("add_yaw_degrees"):
		_fail("RO camera APIs missing (WP-2.3 dependency)")
	else:
		cam.set("test_disable_input", true)
		var yaw0 := float(cam.get("yaw_degrees"))
		cam.call("add_yaw_degrees", 20.0)
		for _i in 40:
			await process_frame
		if float(cam.get("yaw_degrees")) <= yaw0 + 5.0:
			_fail("RO camera yaw rotate broken on WP-2.12 branch")
	arena.queue_free()
	await process_frame


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-2.12: " + msg)
	print("FAIL: ", msg)
