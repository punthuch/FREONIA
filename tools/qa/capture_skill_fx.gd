## C-02 art gate helper: plays a scripted fight in the arena (jab, Monkey Sky combo, a skill, the
## burst) for recording with Movie Maker, e.g.
## godot --path . --rendering-method gl_compatibility --fixed-fps 30 --write-movie out.avi --script tools/qa/capture_skill_fx.gd
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	current_scene = arena
	for _i in 10: await physics_frame
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		var e := arena.get_node_or_null(enemy_name)
		if e != null: e.set("test_disable_ai", true)
	var soldier := arena.get_node_or_null("SoldierSpear") as Node3D
	if soldier != null: soldier.global_position = Vector3(30, 0, 30)
	var teacher := arena.get_node_or_null("Teacher") as Node3D
	var player: Node3D = arena.get_node("Player")
	var actor: CombatActor = player.get_node("CombatActor") as CombatActor
	var caster: SkillCaster = player.get_node("SkillCaster") as SkillCaster
	var dummy: Node3D = arena.get_node("TrainingDummy")
	player.global_position = Vector3(0, player.global_position.y, 0)
	dummy.global_position = Vector3(0, dummy.global_position.y, 1.3)
	player.look_at(Vector3(0, player.global_position.y, 5), Vector3.UP, true)
	var bus: Node = root.get_node("CombatBus")
	bus.quest_flag_set.emit(&"learned_basic_muay", true)
	bus.quest_flag_set.emit(&"cleared_rice_field", true)
	caster.on_trial_passed(&"trial_parry_3")
	for _i in 20: await physics_frame
	for fam in [&"atk_a", &"atk_b"]:
		player.call("request_attack", fam)
		await _idle(actor, 12)
	for fam in [&"atk_a", &"atk_a", &"atk_d"]:
		player.call("request_attack", fam)
		await _idle(actor, 2)
	await _idle(actor, 30)
	for slot in [1, 3, 4]:
		caster.request_skill(slot)
		await _idle(actor, 30)
	var spirit: ClassResource = player.get_node("ClassResource").get("resource")
	spirit.restore(spirit.maximum)
	for _i in 30: await physics_frame
	caster.request_burst()
	await _idle(actor, 60)
	quit(0)


func _idle(actor: CombatActor, extra: int) -> void:
	for _i in 600:
		if actor.get_action_phase() == &"idle" and not paused: break
		await process_frame
	for _i in extra: await process_frame
