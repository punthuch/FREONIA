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
	await _check_per_enemy_rng()
	await _check_soak_no_stuck()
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


const SOAK_TICKS := 18000          # WP-2.9 acceptance (docs/11): 5 minutes at 60 Hz
const STUCK_LIMIT_TICKS := 600     # 10 s in one brain state + ASM phase counts as stuck
const MIN_ATTACKS_PER_ENEMY := 60  # well under one attack every 5 s


func _check_soak_no_stuck() -> void:
	# Both enemies fight the player for 18,000 physics ticks. The player is healed each tick so
	# the enemies always have a live target. Fails if an enemy stops attacking or sits in the same
	# brain state + ASM phase for longer than STUCK_LIMIT_TICKS.
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame

	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	var player_actor: CombatActor = player.get_node("CombatActor") as CombatActor
	var enemies: Array[CharacterBody3D] = [
		arena.get_node("TrainingDummy") as CharacterBody3D,
		arena.get_node("SoldierSpear") as CharacterBody3D,
	]
	player.global_position = Vector3(0.0, 0.9, 0.0)
	enemies[0].global_position = Vector3(0.0, 0.9, 1.2)
	enemies[1].global_position = Vector3(2.0, 0.9, 0.0)

	var attacks: Array[int] = [0, 0]
	var last_key: Array[String] = ["", ""]
	var same_key_ticks: Array[int] = [0, 0]
	var worst_stuck: Array[int] = [0, 0]
	var last_phase: Array[StringName] = [&"", &""]
	for _i in SOAK_TICKS:
		await physics_frame
		player.global_position = Vector3(0.8, 0.9, 0.6)
		player.velocity = Vector3.ZERO
		if player_actor.resources != null:
			player_actor.resources.heal(player_actor.resources.maximum(&"hp"))
		for e in enemies.size():
			var enemy := enemies[e]
			var phase: StringName = enemy.call("get_phase") as StringName
			if phase == &"windup" and last_phase[e] != &"windup":
				attacks[e] += 1
			last_phase[e] = phase
			var key := "%s/%s" % [enemy.call("get_brain_state"), phase]
			if key == last_key[e]:
				same_key_ticks[e] += 1
			else:
				last_key[e] = key
				same_key_ticks[e] = 0
			worst_stuck[e] = maxi(worst_stuck[e], same_key_ticks[e])

	for e in enemies.size():
		var label := String(enemies[e].name)
		print("soak %s: attacks=%d longest_same_state=%d ticks" % [label, attacks[e], worst_stuck[e]])
		if attacks[e] < MIN_ATTACKS_PER_ENEMY:
			_fail("soak: %s attacked only %d times in %d ticks" % [label, attacks[e], SOAK_TICKS])
		if worst_stuck[e] > STUCK_LIMIT_TICKS:
			_fail("soak: %s stuck %d ticks in one state (%s)" % [label, worst_stuck[e], last_key[e]])

	arena.queue_free()
	await process_frame


func _check_per_enemy_rng() -> void:
	# WP-2.8.1 rule: seed 0 derives a seed per enemy; no shared default seed.
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	var dummy: Node = arena.get_node("TrainingDummy")
	var soldier: Node = arena.get_node("SoldierSpear")
	var a: int = dummy.call("get_brain_seed")
	var b: int = soldier.call("get_brain_seed")
	if int(dummy.get("rng_seed")) != 0 or int(soldier.get("rng_seed")) != 0:
		_fail("rng: arena enemies should use the derived seed (rng_seed = 0)")
	if a == 0 or b == 0 or a == b:
		_fail("rng: enemies must get distinct non-zero brain seeds (dummy=%d soldier=%d)" % [a, b])
	var again: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(again)
	await process_frame
	if int(again.get_node("TrainingDummy").call("get_brain_seed")) != a:
		_fail("rng: derived seed must be stable across runs")
	arena.queue_free()
	again.queue_free()
	await process_frame


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-2.9: " + msg)
	print("FAIL: ", msg)
