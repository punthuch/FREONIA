## WP-2.9 SCENE: EnemyController wires EnemyBrain — telegraph, chase, attack, hitbox active.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _async_main()


func _async_main() -> void:
	await _check_dummy_telegraph_then_attack()
	await _check_soldier_chase_and_telegraph()
	await _check_short_soak_no_stuck()
	if _failed:
		print("WP-2.9 enemy node tests FAILED")
		quit(1)
		return
	print("WP-2.9 enemy node tests passed")
	quit(0)


func _check_dummy_telegraph_then_attack() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame

	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	var dummy: CharacterBody3D = arena.get_node("TrainingDummy") as CharacterBody3D
	if player == null or dummy == null:
		_fail("arena missing player/dummy")
		arena.queue_free()
		await process_frame
		return
	if not dummy.has_method("get_brain_state"):
		_fail("TrainingDummy is not EnemyController")
		arena.queue_free()
		await process_frame
		return

	# Place player inside dummy attack_range (1.5).
	player.global_position = dummy.global_position + Vector3(0.0, 0.0, 1.0)
	player.velocity = Vector3.ZERO

	var saw_telegraph := false
	var saw_attack_action := false
	var hitbox_on_during_active := false
	for _i in 240:
		await physics_frame
		var state: StringName = dummy.call("get_brain_state") as StringName
		if state == &"telegraph" or bool(dummy.call("is_telegraphing")):
			saw_telegraph = true
		if dummy.call("get_phase") == &"active":
			saw_attack_action = true
			var hb: Area3D = dummy.get_node_or_null("Hitbox") as Area3D
			if hb != null and hb.monitoring:
				hitbox_on_during_active = true
		if saw_telegraph and saw_attack_action and hitbox_on_during_active:
			break

	if not saw_telegraph:
		_fail("training_dummy never entered telegraph")
	if not saw_attack_action:
		_fail("training_dummy never reached ASM active after telegraph")
	if not hitbox_on_during_active:
		_fail("training_dummy hitbox not monitoring during active")

	arena.queue_free()
	await process_frame


func _check_soldier_chase_and_telegraph() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame

	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	var soldier: CharacterBody3D = arena.get_node("SoldierSpear") as CharacterBody3D
	if soldier == null:
		_fail("SoldierSpear missing from arena")
		arena.queue_free()
		await process_frame
		return

	# Player inside aggro (8) but outside attack_range (2.5) → chase.
	player.global_position = Vector3(0.0, 0.9, 0.0)
	soldier.global_position = Vector3(5.0, 0.9, 0.0)
	var start: Vector3 = soldier.global_position
	var saw_chase := false
	var saw_telegraph := false
	for _i in 300:
		await physics_frame
		var state: StringName = soldier.call("get_brain_state") as StringName
		if state == &"chase":
			saw_chase = true
		if state == &"telegraph" or bool(soldier.call("is_telegraphing")):
			saw_telegraph = true
			break
		# Pull player into attack range after chase starts.
		if saw_chase:
			player.global_position = soldier.global_position + Vector3(0.0, 0.0, 1.5)

	var moved := start.distance_to(soldier.global_position)
	if not saw_chase and moved < 0.4:
		_fail("soldier_spear did not chase (dist moved=%.2f)" % moved)
	if not saw_telegraph:
		_fail("soldier_spear never telegraphed after closing")

	arena.queue_free()
	await process_frame


func _check_short_soak_no_stuck() -> void:
	# Scene half of "fights without stuck": ~20s @ 60Hz both enemies keep leaving idle-in-range.
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame

	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	var dummy: CharacterBody3D = arena.get_node("TrainingDummy") as CharacterBody3D
	var soldier: CharacterBody3D = arena.get_node("SoldierSpear") as CharacterBody3D
	player.global_position = Vector3(0.0, 0.9, 0.0)
	dummy.global_position = Vector3(0.0, 0.9, 1.2)
	soldier.global_position = Vector3(2.0, 0.9, 0.0)

	var dummy_attacks := 0
	var soldier_attacks := 0
	var dummy_idle_in_range_wait := 0
	var soldier_idle_in_range_wait := 0
	for _i in 1200:
		await physics_frame
		# Keep player near both so they stay engaged.
		player.global_position = Vector3(0.8, 0.9, 0.6)
		if dummy.call("get_phase") == &"windup":
			dummy_attacks += 1
		if soldier.call("get_phase") == &"windup":
			soldier_attacks += 1
		var d_state: StringName = dummy.call("get_brain_state") as StringName
		var s_state: StringName = soldier.call("get_brain_state") as StringName
		if d_state == &"watch" and dummy.call("get_phase") == &"idle":
			dummy_idle_in_range_wait += 1
		if s_state == &"watch" and soldier.call("get_phase") == &"idle":
			soldier_idle_in_range_wait += 1

	if dummy_attacks < 1:
		_fail("soak: dummy never attacked (windups=%d)" % dummy_attacks)
	if soldier_attacks < 1:
		_fail("soak: soldier never attacked (windups=%d)" % soldier_attacks)
	# Stuck = idle watch forever while in range; allow short gaps between telegraphs.
	if dummy_idle_in_range_wait > 600:
		_fail("soak: dummy stuck idle-in-range (%d ticks)" % dummy_idle_in_range_wait)
	if soldier_idle_in_range_wait > 600:
		_fail("soak: soldier stuck idle-in-range (%d ticks)" % soldier_idle_in_range_wait)

	arena.queue_free()
	await process_frame


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-2.9: " + msg)
	print("FAIL: ", msg)
