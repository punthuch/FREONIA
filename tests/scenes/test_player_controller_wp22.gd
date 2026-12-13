## Headless WP-2.2: walk / sprint / dodge distance / ActionDef i-frame / facing from aim point.
extends SceneTree

const PlayerControllerScript := preload("res://game/player/player_controller.gd")
const MOVE_RULES_PATH := "res://data/defs/rules/player_move_rules.json"
const DODGE_ACTION_PATH := "res://data/defs/actions/dodge_roll.json"

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _async_main()


func _async_main() -> void:
	_check_move_rules_present()
	await _check_walk_and_sprint()
	await _check_dodge_distance_and_iframe()
	await _check_facing_from_aim()
	if _failed:
		print("WP-2.2 player controller tests FAILED")
		quit(1)
		return
	print("WP-2.2 player controller tests passed")
	quit(0)


func _check_move_rules_present() -> void:
	if not FileAccess.file_exists(MOVE_RULES_PATH):
		_fail("missing %s" % MOVE_RULES_PATH)
		return
	if not FileAccess.file_exists(DODGE_ACTION_PATH):
		_fail("missing %s" % DODGE_ACTION_PATH)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVE_RULES_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		_fail("player_move_rules.json invalid")
		return
	var d: Dictionary = data
	if float(d.get("walk_speed", 0.0)) <= 0.0 or float(d.get("sprint_speed", 0.0)) <= 0.0:
		_fail("walk/sprint speeds must be > 0")
	if float(d.get("dodge_distance", 0.0)) != 3.0:
		_fail("dodge_distance must be 3.0 (docs/09)")


func _check_walk_and_sprint() -> void:
	var world: Node3D = _make_floor_world()
	root.add_child(world)
	await process_frame
	await physics_frame

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	if player == null or not player.has_method("request_dodge"):
		_fail("PlayerController missing from test world")
		world.queue_free()
		await process_frame
		return
	player.set("test_move_vector", Vector2(0.0, 1.0))
	player.set("test_sprint", false)
	player.set("test_aim_point", player.global_position + Vector3(0.0, 0.0, -1.0))

	var start: Vector3 = player.global_position
	for _i in 60:
		await physics_frame
	var walked: float = player.global_position.distance_to(start)
	var walk_speed: float = float(player.get("walk_speed"))
	# ~1s at 60 Hz; allow small slide/gravity slack
	if walked < walk_speed * 0.85 or walked > walk_speed * 1.15:
		_fail("walk distance %.3f not near walk_speed %.3f over 1s" % [walked, walk_speed])
		world.queue_free()
		await process_frame
		return

	player.global_position = start
	player.velocity = Vector3.ZERO
	player.set("test_sprint", true)
	for _j in 60:
		await physics_frame
	var sprinted: float = player.global_position.distance_to(start)
	var sprint_speed: float = float(player.get("sprint_speed"))
	if sprinted <= walked:
		_fail("sprint distance %.3f should exceed walk %.3f" % [sprinted, walked])
	if sprinted < sprint_speed * 0.85 or sprinted > sprint_speed * 1.15:
		_fail("sprint distance %.3f not near sprint_speed %.3f over 1s" % [sprinted, sprint_speed])

	world.queue_free()
	await process_frame


func _check_dodge_distance_and_iframe() -> void:
	var world: Node3D = _make_floor_world()
	root.add_child(world)
	await process_frame
	await physics_frame

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	if player == null or not player.has_method("request_dodge"):
		_fail("PlayerController missing from test world")
		world.queue_free()
		await process_frame
		return
	player.set("test_move_vector", Vector2.ZERO)
	player.set("test_sprint", false)
	player.set("test_aim_point", player.global_position + Vector3(0.0, 0.0, -1.0))

	var dodge_def: Variant = JSON.parse_string(FileAccess.get_file_as_string(DODGE_ACTION_PATH))
	var iframe_from := 0.0
	var iframe_to := 0.25
	var windup := 0.02
	var active := 0.25
	var recovery := 0.13
	if typeof(dodge_def) == TYPE_DICTIONARY:
		var dd: Dictionary = dodge_def
		windup = float(dd.get("windup", windup))
		active = float(dd.get("active", active))
		recovery = float(dd.get("recovery", recovery))
		var iframe: Variant = dd.get("iframe", {})
		if typeof(iframe) == TYPE_DICTIONARY:
			iframe_from = float(iframe.get("from", iframe_from))
			iframe_to = float(iframe.get("to", iframe_to))

	var start: Vector3 = player.global_position
	var started: bool = player.call("request_dodge", Vector3(0.0, 0.0, -1.0))
	if not started:
		_fail("request_dodge returned false")
		world.queue_free()
		await process_frame
		return

	if player.call("get_dodge_phase") != &"windup":
		_fail("expected dodge windup immediately after request")

	# Advance through windup into active; i-frame must match ActionDef window.
	var frames_windup := int(ceil(windup * 60.0)) + 1
	for _w in frames_windup:
		await physics_frame
	if player.call("get_dodge_phase") != &"active":
		_fail("expected dodge active after windup, got %s" % str(player.call("get_dodge_phase")))
	if not bool(player.call("is_invulnerable")):
		_fail("expected invulnerable at start of active (iframe from=%.2f)" % iframe_from)

	# Mid-active still invulnerable while inside iframe.to
	var frames_mid := int(ceil((iframe_to - iframe_from) * 0.5 * 60.0))
	for _m in maxi(frames_mid, 1):
		await physics_frame
	if not bool(player.call("is_invulnerable")):
		_fail("expected invulnerable mid iframe window")

	# Finish active + recovery
	for _r in int(ceil((active + recovery) * 60.0)) + 4:
		await physics_frame
		if player.call("get_dodge_phase") == &"idle":
			break

	if player.call("get_dodge_phase") != &"idle":
		_fail("dodge did not return to idle")
	if bool(player.call("is_invulnerable")):
		_fail("still invulnerable after dodge finished")

	var traveled: float = Vector3(
		player.global_position.x - start.x, 0.0, player.global_position.z - start.z
	).length()
	var expected: float = float(player.get("dodge_distance"))
	if traveled < expected * 0.80 or traveled > expected * 1.25:
		_fail("dodge travel %.3f not near dodge_distance %.3f" % [traveled, expected])

	# Second dodge rejected while busy, accepted when idle.
	player.global_position = start
	player.velocity = Vector3.ZERO
	if not bool(player.call("request_dodge", Vector3(1.0, 0.0, 0.0))):
		_fail("request_dodge failed when idle")
		world.queue_free()
		await process_frame
		return
	if bool(player.call("request_dodge", Vector3(-1.0, 0.0, 0.0))):
		_fail("request_dodge should reject while already dodging")

	world.queue_free()
	await process_frame


func _check_facing_from_aim() -> void:
	var world: Node3D = _make_floor_world()
	root.add_child(world)
	await process_frame
	await physics_frame

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	if player == null or not player.has_method("get_facing"):
		_fail("PlayerController missing from test world")
		world.queue_free()
		await process_frame
		return
	player.set("test_move_vector", Vector2.ZERO)
	var aim: Vector3 = player.global_position + Vector3(3.0, 0.0, 0.0)
	player.set("test_aim_point", aim)
	for _i in 3:
		await physics_frame
	var facing: Vector3 = player.call("get_facing") as Vector3
	facing.y = 0.0
	facing = facing.normalized()
	var expected := Vector3(1.0, 0.0, 0.0)
	if facing.dot(expected) < 0.95:
		_fail("facing %s should aim toward +X from aim point" % facing)

	world.queue_free()
	await process_frame


func _make_floor_world() -> Node3D:
	var world := Node3D.new()
	world.name = "WP22World"

	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 0.2, 40)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.1, 0.0)
	world.add_child(floor_body)

	var player: CharacterBody3D = PlayerControllerScript.new() as CharacterBody3D
	player.name = "Player"
	player.collision_layer = 2
	player.collision_mask = 1
	player.position = Vector3(0.0, 0.9, 0.0)
	var capsule := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	capsule.shape = cap
	player.add_child(capsule)
	world.add_child(player)
	return world


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-2.2 test: " + msg)
