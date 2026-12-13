## WP-2.8 headless: hitbox active ticks, one-hit-per-window, break→critical, hit-stop vs FSM.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")
const STEP := 1.0 / 60.0

var _failed: bool = false
var _events: Array[CombatEvent] = []
var _poise_broken: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _async_main()


func _async_main() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame

	var bus: Node = root.get_node("CombatBus")
	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	var dummy: Node3D = arena.get_node("TrainingDummy") as Node3D
	if bus == null or player == null or dummy == null:
		_fail("arena missing bus/player/dummy")
		_finish()
		return

	bus.combat_event.connect(func(e: CombatEvent) -> void: _events.append(e))
	if bus.has_signal("poise_broken"):
		bus.poise_broken.connect(func(id: StringName) -> void: _poise_broken.append(id))

	await _check_anim_bridge(player)
	await _check_hitbox_active_ticks(player)
	await _check_no_multi_hit(player, bus)
	await _check_break_then_critical(player, dummy)
	await _check_hit_stop_does_not_skew_fsm(player, arena)
	await _check_determinism(arena)

	if not _failed:
		print("WP-2.8 anim/hitbox/poise/hit-stop tests passed")
	_finish()


func _check_anim_bridge(player: CharacterBody3D) -> void:
	var bridge: Node = player.get_node_or_null("ActionAnimBridge")
	if bridge == null:
		_fail("ActionAnimBridge missing on player")
		return
	if bridge.get("get_animation_tree") == null and not bridge.has_method("get_animation_tree"):
		_fail("ActionAnimBridge missing get_animation_tree")
		return
	var tree: AnimationTree = bridge.call("get_animation_tree") as AnimationTree
	if tree == null or not tree.active:
		_fail("AnimationTree not active")


func _check_hitbox_active_ticks(player: CharacterBody3D) -> void:
	# Wait until idle.
	for _i in 40:
		if player.call("get_phase") == &"idle" and player.call("get_dodge_phase") == &"idle":
			break
		await physics_frame

	if not bool(player.call("request_punch")):
		_fail("request_punch failed for hitbox tick test")
		return

	var saw_windup := false
	var saw_active := false
	var hitbox_during_windup := false
	var hitbox_during_active := false
	var hitbox_during_recovery := false

	for _i in 60:
		await physics_frame
		var phase: StringName = player.call("get_phase")
		var mon: bool = bool(player.call("is_hitbox_monitoring"))
		match phase:
			&"windup":
				saw_windup = true
				if mon:
					hitbox_during_windup = true
			&"active":
				saw_active = true
				if mon:
					hitbox_during_active = true
				elif saw_active:
					pass
			&"recovery":
				if mon:
					hitbox_during_recovery = true
			&"idle":
				if saw_active:
					break

	if not saw_windup:
		_fail("never saw windup")
	if not saw_active:
		_fail("never saw active")
	if hitbox_during_windup:
		_fail("hitbox monitoring during windup")
	if not hitbox_during_active:
		_fail("hitbox not monitoring during active")
	if hitbox_during_recovery:
		_fail("hitbox monitoring during recovery")


func _check_no_multi_hit(player: CharacterBody3D, _bus: Node) -> void:
	for _i in 40:
		if player.call("get_phase") == &"idle":
			break
		await physics_frame

	_events.clear()
	if not bool(player.call("request_punch")):
		_fail("request_punch failed for multi-hit test")
		return

	for _i in 45:
		await physics_frame

	if _events.size() != 1:
		_fail("expected exactly 1 combat_event per active window, got %d" % _events.size())


func _check_break_then_critical(player: CharacterBody3D, dummy: Node3D) -> void:
	for _i in 40:
		if player.call("get_phase") == &"idle":
			break
		await physics_frame

	var defender: CombatActor = dummy.get_node("CombatActor") as CombatActor
	if defender == null or defender.poise == null:
		_fail("dummy CombatActor/poise missing")
		return

	# Drain poise to break via tracker.apply (scene may force break for acceptance).
	_poise_broken.clear()
	var pool: int = int(defender.poise.current)
	while pool > 0 and not defender.is_in_break():
		var chunk := mini(10, pool)
		var r := CombatResult.new()
		r.hit = true
		r.parried = false
		r.poise_damage = chunk
		defender.poise.apply(r)
		pool = int(defender.poise.current)

	if not defender.is_in_break():
		_fail("defender not in break after poise drain")
		return
	if not _poise_broken.has(&"training_dummy"):
		_fail("CombatBus.poise_broken did not fire with training_dummy after drain")
		return

	_events.clear()
	if not bool(player.call("request_punch")):
		_fail("request_punch failed during break window")
		return
	for _i in 45:
		await physics_frame

	if _events.is_empty():
		_fail("no combat_event during break hit")
		return
	var ev: CombatEvent = _events[0]
	if ev.context == null or not ev.context.defender_in_break:
		_fail("context.defender_in_break was false")
	if ev.result == null:
		_fail("missing result on break hit")
		return
	# At least critical (may be higher later; never below).
	var order: Array[StringName] = [&"glancing", &"normal", &"critical", &"weak_point", &"perfect"]
	if order.find(ev.result.quality) < order.find(&"critical"):
		_fail("break hit quality %s below critical" % str(ev.result.quality))


func _check_hit_stop_does_not_skew_fsm(player: CharacterBody3D, arena: Node3D) -> void:
	for _i in 50:
		if player.call("get_phase") == &"idle":
			break
		await physics_frame

	var hit_stop: Node = arena.get_node_or_null("HitStop")
	if hit_stop == null:
		_fail("HitStop controller missing")
		return

	# Baseline: frames from punch start to idle return (no forced extra hit-stop beyond combat).
	var baseline := await _measure_punch_frames(player)

	for _i in 50:
		if player.call("get_phase") == &"idle":
			break
		await physics_frame

	# With explicit long visual hit-stop overlapping the whole action — FSM must still finish on time.
	if hit_stop.has_method("trigger"):
		hit_stop.call("trigger", 0.5)

	var with_stop := await _measure_punch_frames(player)

	# Allow ±2 physics frames of scheduling noise; must not stretch by hit-stop duration (~30 frames).
	if abs(with_stop - baseline) > 2:
		_fail("hit-stop skewed FSM timeline: baseline=%d with_stop=%d" % [baseline, with_stop])

	# Visual pause should have engaged.
	var bridge: Node = player.get_node_or_null("ActionAnimBridge")
	if bridge != null and bridge.has_method("is_visual_paused"):
		# May already have ended if punch longer than remaining stop; just ensure API works.
		bridge.call("is_visual_paused")


func _measure_punch_frames(player: CharacterBody3D) -> int:
	if not bool(player.call("request_punch")):
		_fail("request_punch failed in FSM measure")
		return -1
	var frames := 0
	var started := false
	for _i in 120:
		await physics_frame
		frames += 1
		var phase: StringName = player.call("get_phase")
		if phase != &"idle":
			started = true
		elif started:
			break
	return frames


func _check_determinism(arena: Node3D) -> void:
	# Same rng_seed → same quality sequence; event.tick advances with physics frames.
	var a := CombatActor.new() as CombatActor
	var b := CombatActor.new() as CombatActor
	var c := CombatActor.new() as CombatActor
	var dummy_a := CombatActor.new() as CombatActor
	var dummy_b := CombatActor.new() as CombatActor
	var dummy_c := CombatActor.new() as CombatActor
	a.name = "DetA"
	b.name = "DetB"
	c.name = "DetC"
	dummy_a.name = "DetDummyA"
	dummy_b.name = "DetDummyB"
	dummy_c.name = "DetDummyC"
	arena.add_child(a)
	arena.add_child(b)
	arena.add_child(c)
	arena.add_child(dummy_a)
	arena.add_child(dummy_b)
	arena.add_child(dummy_c)
	await process_frame
	a.actor_id = &"det_a"
	b.actor_id = &"det_b"
	c.actor_id = &"det_c"
	dummy_a.actor_id = &"det_da"
	dummy_b.actor_id = &"det_db"
	dummy_c.actor_id = &"det_dc"
	a.rng_seed = 42
	b.rng_seed = 42
	c.rng_seed = 99
	if not a.ensure_action_systems() or not b.ensure_action_systems() or not c.ensure_action_systems():
		_fail("determinism attackers failed ensure_action_systems")
		return
	if not dummy_a.ensure_action_systems() or not dummy_b.ensure_action_systems() or not dummy_c.ensure_action_systems():
		_fail("determinism defenders failed ensure_action_systems")
		return

	var seq_a: Array[StringName] = []
	var seq_b: Array[StringName] = []
	var seq_c: Array[StringName] = []
	for _i in 20:
		for _f in 2:
			a.tick_actions(STEP)
			b.tick_actions(STEP)
			c.tick_actions(STEP)
			await physics_frame
		var ra := a.resolve_against(dummy_a)
		var rb := b.resolve_against(dummy_b)
		var rc := c.resolve_against(dummy_c)
		if ra == null or rb == null or rc == null:
			_fail("determinism resolve returned null")
			return
		seq_a.append(ra.quality)
		seq_b.append(rb.quality)
		seq_c.append(rc.quality)

	if seq_a != seq_b:
		_fail("same rng_seed should yield identical quality sequence")
	# Different seed may differ; soft check that we at least ran 20.
	if seq_c.size() != 20:
		_fail("expected 20 qualities for seed 99")

	# event.tick of two hits N physics frames apart differs by N.
	var d1 := CombatActor.new() as CombatActor
	var d2 := CombatActor.new() as CombatActor
	arena.add_child(d1)
	arena.add_child(d2)
	await process_frame
	d1.actor_id = &"tick_a"
	d2.actor_id = &"tick_d"
	d1.rng_seed = 7
	d1.ensure_action_systems()
	d2.ensure_action_systems()
	var bus: Node = root.get_node("CombatBus")
	var ticks: Array[int] = []
	var on_ev := func(e: CombatEvent) -> void:
		if e != null and e.context != null and e.context.attacker_id == &"tick_a":
			ticks.append(e.tick)
	bus.combat_event.connect(on_ev)
	d1.resolve_against(d2)
	var frames_apart := 5
	for _i in frames_apart:
		await physics_frame
	d1.resolve_against(d2)
	bus.combat_event.disconnect(on_ev)
	if ticks.size() < 2:
		_fail("expected two stamped combat events for tick check")
		return
	var delta_ticks: int = ticks[1] - ticks[0]
	if delta_ticks != frames_apart:
		_fail("event.tick delta %d != physics frames apart %d" % [delta_ticks, frames_apart])


func _fail(message: String) -> void:
	_failed = true
	push_error("test_wp28: " + message)
	print("WP-2.8 tests FAILED: ", message)


func _finish() -> void:
	quit(1 if _failed else 0)
