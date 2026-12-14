## WP-V.3 soak: 10 minutes of fight time with an idle player at a fixed seed. The boss keeps attacking
## (no stuck state), never leaves its phase list, and enrages at 300 s of engaged time.
extends SceneTree

const SOAK_SEC := 600.0
var failures := 0
var clock := 0.0
var engaged_at := -1.0
var enraged_at := -1.0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bus := root.get_node("CombatBus")
	var field := (load("res://scenes/boss/boss_field.tscn") as PackedScene).instantiate()
	root.add_child(field)
	await process_frame
	var boss: BossController = field.boss
	(field.player.get_node("CombatActor") as CombatActor).takes_damage = false   # idle, unhurt player
	field.player.global_position = boss.spawn_point + Vector3(0, 0.9, 4)
	boss.director.enraged.connect(func(_b: StringName) -> void: enraged_at = clock)
	var attacks := {}
	var last_attack := [0.0]
	var longest_gap := [0.0]
	bus.action_phase_changed.connect(func(id: StringName, action: StringName, phase: StringName) -> void:
		if id == boss.enemy_id and phase == &"active":
			attacks[action] = attacks.get(action, 0) + 1
			longest_gap[0] = maxf(longest_gap[0], clock - last_attack[0])
			last_attack[0] = clock)
	var t0 := Time.get_ticks_msec()
	var step := 1.0 / float(Engine.physics_ticks_per_second)
	while clock < SOAK_SEC:
		await physics_frame
		clock += step
		if engaged_at < 0.0 and boss.engaged:
			engaged_at = clock
	var real := (Time.get_ticks_msec() - t0) / 1000.0
	print("soak: %.0f s fight in %.1f s real; engaged at %.2f s, enraged at %.2f s; attacks %s; longest gap %.1f s"
		% [clock, real, engaged_at, enraged_at, attacks, longest_gap[0]])
	_check(engaged_at >= 0.0 and engaged_at < 1.0, "boss engages the idle player at once")
	_check(enraged_at > 0.0 and absf((enraged_at - engaged_at) - 300.0) < 0.1, "enrage at 300 s engaged (%.2f)" % (enraged_at - engaged_at))
	_check(attacks.keys().all(func(a: StringName) -> bool: return a in [&"buffalo_horn_toss", &"buffalo_stomp"]), "only phase 1 attacks while the player never hits")
	_check(attacks.values().reduce(func(a: int, b: int) -> int: return a + b, 0) > 100, "keeps attacking for 10 minutes")
	_check(longest_gap[0] < 10.0, "never stuck more than 10 s without an attack (%.1f)" % longest_gap[0])
	_check(boss.hp() == boss.max_hp and not boss.is_freed and boss.director.phase_index == 0, "untouched boss stays full in phase 1")
	print("Boss soak tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)
