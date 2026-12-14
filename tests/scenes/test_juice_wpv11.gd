## WP-V.11: hit-stop length follows hit quality (data), hits spark and squash, a parry slows time for a
## short real-time beat and always restores it, shake obeys "reduce screen shake", a chain break throws
## shards and shakes hardest. Missing sound files are skipped without errors.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var arena := (load("res://scenes/arena/arena_grey.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	await _frames(5)
	var juice: Juice = arena.get_node_or_null("Juice")
	_check(juice != null and not juice.data.is_empty(), "juice node with its data")
	if juice == null:
		_done()
		return
	var pa: CombatActor = arena.player.get_node("CombatActor")
	var dummy: Node3D = arena.dummy
	var vis := dummy.get_node("MeshInstance3D/Visual") as Node3D
	var base := vis.scale

	# Hit: hit-stop by quality, sparks, squash.
	var hits := 0
	for i in 20:
		var r := pa.resolve_against(dummy.get_node("CombatActor"), &"muay", &"basic")
		if r.hit:
			var want := float(juice.data.hit_stop_sec.get(String(r.quality), juice.data.hit_stop_sec.normal))
			_check(absf(arena.hit_stop.get_remaining() - want) < 0.001, "hit-stop %.3f for %s" % [want, r.quality])
			hits += 1
			break
	_check(hits == 1, "a hit landed")
	_check(not get_nodes_in_group(&"juice_fx").is_empty(), "sparks on the hit")
	await _frames(1)
	_check(vis.scale != base, "struck actor squashes")
	await create_timer(0.3).timeout
	_check(vis.scale.is_equal_approx(base), "and springs back")

	# Shake follows the setting.
	var settings := root.get_node("Settings")
	juice.fired.clear()
	juice.shake(0.1)
	_check(juice.fired.any(func(f: Array) -> bool: return f[0] == &"shake"), "shake fires")
	settings.set_reduce_screen_shake(true)
	juice.fired.clear()
	juice.shake(0.1)
	_check(not juice.fired.any(func(f: Array) -> bool: return f[0] == &"shake"), "reduce screen shake silences it")
	settings.set_reduce_screen_shake(false)

	# Parry: slow motion for a real-time beat, then back to normal.
	var ev := CombatEvent.new()
	ev.context = CombatContext.new()
	ev.context.attacker_id = &"training_dummy"
	ev.context.defender_id = &"player"
	ev.result = CombatResult.new()
	ev.result.parried = true
	root.get_node("CombatBus").combat_event.emit(ev)
	_check(is_equal_approx(Engine.time_scale, float(juice.data.parry.time_scale)), "parry slows time to %.2f" % Engine.time_scale)
	await create_timer(0.4, true, false, true).timeout
	_check(is_equal_approx(Engine.time_scale, 1.0), "time back to normal after the beat")

	# Chain break: shards + the biggest shake.
	juice.fired.clear()
	root.get_node("CombatBus").chain_broken.emit(&"boss_chain_buffalo", &"chain_left_horn")
	_check(juice.fired.any(func(f: Array) -> bool: return f[0] == &"shards"), "chain break throws shards")
	_check(juice.fired.any(func(f: Array) -> bool: return f[0] == &"shake" and is_equal_approx(f[1], float(juice.data.shake.chain_break))), "chain break shakes")
	arena.queue_free()
	await _frames(2)
	_check(is_equal_approx(Engine.time_scale, 1.0), "time scale normal after the scene closes")
	_done()

func _done() -> void:
	print("Juice tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _frames(n: int) -> void:
	for i in n:
		await process_frame
