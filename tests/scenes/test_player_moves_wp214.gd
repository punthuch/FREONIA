## Headless WP-2.14: player attack families B/C/D, the Monkey Sky combo (A, A, D) from real
## presses, and hold-guard with a perfect-parry window (docs/09).
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed: bool = false
var _combos: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		arena.get_node(enemy_name).set("test_disable_ai", true)
	var player: Node = arena.get_node("Player")
	var actor: CombatActor = player.get_node("CombatActor") as CombatActor
	var bus: Node = root.get_node("CombatBus")
	bus.combo_triggered.connect(func(a: StringName, c: StringName) -> void: _combos.append([a, c]))

	# Each family starts its own muay action.
	for pair in [[&"atk_b", &"muay_kick_teep"], [&"atk_c", &"muay_elbow_strike"], [&"atk_d", &"muay_knee_strike"]]:
		await _wait_idle(actor)
		if not bool(player.call("request_attack", pair[0])):
			_fail("%s did not start" % pair[0])
		elif actor.get_current_action_id() != pair[1] and actor.action_machine.action_id() != pair[1]:
			_fail("%s started %s, expected %s" % [pair[0], actor.action_machine.action_id(), pair[1]])
	await _wait_idle(actor)
	_combos.clear()

	# A, A, D within the combo gap → Monkey Sky, and the next hit carries its skill.
	for family in [&"atk_a", &"atk_a", &"atk_d"]:
		await _wait_idle(actor)
		player.call("request_attack", family)
		await physics_frame
	if not _combos.has([&"player", &"muay_monkey_sky"]):
		_fail("A,A,D did not trigger Monkey Sky: %s" % [_combos])
	if String(player.get("_pending_resolve_skill")) != "warrior_monkey_sky":
		_fail("Monkey Sky did not arm its result skill")
	await _wait_idle(actor)

	# Guard: press opens the parry window, hold afterwards is a x0.6 guard for STA.
	var dummy_actor: CombatActor = arena.get_node("TrainingDummy/CombatActor") as CombatActor
	var open_hit: CombatResult = dummy_actor.resolve_against(actor, &"muay", &"basic")
	player.set("test_guard_held", true)
	await physics_frame
	var parry_hit: CombatResult = dummy_actor.resolve_against(actor, &"muay", &"basic")
	if parry_hit == null or not parry_hit.parried or parry_hit.damage != 0:
		_fail("press inside the window did not parry: %s" % [parry_hit])
	for _i in 15:
		await physics_frame
	var sta_before: int = actor.resources.current(&"sta")
	var guard_hit: CombatResult = dummy_actor.resolve_against(actor, &"muay", &"basic")
	if guard_hit == null or guard_hit.parried or guard_hit.damage >= open_hit.damage:
		_fail("held guard did not reduce damage (%d vs open %d)" % [guard_hit.damage, open_hit.damage])
	if actor.resources.current(&"sta") >= sta_before:
		_fail("guard block did not spend STA")
	player.set("test_guard_held", false)
	await physics_frame
	if actor.is_guarding():
		_fail("guard still up after release")
	# Attacking drops guard.
	player.set("test_guard_held", true)
	await physics_frame
	player.call("request_attack", &"atk_a")
	if actor.is_guarding():
		_fail("starting an attack did not drop guard")

	arena.queue_free()
	await process_frame
	if _failed:
		print("WP-2.14 player moves tests FAILED")
		quit(1)
		return
	print("WP-2.14 player moves tests passed")
	quit(0)


func _wait_idle(actor: CombatActor) -> void:
	for _i in 120:
		if actor.get_action_phase() == &"idle":
			return
		await physics_frame


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-2.14: " + msg)
	print("FAIL: ", msg)
