## WP-V.4: the rice field spawns both enemy kinds with their own actor ids, hits take HP, defeats are
## counted, removed and respawned, the goal sets the exit flag once, and a 5-minute fight loop (with
## regular defeats and respawns) never leaves an enemy stuck.
extends SceneTree

var failures := 0
var clock := 0.0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bus := root.get_node("CombatBus")
	var flags: Array = []
	bus.quest_flag_set.connect(func(f: StringName, _v: Variant) -> void: flags.append(f))
	for kind in ["wild_cock", "field_ghost"]:
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/enemies/%s.json" % kind))
		_check(EnemyBrain.valid_def(row), kind + " is a valid enemy@1")
		_check(TranslationServer.translate(row.label_key) != row.label_key, kind + " has a name")
	var field := (load("res://scenes/field/rice_field.tscn") as PackedScene).instantiate()
	root.add_child(field)
	await _frames(5)
	var ids: Array = field.enemies.keys().map(func(k: StringName) -> String: return String(k))
	ids.sort()
	_check(ids == ["field_ghost_3", "wild_cock_1", "wild_cock_2"], "three enemies with their own ids (%s)" % [ids])
	_check(field.arena.get_node_or_null("TrainingDummy") == null, "camp props removed")
	var pa: CombatActor = field.player.get_node("CombatActor")
	var cock: EnemyController = field.enemies[&"wild_cock_1"].node
	var before := int(cock.combat_actor.resources.current(&"hp"))
	pa.resolve_against(cock.combat_actor, &"muay", &"basic")
	_check(int(cock.combat_actor.resources.current(&"hp")) < before, "a hit takes enemy HP")
	pa.takes_damage = false

	# Defeat, removal, respawn.
	field.layout.respawn_sec = 1.0
	field.layout.remove_after_sec = 0.3
	cock.combat_actor.receive_damage(100000)
	await _frames(2)
	_check(field.defeats == 1 and not field.enemies.has(&"wild_cock_1"), "defeat counted")
	_check(field.goal_label.text == TranslationServer.translate("FLOW_FIELD_GOAL") % [1, 6], "goal shows 1/6")
	await create_timer(0.6).timeout
	_check(not is_instance_valid(cock), "defeated enemy removed")
	await create_timer(0.7).timeout
	_check(field.enemies.size() == 3 and field.enemies.has(&"wild_cock_4"), "respawned at its spot (%s)" % [field.enemies.keys()])

	# 5-minute loop: enemies fight an unhurt player; one is defeated every 20 s.
	var last := {}
	var gap := [0.0]
	bus.action_phase_changed.connect(func(id: StringName, _a: StringName, phase: StringName) -> void:
		if phase == &"active" and field.enemies.has(id):
			gap[0] = maxf(gap[0], clock - float(last.get(id, clock)))
			last[id] = clock)
	var step := 1.0 / float(Engine.physics_ticks_per_second)
	var next_kill := 20.0
	var attacks := [0]
	bus.action_phase_changed.connect(func(id: StringName, _a: StringName, phase: StringName) -> void:
		if phase == &"active" and field.enemies.has(id):
			attacks[0] += 1)
	while clock < 300.0:
		await physics_frame
		clock += step
		field.player.global_position = Vector3(0, field.player.global_position.y, 0)
		if clock >= next_kill and not field.enemies.is_empty():
			next_kill += 20.0
			var id: StringName = field.enemies.keys()[0]
			last.erase(id)
			field.enemies[id].node.combat_actor.receive_damage(100000)
	_check(attacks[0] > 200, "enemies keep attacking (%d attacks)" % attacks[0])
	_check(gap[0] < 10.0, "no enemy idle more than 10 s while alive (%.1f)" % gap[0])
	_check(field.defeats >= 15, "defeats keep coming (%d)" % field.defeats)
	_check(flags.count(&"cleared_rice_field") == 1, "exit flag once (%d)" % flags.count(&"cleared_rice_field"))
	_check(field.enemies.size() >= 2, "field stays populated (%d)" % field.enemies.size())

	# V.17: a defeat right before leaving the field leaves timers behind; they must fire quietly
	# (run_all fails on any engine ERROR, such as a lambda whose captured enemy was freed).
	var any_id: StringName = field.enemies.keys()[0]
	field.enemies[any_id].node.combat_actor.receive_damage(100000)
	field.queue_free()
	await create_timer(7.0, true, false, true).timeout
	_check(true, "timers after leaving the field")
	print("Field tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _frames(n: int) -> void:
	for i in n:
		await process_frame
