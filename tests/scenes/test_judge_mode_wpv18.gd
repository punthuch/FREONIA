## WP-V.18: F1 opens the judge overlay (when the flag allows), it has a jump button per showcase step that
## goes straight there, "player takes no damage" holds across steps and turns back off, the status line
## shows the step, and the admin room keeps F1 for its own panel.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _f1() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_F1
	ev.pressed = true
	root.push_input(ev)
	await process_frame

func _run() -> void:
	var judge := root.get_node("JudgeMode")
	var flow := root.get_node("SceneFlow")
	flow.fade_sec = 0.0
	await flow.go_to(&"menu")
	await _f1()
	_check(judge.panel.visible, "F1 opens the judge overlay")
	var steps: Node = judge.panel.find_child("Steps", true, false)
	_check(steps.get_child_count() == flow.steps.size(), "one jump button per step (%d)" % steps.get_child_count())
	(steps.get_node("Go_boss") as Button).pressed.emit()
	for i in 6: await process_frame
	_check(flow.current == &"boss", "jump straight to the boss")
	var actor := current_scene.find_child("Player", true, false).get_node("CombatActor") as CombatActor
	_check(actor.takes_damage, "boss fight: player takes damage by default")
	judge.god_box.toggled.emit(true)
	_check(not actor.takes_damage, "judge: no damage")
	(steps.get_node("Go_field") as Button).pressed.emit()
	for i in 6: await process_frame
	actor = current_scene.find_child("Player", true, false).get_node("CombatActor") as CombatActor
	_check(flow.current == &"field" and not actor.takes_damage, "no-damage holds into the field")
	judge.god_box.toggled.emit(false)
	_check(actor.takes_damage, "and turns back off")
	await process_frame
	_check(judge.status.text.contains("field"), "status shows the step (%s)" % judge.status.text)
	await _f1()
	_check(not judge.panel.visible, "F1 closes it")

	FeatureFlags.set_override(&"judge_mode", false)
	await _f1()
	_check(not judge.panel.visible, "flag off: no overlay")
	FeatureFlags.reset()

	var admin := (load("res://scenes/admin/admin_sandbox.tscn") as PackedScene).instantiate()
	root.add_child(admin)
	current_scene.queue_free()
	current_scene = admin
	for i in 5: await process_frame
	await _f1()
	_check(not judge.panel.visible, "admin room keeps F1 for its panel")
	print("Judge mode tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)
