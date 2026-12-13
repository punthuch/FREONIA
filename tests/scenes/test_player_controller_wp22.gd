## Headless WP-2.2: movement@1, ASM dodge+STA, iframe hurtbox ticks, fps report.
extends SceneTree

const PlayerControllerScript := preload("res://game/player/player_controller.gd")
const CombatActorScript := preload("res://game/combat_nodes/combat_actor.gd")
const HitboxAreaScript := preload("res://game/combat_nodes/hitbox_area.gd")
const MOVE_PATH := "res://data/defs/movement/player.json"
const DODGE_ACTION_PATH := "res://data/defs/actions/dodge_roll.json"
const Rounding = preload("res://core/math/rounding.gd")
const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed: bool = false
var _move: Dictionary = {}
var _events: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _async_main()


func _async_main() -> void:
	_check_movement_data()
	await _check_walk_sprint_accel()
	await _check_dodge_sta_and_distance()
	await _check_iframe_ticks_and_hit()
	await _check_facing_from_aim()
	await _check_arena_fps()
	if _failed:
		print("WP-2.2 player controller tests FAILED")
		quit(1)
		return
	print("WP-2.2 player controller tests passed")
	quit(0)


func _check_movement_data() -> void:
	if not FileAccess.file_exists(MOVE_PATH):
		_fail("missing %s" % MOVE_PATH)
		return
	if not FileAccess.file_exists(DODGE_ACTION_PATH):
		_fail("missing %s" % DODGE_ACTION_PATH)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		_fail("movement JSON invalid")
		return
	_move = data
	if str(_move.get("schema", "")) != "movement@1":
		_fail("schema must be movement@1")
	for key in ["walk_speed", "sprint_speed", "accel", "turn_rate", "dodge_distance"]:
		if float(_move.get(key, 0.0)) <= 0.0:
			_fail("%s must be > 0" % key)


func _check_walk_sprint_accel() -> void:
	var world: Node3D = _make_player_world()
	root.add_child(world)
	await process_frame
	await physics_frame

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	if player == null or not player.has_method("request_dodge"):
		_fail("PlayerController missing")
		world.queue_free()
		await process_frame
		return
	player.set("test_move_vector", Vector2(0.0, 1.0))
	player.set("test_sprint", false)
	player.set("test_aim_point", player.global_position + Vector3(0.0, 0.0, -1.0))

	var walk_speed: float = float(player.get("walk_speed"))
	var sprint_speed: float = float(player.get("sprint_speed"))
	var start: Vector3 = player.global_position
	for _i in 60:
		await physics_frame
	var walked: float = player.global_position.distance_to(start)
	# Accel from rest: expect near walk_speed over 1s (slightly under pure snap).
	if walked < walk_speed * 0.70 or walked > walk_speed * 1.15:
		_fail("walk distance %.3f not near walk_speed %.3f (accel)" % [walked, walk_speed])
		world.queue_free()
		await process_frame
		return

	player.global_position = start
	player.velocity = Vector3.ZERO
	player.set("test_sprint", true)
	for _j in 60:
		await physics_frame
	var sprinted: float = player.global_position.distance_to(start)
	if sprinted <= walked:
		_fail("sprint distance %.3f should exceed walk %.3f" % [sprinted, walked])
	if sprinted < sprint_speed * 0.70 or sprinted > sprint_speed * 1.15:
		_fail("sprint distance %.3f not near sprint_speed %.3f" % [sprinted, sprint_speed])

	world.queue_free()
	await process_frame


func _check_dodge_sta_and_distance() -> void:
	var world: Node3D = _make_player_world()
	root.add_child(world)
	await process_frame
	await physics_frame

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	var actor: CombatActor = player.get_node("CombatActor") as CombatActor
	player.set("test_move_vector", Vector2.ZERO)
	player.set("test_sprint", false)
	player.set("test_aim_point", player.global_position + Vector3(0.0, 0.0, -1.0))

	# Insufficient STA → no dodge.
	var sta_now: int = actor.get_sta()
	var dodge_def: Variant = JSON.parse_string(FileAccess.get_file_as_string(DODGE_ACTION_PATH))
	var cost := 15
	if typeof(dodge_def) == TYPE_DICTIONARY and typeof(dodge_def.get("cost", {})) == TYPE_DICTIONARY:
		cost = int(dodge_def["cost"].get("sta", 15))
	if sta_now > cost - 1:
		actor.spend_sta_for_test(sta_now - (cost - 1))
	var start_pos: Vector3 = player.global_position
	if bool(player.call("request_dodge", Vector3(0.0, 0.0, -1.0))):
		_fail("request_dodge should fail when STA < cost")
	if player.call("get_dodge_phase") != &"idle":
		_fail("phase should stay idle without STA")
	await physics_frame
	if player.global_position.distance_to(start_pos) > 0.05:
		_fail("no movement when dodge rejected")

	# Refill by recreating world for a clean STA pool.
	world.queue_free()
	await process_frame
	world = _make_player_world()
	root.add_child(world)
	await process_frame
	await physics_frame
	player = world.get_node("Player") as CharacterBody3D
	actor = player.get_node("CombatActor") as CombatActor
	player.set("test_move_vector", Vector2.ZERO)
	player.set("test_aim_point", player.global_position + Vector3(0.0, 0.0, -1.0))

	var sta_before: int = actor.get_sta()
	start_pos = player.global_position
	if not bool(player.call("request_dodge", Vector3(0.0, 0.0, -1.0))):
		_fail("request_dodge failed with full STA")
		world.queue_free()
		await process_frame
		return
	if actor.get_sta() != sta_before - cost:
		_fail("STA not spent: before=%d after=%d cost=%d" % [sta_before, actor.get_sta(), cost])
	if player.call("get_dodge_phase") != &"windup":
		_fail("expected windup via ASM")

	for _r in 40:
		await physics_frame
		if player.call("get_dodge_phase") == &"idle":
			break
	if player.call("get_dodge_phase") != &"idle":
		_fail("dodge did not return to idle via ASM")

	var expected: float = float(player.get("dodge_distance"))
	var traveled: float = Vector3(
		player.global_position.x - start_pos.x, 0.0, player.global_position.z - start_pos.z
	).length()
	if traveled < expected * 0.75 or traveled > expected * 1.30:
		_fail("dodge travel %.3f not near dodge_distance %.3f" % [traveled, expected])

	# Busy reject during active (ASM: dodge cannot cancel into another dodge while active).
	player.global_position = start_pos
	player.velocity = Vector3.ZERO
	if not bool(player.call("request_dodge", Vector3(1.0, 0.0, 0.0))):
		_fail("second dodge start failed when idle")
	else:
		for _a in 20:
			await physics_frame
			if player.call("get_dodge_phase") == &"active":
				break
		if player.call("get_dodge_phase") != &"active":
			_fail("expected active before busy-reject check")
		elif bool(player.call("request_dodge", Vector3(-1.0, 0.0, 0.0))):
			_fail("request_dodge should reject during active (no cancel)")

	world.queue_free()
	await process_frame



func _check_iframe_ticks_and_hit() -> void:
	var world: Node3D = _make_player_world()
	root.add_child(world)
	await process_frame
	await physics_frame

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	player.set("test_move_vector", Vector2.ZERO)
	player.set("test_aim_point", player.global_position + Vector3(0.0, 0.0, -1.0))

	var window: Vector2i = player.call("get_iframe_tick_window")
	var from_tick: int = window.x
	var to_tick: int = window.y
	if to_tick <= from_tick:
		_fail("iframe tick window invalid %s" % window)

	# Probe hurtbox before dodge.
	if not bool(player.call("is_hurtbox_monitorable")):
		_fail("hurtbox should be monitorable before dodge")

	if not bool(player.call("request_dodge", Vector3(0.0, 0.0, -1.0))):
		_fail("dodge start for iframe test failed")
		world.queue_free()
		await process_frame
		return

	# Advance to active; track first active frame.
	var saw_active := false
	var tick_states: Dictionary = {}
	for _i in 40:
		await physics_frame
		var phase: StringName = player.call("get_dodge_phase")
		if phase == &"active":
			saw_active = true
			# ASM phase_tick (contract), not scene physics-frame counting.
			var t: int = int(player.call("get_phase_tick"))
			tick_states[t] = bool(player.call("is_hurtbox_monitorable"))
			var expect_invuln := t >= from_tick and t < to_tick
			var mon: bool = bool(player.call("is_hurtbox_monitorable"))
			if expect_invuln and mon:
				_fail("hurtbox monitorable on iframe tick %d (window [%d,%d))" % [t, from_tick, to_tick])
			if not expect_invuln and not mon and t >= 0:
				# After to_tick still in active: must be vulnerable.
				if t >= to_tick:
					_fail("hurtbox disabled after iframe to_tick at %d" % t)
		elif saw_active and phase != &"active":
			break
	if not saw_active:
		_fail("never entered active for iframe test")
	if not tick_states.has(from_tick):
		_fail("missing observation at from_tick %d" % from_tick)
	elif bool(tick_states[from_tick]):
		_fail("from_tick must disable hurtbox")
	if to_tick - 1 >= from_tick and tick_states.has(to_tick - 1) and bool(tick_states[to_tick - 1]):
		_fail("last iframe tick must disable hurtbox")

	# Hit during iframe: enemy hitbox overlapping player → no combat_event while invulnerable.
	world.queue_free()
	await process_frame
	world = _make_player_world()
	root.add_child(world)
	await process_frame
	await physics_frame
	player = world.get_node("Player") as CharacterBody3D
	player.set("test_move_vector", Vector2.ZERO)
	player.set("test_aim_point", player.global_position)

	var bus: Node = root.get_node_or_null("CombatBus")
	_events.clear()
	if bus != null and bus.has_signal("combat_event"):
		bus.combat_event.connect(_on_combat_event)

	var enemy_hit := HitboxAreaScript.new() as Area3D
	enemy_hit.name = "EnemyHit"
	enemy_hit.collision_layer = PhysicsLayers.ENEMY_HITBOX
	enemy_hit.collision_mask = PhysicsLayers.PLAYER_HURTBOX
	var eshape := CollisionShape3D.new()
	var ebox := BoxShape3D.new()
	ebox.size = Vector3(2, 2, 2)
	eshape.shape = ebox
	enemy_hit.add_child(eshape)
	world.add_child(enemy_hit)
	enemy_hit.global_position = player.global_position

	if not bool(player.call("request_dodge", Vector3(1.0, 0.0, 0.0))):
		_fail("dodge for hit-during-iframe failed")
		world.queue_free()
		await process_frame
		return

	var hits_while_invuln := 0
	for _k in 40:
		await physics_frame
		if player.call("get_dodge_phase") == &"active" and bool(player.call("is_invulnerable")):
			enemy_hit.set_window_active(true)
			enemy_hit.refresh_overlaps()
			# Direct resolve if overlap somehow registered — count bus events.
			if not bool(player.call("is_hurtbox_monitorable")):
				# Overlap should not register; force a would-be hit check.
				pass
			hits_while_invuln += _events.size()
			_events.clear()
			enemy_hit.set_window_active(false)
		if player.call("get_dodge_phase") == &"idle":
			break
	if hits_while_invuln != 0:
		_fail("combat_event during iframe: %d" % hits_while_invuln)

	# Also: while invulnerable, overlapping hitbox must not see hurtbox in group as monitorable.
	# Re-run one active iframe tick and assert no overlapping monitorable hurtbox.
	world.queue_free()
	await process_frame
	world = _make_player_world()
	root.add_child(world)
	await process_frame
	await physics_frame
	player = world.get_node("Player") as CharacterBody3D
	player.set("test_move_vector", Vector2.ZERO)
	enemy_hit = HitboxAreaScript.new() as Area3D
	enemy_hit.collision_layer = PhysicsLayers.ENEMY_HITBOX
	enemy_hit.collision_mask = PhysicsLayers.PLAYER_HURTBOX
	eshape = CollisionShape3D.new()
	ebox = BoxShape3D.new()
	ebox.size = Vector3(3, 3, 3)
	eshape.shape = ebox
	enemy_hit.add_child(eshape)
	world.add_child(enemy_hit)
	enemy_hit.global_position = player.global_position
	player.call("request_dodge", Vector3(0.0, 0.0, -1.0))
	var checked := false
	for _m in 40:
		await physics_frame
		if player.call("get_dodge_phase") == &"active" and bool(player.call("is_invulnerable")):
			enemy_hit.set_window_active(true)
			await physics_frame
			var found := false
			for area in enemy_hit.get_overlapping_areas():
				if area.is_in_group(&"hurtbox") and area.monitorable:
					found = true
			if found:
				_fail("enemy hitbox saw monitorable player hurtbox during iframe")
			checked = true
			enemy_hit.set_window_active(false)
			break
	if not checked:
		_fail("could not sample iframe overlap frame")

	world.queue_free()
	await process_frame


func _check_facing_from_aim() -> void:
	var world: Node3D = _make_player_world()
	root.add_child(world)
	await process_frame
	await physics_frame
	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	player.set("test_move_vector", Vector2.ZERO)
	var aim: Vector3 = player.global_position + Vector3(3.0, 0.0, 0.0)
	player.set("test_aim_point", aim)
	for _i in 20:
		await physics_frame
	var facing: Vector3 = player.call("get_facing") as Vector3
	facing.y = 0.0
	facing = facing.normalized()
	if facing.dot(Vector3(1.0, 0.0, 0.0)) < 0.95:
		_fail("facing %s should rotate toward +X (turn_rate)" % facing)
	world.queue_free()
	await process_frame


func _check_arena_fps() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	var samples: Array[float] = []
	var t0 := Time.get_ticks_usec()
	for _i in 120:
		await physics_frame
		var t1 := Time.get_ticks_usec()
		var dt := float(t1 - t0) / 1_000_000.0
		t0 = t1
		if dt > 0.0:
			samples.append(1.0 / dt)
	var avg := 0.0
	for s in samples:
		avg += s
	avg /= maxf(float(samples.size()), 1.0)
	print("WP-2.2 measured physics FPS (arena, 120 frames avg): %.2f" % avg)
	if avg < 60.0:
		_fail("measured physics FPS %.2f < 60" % avg)
	arena.queue_free()
	await process_frame


func _make_player_world() -> Node3D:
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

	var actor: CombatActor = CombatActorScript.new() as CombatActor
	actor.name = "CombatActor"
	actor.actor_id = &"player"
	player.add_child(actor)

	var hurt := Area3D.new()
	hurt.name = "Hurtbox"
	hurt.collision_layer = PhysicsLayers.PLAYER_HURTBOX
	hurt.collision_mask = 0
	hurt.monitoring = false
	hurt.monitorable = true
	var hshape := CollisionShape3D.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = 0.4
	hcap.height = 1.8
	hshape.shape = hcap
	hurt.add_child(hshape)
	player.add_child(hurt)

	world.add_child(player)
	return world


func _on_combat_event(event: CombatEvent) -> void:
	_events.append(event)


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-2.2 test: " + msg)
