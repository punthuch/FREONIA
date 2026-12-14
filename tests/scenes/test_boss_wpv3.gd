## WP-V.3: the boss field. HP clamps at each phase threshold until that phase's chain breaks; each chain is
## hittable only in its phase; a break signals CombatBus and breaks the boss's poise; at 0 HP the boss is
## freed once (no death); a leash restores full HP, the chains and the first phase; real hits take HP.
extends SceneTree

const DerivedStats := preload("res://core/attributes/derived_stats.gd")

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bus := root.get_node("CombatBus")
	var broken: Array = []
	var freed: Array = []
	var died: Array = []
	var poise_breaks: Array = []
	bus.chain_broken.connect(func(b: StringName, c: StringName) -> void: broken.append([b, c]))
	bus.boss_freed.connect(func(b: StringName) -> void: freed.append(b))
	bus.actor_died.connect(func(a: StringName) -> void: died.append(a))
	bus.poise_broken.connect(func(a: StringName) -> void: poise_breaks.append(a))
	var field := (load("res://scenes/boss/boss_field.tscn") as PackedScene).instantiate()
	root.add_child(field)
	await _frames(5)
	var boss: BossController = field.boss
	_check(boss != null and boss.director != null, "boss built with a director")
	if boss == null or boss.director == null:
		_finish()
		return
	_check(field.arena.get_node_or_null("TrainingDummy") == null and field.arena.get_node_or_null("TeacherWarrior") == null, "camp props removed")
	var ca := boss.combat_actor
	var derived: Dictionary = DerivedStats.calculate(ca.snapshot_attrs())
	_check(boss.max_hp == int(derived.max_hp) * 12 and boss.hp() == boss.max_hp, "max HP = derived x hp_scale (%d)" % boss.max_hp)
	_check(boss.chains.size() == 3, "three chains")
	_check(is_equal_approx(boss.chains[0].max_hp, roundi(0.06 * boss.max_hp)), "chain HP = hp_pct x boss max")
	_check(boss.chains[0].active and not boss.chains[1].active and not boss.chains[2].active, "only the first chain is hittable")
	var bar: BossBar = field.bar
	_check(bar.title.text == TranslationServer.translate("ENEMY_BOSS_CHAIN_BUFFALO") and bar.pips.get_child_count() == 3 and bar.get_node("Box/Bar/Ticks").get_child_count() == 2, "boss bar: name, 2 phase ticks, 3 chain pips")

	# A real hit takes HP (CombatActor.takes_damage), then the AI is held for the scripted part.
	var pa: CombatActor = field.player.get_node("CombatActor")
	pa.resolve_against(ca, &"muay", &"basic")
	_check(boss.hp() < boss.max_hp, "a resolved hit takes boss HP (%d/%d)" % [boss.hp(), boss.max_hp])
	boss.test_disable_ai = true
	pa.takes_damage = false

	# Phase 1: clamp above 60 % until the left horn chain breaks.
	ca.receive_damage(10_000_000)
	await _frames(2)
	_check(boss.hp() == floori(0.6 * boss.max_hp) + 1 and boss.director.phase_index == 0, "p1 clamps above 60%% (hp %d)" % boss.hp())
	_check(boss.chains[1].actor.receive_damage(999) == 0, "p2 chain ignores hits in p1")
	boss.chains[0].actor.receive_damage(10_000_000)
	await _frames(2)
	_check(broken.size() == 1 and broken[0][1] == &"chain_left_horn", "left horn chain broke on the bus")
	_check(poise_breaks.has(ca.actor_id) and ca.is_in_break(), "chain break breaks the boss's poise")
	ca.receive_damage(10)
	await _frames(2)
	_check(boss.director.phase_index == 1 and boss.director.transitioning() and ca.poise_immune, "p2 starts with a transition (poise immune)")
	_check(not boss.chains[1].active, "no chain hits during the transition")

	# Leash mid-fight: player runs off, everything comes back.
	field.player.global_position = boss.spawn_point + Vector3(0, 0.9, 40)
	await _physics(3)
	_check(boss.hp() == boss.max_hp and boss.director.phase_index == 0 and not boss.engaged, "leash: full HP, first phase")
	_check(boss.chains.all(func(c: Node) -> bool: return not c.is_broken and c.hp() == c.max_hp), "leash: chains restored")
	_check(boss.chains[0].active and not boss.chains[1].active, "leash: first chain hittable again")
	field.player.global_position = boss.spawn_point + Vector3(0, 0.9, 6)

	# Full run: three phases, three chains, then freed.
	var thresholds := [0.6, 0.3]
	for i in 3:
		await _wait_transition(boss)
		ca.receive_damage(10_000_000)
		await _frames(2)
		var floor_hp: int = floori(thresholds[i] * boss.max_hp) + 1 if i < 2 else 1
		_check(boss.hp() == floor_hp and boss.director.phase_index == i, "phase %d clamps at %d (hp %d)" % [i + 1, floor_hp, boss.hp()])
		_check(boss.chains[i].active, "chain %d hittable in its phase" % (i + 1))
		boss.chains[i].actor.receive_damage(10_000_000)
		await _frames(2)
		if i < 2:
			ca.receive_damage(10)
			await _frames(2)
	_check(broken.size() == 4, "every chain broke once more after the leash (%d)" % broken.size())
	ca.receive_damage(10_000_000)
	await _frames(3)
	ca.receive_damage(10_000_000)
	await _frames(3)
	_check(freed.size() == 1 and freed[0] == &"boss_chain_buffalo", "freed exactly once (%s)" % [freed])
	_check(boss.is_freed and not ca.resources.dead and boss.hp() >= 1, "freed, not dead")
	_check(not died.has(ca.actor_id), "no death signal for the boss")
	_check(bar.banner.visible and bar.banner.text == TranslationServer.translate("BOSS_CHAIN_BUFFALO_FREED"), "freed banner")
	_check(field.find_children("*", "RigidBody3D", true, false).is_empty(), "no loot dropped")
	_finish()

func _finish() -> void:
	print("Boss field tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _wait_transition(boss: BossController) -> void:
	for i in 400:
		if not boss.director.transitioning():
			return
		await physics_frame

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _physics(n: int) -> void:
	for i in n:
		await physics_frame
