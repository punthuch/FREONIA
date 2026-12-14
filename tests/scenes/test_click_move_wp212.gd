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
	await _check_path_around_obstacle()
	await _check_click_enemy_auto_attack()
	await _check_punch_combo_buffer_rules()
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


func _check_punch_combo_buffer_rules() -> void:
	# LEAD PR #18: failed start does not advance combo; late-recovery buffer starts next after.
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame

	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	var click: Node = player.get("click_move")
	click.set("test_disable_input", true)
	click.set("manual_family_notify_count", 0)

	# Start a jab.
	if not bool(player.call("request_punch")):
		_fail("first request_punch should start jab")
		arena.queue_free()
		await process_frame
		return
	var notifies_after_start: int = int(click.get("manual_family_notify_count"))
	if notifies_after_start < 1:
		_fail("successful start should notify combo family")

	# During windup/active, another press must fail and must NOT notify again.
	var mid_ok: bool = bool(player.call("request_punch"))
	if mid_ok:
		_fail("request_punch during busy ASM should not return true (expect buffer/false)")
	var notifies_mid: int = int(click.get("manual_family_notify_count"))
	if notifies_mid != notifies_after_start:
		_fail("failed start advanced combo notify count (%d → %d)" % [notifies_after_start, notifies_mid])

	# Wait until recovery with <= buffer_ticks remaining, then press.
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/combat_rules.json"))
	var buffer_ticks: int = int(rules.get("buffer_ticks", 12))
	var saw_buffer_window := false
	var start_returned_true := false
	for _i in 120:
		await physics_frame
		var phase: StringName = player.call("get_phase") as StringName
		if phase != &"recovery":
			continue
		var actor: CombatActor = player.get_node("CombatActor") as CombatActor
		if actor == null:
			continue
		var left: int = maxi(0, int(actor.call("get_phase_length_ticks")) - int(actor.call("get_phase_tick")))
		if left <= buffer_ticks and left > 0:
			saw_buffer_window = true
			start_returned_true = bool(player.call("request_punch"))
			break
	if not saw_buffer_window:
		_fail("never reached late recovery buffer window")
		arena.queue_free()
		await process_frame
		return

	# Buffered start returns false; cancel-into may return true. Either way next windup notifies.
	var notifies_before_next: int = int(click.get("manual_family_notify_count"))
	if start_returned_true:
		# Cancelled into next immediately — notify already happened on this start.
		if notifies_before_next < notifies_after_start + 1:
			_fail("cancel-into start did not notify combo family")
	else:
		var saw_next_windup := false
		for _j in 90:
			await physics_frame
			if player.call("get_phase") == &"windup":
				saw_next_windup = true
				break
		if not saw_next_windup:
			_fail("buffered punch never reached next windup")
		var notifies_after_buffer: int = int(click.get("manual_family_notify_count"))
		if notifies_after_buffer < notifies_before_next + 1:
			_fail("buffered start did not notify combo family on windup")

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


func _check_path_around_obstacle() -> void:
	# nav-fix: a pillar between the player and the click point must be walked around, not into.
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame

	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		var enemy := arena.get_node_or_null(enemy_name) as Node3D
		if enemy != null:
			enemy.set("test_disable_ai", true)
			enemy.global_position = Vector3(-8.0, 0.9, 8.0 if enemy_name == "TrainingDummy" else -8.0)
	player.global_position = Vector3(-3.0, 0.9, 0.0)
	player.velocity = Vector3.ZERO

	var pillar := StaticBody3D.new()
	pillar.name = "TestPillar"
	pillar.collision_layer = 1
	pillar.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 4.0)
	shape.shape = box
	pillar.add_child(shape)
	arena.add_child(pillar)
	pillar.global_position = Vector3(0.0, 1.1, 0.0)
	pillar.add_to_group(&"nav_obstacle")
	await arena.call("rebake_navigation")

	var click: Node = player.get("click_move")
	click.set("test_disable_input", true)
	var dest := Vector3(3.0, player.global_position.y, 0.0)
	click.call("set_ground_destination", dest, false)

	var max_abs_z := 0.0
	var arrived := false
	for _i in 600:
		await physics_frame
		max_abs_z = maxf(max_abs_z, absf(player.global_position.z))
		var flat := player.global_position - dest
		flat.y = 0.0
		if flat.length() <= 0.6:
			arrived = true
			break
	if not arrived:
		_fail("nav: player did not reach the click point behind the pillar (at %s)" % player.global_position)
	if max_abs_z < 2.0:
		_fail("nav: player did not route around the pillar (max |z|=%.2f)" % max_abs_z)

	arena.queue_free()
	await process_frame


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-2.12: " + msg)
	print("FAIL: ", msg)
