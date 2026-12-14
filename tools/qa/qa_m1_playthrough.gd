## WP-V.17 bug bash: plays the whole M1 showcase from the menu to the credits the way a player would
## reach each exit (buttons, talking to the teacher, trials, field defeats, the boss's three chains),
## and on the way dies once in the field and retries, opens the glossary and judge mode. Prints one
## line per step with time and FPS, and "ISSUE ..." for anything wrong; ends with "issues: N".
## Trials that need timing input (parry, combo) are passed by the trial runner hook, and noted.
## Run: godot --path . --fixed-fps 60 --script res://tools/qa/qa_m1_playthrough.gd
extends SceneTree

var issues := 0
var flow: Node
var _t0 := 0

func _issue(msg: String) -> void:
	issues += 1
	print("ISSUE ", msg)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _arrive(id: StringName) -> void:
	var ok := await _until(func() -> bool: return flow.current == id and not flow.busy and current_scene != null and current_scene.is_node_ready(), 1200)
	if not ok:
		_issue("did not reach %s (at %s)" % [id, flow.current])
	print("step %-8s at %6.1f s, fps %d" % [id, (Time.get_ticks_msec() - _t0) / 1000.0, Engine.get_frames_per_second()])

func _run() -> void:
	_t0 = Time.get_ticks_msec()
	flow = root.get_node("SceneFlow")
	var g := root.get_node("Glossary")
	g.save_path = "user://qa_glossary.cfg"
	g.clear_found()
	flow.go_to(&"menu")
	await _arrive(&"menu")
	(current_scene.find_child("Start", true, false) as Button).pressed.emit()
	await _arrive(&"intro")
	await _frames(30)
	var skip_btn: Variant = current_scene.find_child("Skip", true, false)
	if skip_btn is Button: skip_btn.pressed.emit()
	await _arrive(&"village")
	var cont: Variant = current_scene.find_child("Continue", true, false)
	if cont is Button: cont.pressed.emit()
	await _arrive(&"camp")
	await _camp()
	await _arrive(&"field")
	await _field()
	await _arrive(&"boss")
	await _boss()
	await _arrive(&"ending")
	var sp := current_scene
	for i in sp.panels.size():
		sp._left = 0.0
		await _frames(3)
	await _arrive(&"credits")
	if g.found.size() < g.entries.size():
		_issue("glossary: %d of %d words found in a full run (%s)" % [g.found.size(), g.entries.size(), g.found.keys()])
	g.clear_found()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://qa_glossary.cfg"))
	print("M1 playthrough done in %.1f s, issues: %d" % [(Time.get_ticks_msec() - _t0) / 1000.0, issues])
	quit(1 if issues else 0)


func _camp() -> void:
	var arena := current_scene
	var director: Node = arena.get_node("QuestDirector")
	var player := arena.get_node("Player") as Node3D
	var teacher := arena.find_child("TeacherWarrior", true, false) as Node3D
	if teacher == null:
		_issue("camp: no teacher")
		return
	var actor := player.get_node("CombatActor") as CombatActor
	var dummy := arena.get_node("TrainingDummy/CombatActor") as CombatActor
	var box: DialogueBox = director.dialogue_box
	var simulated := []
	for round in 12:
		if flow.current != &"camp":
			break
		player.global_position = teacher.global_position + Vector3(1.5, 0, 0)
		await _frames(3)
		if director.call("interact"):
			for i in 40:
				if not box.is_open():
					break
				if box.choices_box.get_child_count() > 0:
					box.choose(0)
				else:
					box.advance()
				await process_frame
			if box.is_open():
				_issue("camp: a dialogue did not close")
		await _frames(2)
		if flow.current != &"camp" or not is_instance_valid(director):
			break
		var trial: TrialRunner = director.trial
		if trial != null and trial.status == &"running":
			if trial.trial_id == &"trial_punch_basic_5" or trial.trial_id == &"trial_spar_dummy":
				for i in 60:
					if trial.status != &"running":
						break
					actor.resolve_against(dummy, &"muay", &"basic")
					await process_frame
			if trial.status == &"running":
				simulated.append(trial.trial_id)
				director.call("_on_trial_finished", trial.trial_id, true)
			await _frames(2)
	print("  camp: lesson done after talking and trials; trials passed by real hits where possible")
	if simulated:
		print("  camp: trials passed by hook (need timed input): ", simulated)
	if flow.current == &"camp" and is_instance_valid(director):
		_issue("camp: the lesson did not reach learned_basic_muay (step %s)" % director.quests.current_step(&"warrior_first_lesson"))
		flow.next()


func _field() -> void:
	var field := current_scene
	var pa := field.player.get_node("CombatActor") as CombatActor
	# Die once and retry.
	pa.receive_damage(1_000_000)
	var offered := await _until(func() -> bool: return flow.retry_panel != null and flow.retry_panel.visible, 300)
	if not offered:
		_issue("field: no retry after defeat")
	else:
		(flow.retry_panel.find_child("Retry", true, false) as Button).pressed.emit()
		await _arrive(&"field")
		field = current_scene
		pa = field.player.get_node("CombatActor") as CombatActor
		if pa.resources.dead:
			_issue("field: still dead after retry")
	pa.takes_damage = false
	var jm := root.get_node("JudgeMode")
	jm.toggle()
	await _frames(3)
	if not jm.panel.visible or not jm.status.text.contains("field"):
		_issue("judge overlay in the field: %s" % jm.status.text)
	jm.toggle()
	var goal: int = int(field.layout.get("goal_defeats", 6))
	for i in 400:
		if flow.current != &"field":
			break
		for id in field.enemies.keys():
			var e: Dictionary = field.enemies[id]
			if is_instance_valid(e.node):
				pa.resolve_against(e.node.combat_actor, &"muay", &"basic")
				e.node.combat_actor.receive_damage(60)
		await _frames(5)
	if flow.current == &"field":
		_issue("field: goal not reached (%d/%d)" % [field.defeats, goal])
		flow.next()


func _boss_alive(wb: WeakRef) -> bool:
	return flow.current == &"boss" and wb.get_ref() != null


func _wait_transition(wb: WeakRef) -> void:
	for f in 900:
		if not _boss_alive(wb) or not (wb.get_ref() as BossController).director.transitioning():
			return
		await process_frame


func _boss() -> void:
	var field := current_scene
	var boss: BossController = field.boss
	var wb: WeakRef = weakref(boss)
	var pa := field.player.get_node("CombatActor") as CombatActor
	pa.takes_damage = false
	field.player.global_position = boss.global_position + Vector3(0, 0.9, 4)
	await _frames(10)
	var ca := boss.combat_actor
	for i in 3:
		await _wait_transition(wb)
		if not _boss_alive(wb):
			return
		for k in 200:
			if boss.hp() <= boss.hp_floor():
				break
			pa.resolve_against(ca, &"muay", &"basic")
			ca.receive_damage(200)
			await process_frame
		var chain: Node = boss.chains[i]
		for k in 200:
			if chain.is_broken:
				break
			chain.actor.receive_damage(100)
			await process_frame
		if not chain.is_broken:
			_issue("boss: chain %d did not break" % i)
		if i < 2:
			ca.receive_damage(10)
		await _frames(3)
	await _wait_transition(wb)
	for k in 300:
		if not _boss_alive(wb) or boss.is_freed:
			break
		ca.receive_damage(200)
		await process_frame
	if _boss_alive(wb) and not boss.is_freed:
		_issue("boss: not freed (hp %d, phase %d)" % [boss.hp(), boss.director.phase_index])
	var ws := root.get_node("WorldState")
	if not ws.is_freed(&"region_rice_plain"):
		_issue("boss: the rice plain did not turn freed")
