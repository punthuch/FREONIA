## WP-V.10: the shadow-puppet player shows each panel's silhouettes and subtitle (Thai and English keys),
## moves through the panels on time, can be skipped with the button or by holding accept, and moves the
## showcase on when it ends. Both cutscene files are valid and every subtitle key is translated.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for path in ["res://data/defs/flow/cutscene_intro.json", "res://data/defs/flow/cutscene_ending.json"]:
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_check(row is Dictionary and row.schema == "cutscene@1" and not row.panels.is_empty(), path + " valid")
		var total := 0.0
		for p in row.panels:
			total += float(p.sec)
			for loc in ["th", "en"]:
				Localization.set_locale(loc)
				_check(tr(p.sub_key) != p.sub_key, "%s %s translated" % [p.sub_key, loc])
		Localization.set_locale("th")
		if path.ends_with("intro.json"):
			_check(total >= 20.0 and total <= 90.0, "intro length %.0f s within the 90 s cap" % total)

	var flow := root.get_node("SceneFlow")
	flow.fade_sec = 0.0
	await flow.go_to(&"intro")
	await _frames(2)
	var sp := current_scene
	_check(sp.scene_file_path == "res://scenes/flow/shadow_play.tscn" and sp.panels.size() == 4, "intro plays the intro cutscene")
	_check(sp.subtitle.text == tr("CUT_INTRO_1") and sp.stage.get_child_count() == 1, "panel 1: subtitle and one silhouette")
	sp._left = 0.0
	await _frames(2)
	_check(sp.index == 1 and sp.subtitle.text == tr("CUT_INTRO_2") and sp.stage.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size() == 2, "moves to panel 2 on time")

	# Hold accept to skip.
	Input.action_press(&"ui_accept")
	await create_timer(0.8).timeout
	Input.action_release(&"ui_accept")
	await _frames(4)
	_check(flow.current == &"village", "holding accept skips to the village")

	# The ending plays to its end by itself.
	await flow.go_to(&"ending")
	await _frames(2)
	sp = current_scene
	var ended := [false]
	sp.finished.connect(func(skipped: bool) -> void: ended[0] = not skipped)
	for i in sp.panels.size():
		sp._left = 0.0
		await _frames(2)
	await _frames(4)
	_check(ended[0] and flow.current == &"credits", "ending runs out and moves to the credits")
	print("Shadow play tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _frames(n: int) -> void:
	for i in n:
		await process_frame
