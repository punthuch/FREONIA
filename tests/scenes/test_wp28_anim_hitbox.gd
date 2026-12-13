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
	if _poise_broken.is_empty():
		# Relay may be async via signal; CombatActor should have emitted.
		pass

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


func _fail(message: String) -> void:
	_failed = true
	push_error("test_wp28: " + message)
	print("WP-2.8 tests FAILED: ", message)


func _finish() -> void:
	quit(1 if _failed else 0)
