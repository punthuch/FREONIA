## Headless WP-3.9: teacher NPC in the arena — prompt in range, dialogue per quest step,
## trial started by the step and advanced by real combat events.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	TranslationServer.set_locale("en")
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		arena.get_node(enemy_name).set("test_disable_ai", true)

	var director: Node = arena.get_node_or_null("QuestDirector")
	var teacher: Node3D = arena.get_node_or_null("TeacherWarrior") as Node3D
	if director == null or teacher == null:
		_fail("arena missing QuestDirector or TeacherWarrior")
		_finish(arena)
		return
	director.set("test_disable_input", true)
	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	var quests: QuestRunner = director.get("quests")
	var box: DialogueBox = director.get("dialogue_box")
	var prompt: InteractPrompt = director.get("prompt")
	var tracker: QuestTracker = director.get("tracker")

	# Far away: no prompt, interact does nothing.
	if prompt.visible or bool(director.call("interact")):
		_fail("prompt/interact active while far from the teacher")

	# Walk up: prompt names the teacher.
	player.global_position = teacher.global_position + Vector3(1.5, 0.0, 0.0)
	await physics_frame
	await physics_frame
	if not prompt.visible or not prompt.text.contains("Muay Teacher"):
		_fail("prompt not shown near teacher: '%s'" % prompt.text)

	# Talk: the intro dialogue of the not-yet-started quest opens.
	if not bool(director.call("interact")) or not box.is_open():
		_fail("intro dialogue did not open")
		_finish(arena)
		return
	if box.runner.current().get("text_key", "") != "DLG_WL_INTRO_001":
		_fail("wrong first line: %s" % box.runner.current())
	box.advance()
	box.choose(0)
	box.advance()
	if box.is_open():
		_fail("intro dialogue did not close")
	if quests.current_step(&"warrior_first_lesson") != &"punch":
		_fail("quest not on punch step: %s" % quests.current_step(&"warrior_first_lesson"))
	var trial: TrialRunner = director.get("trial")
	if trial == null or trial.trial_id != &"trial_punch_basic_5" or trial.status != &"running":
		_fail("punch trial not started by the step")
		_finish(arena)
		return
	if not tracker.objective_text(&"warrior_first_lesson").contains("0/5"):
		_fail("tracker objective wrong: %s" % tracker.objective_text(&"warrior_first_lesson"))

	# Five real basic hits on the dummy pass the trial.
	var actor: CombatActor = player.get_node("CombatActor") as CombatActor
	var dummy_actor: CombatActor = arena.get_node("TrainingDummy/CombatActor") as CombatActor
	var landed := 0
	for _i in 20:
		var r: CombatResult = actor.resolve_against(dummy_actor, &"muay", &"basic")
		if r != null and r.hit:
			landed += 1
		if quests.current_step(&"warrior_first_lesson") != &"punch":
			break
	if quests.current_step(&"warrior_first_lesson") != &"talk_parry":
		_fail("punch trial did not advance the quest (landed=%d)" % landed)

	# Talking again opens the parry lesson, not the intro.
	await physics_frame
	if not bool(director.call("interact")):
		_fail("parry dialogue did not open")
	elif box.runner.current().get("text_key", "") == "DLG_WL_INTRO_001":
		_fail("intro reopened instead of the parry lesson")

	_finish(arena)


func _finish(arena: Node) -> void:
	arena.queue_free()
	await process_frame
	if _failed:
		print("WP-3.9 quest flow tests FAILED")
		quit(1)
		return
	print("WP-3.9 quest flow tests passed")
	quit(0)


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-3.9: " + msg)
	print("FAIL: ", msg)
