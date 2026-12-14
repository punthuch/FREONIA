## Headless C-01: skill slots 1–4 and the class burst in the arena. Slot unlocks (default, rank from
## quest flags, trial), cost and cooldown, skill_started phases on CombatBus, the HUD cooldown and
## burst hint, จิตนักรบ filling and paying the burst, and burst hits resolving with the burst skill.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed := false
var _started: Array = []
var _events: Array = []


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
	var player: Node3D = arena.get_node("Player")
	var actor: CombatActor = player.get_node("CombatActor") as CombatActor
	var caster: SkillCaster = player.get_node_or_null("SkillCaster") as SkillCaster
	var hud: Node = arena.get_node("CombatHud")
	var bus: Node = root.get_node("CombatBus")
	if caster == null:
		_fail("SkillCaster missing on the player")
		_finish(arena)
		return
	bus.skill_started.connect(func(a: StringName, s: StringName, ph: StringName) -> void: _started.append([a, s, ph]))
	bus.combat_event.connect(func(e: CombatEvent) -> void: _events.append(e))

	# Slot 1 is open by default; using it spends STA, starts the action and its cooldown.
	var sta_before: int = actor.resources.current(&"sta")
	var r: StringName = caster.request_skill(1)
	if r != &"ok":
		_fail("slot 1 refused: %s" % r)
	if actor.get_current_action_id() != &"warrior_swap_teeth":
		_fail("slot 1 started %s" % actor.get_current_action_id())
	if actor.resources.current(&"sta") != sta_before - 10:
		_fail("slot 1 did not spend 10 STA (%d -> %d)" % [sta_before, actor.resources.current(&"sta")])
	if not _started.has([&"player", &"warrior_swap_teeth", &"windup"]):
		_fail("skill_started windup not announced: %s" % [_started])
	if caster.request_skill(1) != &"busy":
		_fail("second press mid-action was not refused as busy")
	await process_frame
	if float(hud.call("cooldown_left", &"warrior_swap_teeth")) <= 0.0:
		_fail("HUD shows no cooldown after the skill")
	await _wait_idle(actor)
	for ph in [&"active", &"recovery"]:
		if not _started.has([&"player", &"warrior_swap_teeth", ph]):
			_fail("skill_started %s not announced" % ph)
	if caster.request_skill(1) != &"cooldown":
		_fail("slot 1 usable during its cooldown")

	# Slot 2 opens with rank_trainee (quest flag learned_basic_muay), slot 3 with trial_parry_3,
	# slot 4 with rank_adept (cleared_rice_field).
	if caster.request_skill(2) != &"locked": _fail("slot 2 open before the rank")
	bus.quest_flag_set.emit(&"learned_basic_muay", true)
	if not caster.loadout.is_unlocked(2) or not bool(hud.call("is_slot_unlocked", 2)):
		_fail("slot 2 did not open on learned_basic_muay")
	if caster.request_skill(3) != &"locked": _fail("slot 3 open before its trial")
	var director := arena.get_node("QuestDirector")
	director.emit_signal("trial_passed", &"trial_parry_3")
	if not caster.loadout.is_unlocked(3): _fail("slot 3 did not open on trial_parry_3")
	if caster.request_skill(4) != &"locked": _fail("slot 4 open before rank_adept")
	bus.quest_flag_set.emit(&"cleared_rice_field", true)
	if not caster.loadout.is_unlocked(4): _fail("slot 4 did not open on cleared_rice_field")
	if not String(hud.call("slot_text", 3)).contains(TranslationServer.translate("SKILL_BREAK_TRUNK")):
		_fail("HUD slot 3 does not name its skill: %s" % hud.call("slot_text", 3))
	for pair in [[2, &"warrior_dart_knee"], [3, &"warrior_break_trunk"], [4, &"warrior_crocodile_tail"]]:
		await _wait_idle(actor)
		var got: StringName = caster.request_skill(pair[0])
		if got != &"ok" or actor.get_current_action_id() != pair[1]:
			_fail("slot %d: %s / %s" % [pair[0], got, actor.get_current_action_id()])
	await _wait_idle(actor)
	if not String(hud.call("slot_text", 3)).contains("."):
		_fail("HUD slot 3 shows no cooldown after use: %s" % hud.call("slot_text", 3))

	# Burst: refused until จิตนักรบ is full, then empties it and hits with the burst skill.
	var binder := player.get_node("ClassResource")
	var spirit: ClassResource = binder.get("resource")
	if spirit == null or spirit.res_id != &"spirit":
		_fail("player does not carry warrior_spirit")
		_finish(arena)
		return
	if caster.request_burst() != &"cost" and spirit.current < spirit.maximum:
		_fail("burst allowed with an empty gauge")
	spirit.restore(spirit.maximum)
	await process_frame
	if not bool(hud.call("is_burst_ready")): _fail("HUD burst hint not shown at full spirit")
	var dummy: Node3D = arena.get_node("TrainingDummy")
	dummy.global_position = player.global_position + Vector3(1.0, 0.0, 0.0)
	await physics_frame
	_events.clear()
	if caster.request_burst() != &"ok": _fail("burst refused at full spirit")
	if spirit.current != 0: _fail("burst did not empty the gauge (%d)" % spirit.current)
	if not _started.has([&"player", &"warrior_burst_unbound", &"windup"]): _fail("burst windup not announced")
	await _wait_idle(actor)
	var burst_hits := _events.filter(func(e: CombatEvent) -> bool:
		return e.context != null and e.context.attacker_id == &"player" and e.context.skill_id == &"warrior_burst_unbound")
	if burst_hits.is_empty():
		_fail("burst did not hit the dummy next to the player")

	# Spirit fills from real hits (gain.hit) on the skill's own events.
	if spirit.current <= 0:
		_fail("burst hit did not refill any spirit (%d)" % spirit.current)

	# Checkpoint round trip.
	var saved: Dictionary = caster.checkpoint_save()
	if saved.rank != "rank_adept" or not "trial_parry_3" in saved.trials:
		_fail("checkpoint_save missing rank/trials: %s" % [saved])
	_finish(arena)


func _wait_idle(actor: CombatActor) -> void:
	for _i in 240:
		if actor.get_action_phase() == &"idle":
			return
		await physics_frame
	_fail("actor never returned to idle")


func _finish(arena: Node) -> void:
	arena.queue_free()
	await process_frame
	if _failed:
		print("C-01 skills scene tests FAILED")
		quit(1)
	else:
		print("C-01 skills scene tests passed")
		quit(0)


func _fail(msg: String) -> void:
	_failed = true
	push_error(msg)
	print("FAIL: " + msg)
