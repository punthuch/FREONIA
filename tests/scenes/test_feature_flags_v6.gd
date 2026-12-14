## WP-V.6: the M1 profile switches off systems outside the showcase (other classes' skill trees, the
## class resource debug switch, the debug readout) without deleting them; the dev profile turns them on;
## bad files and unknown flags or profiles are refused.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	FeatureFlags.reset()
	_check(FeatureFlags.profile() == "m1", "default profile is m1")
	for f in [&"skill_tree_preview", &"class_resource_cycle", &"combat_debug_overlay"]:
		_check(not FeatureFlags.enabled(f), "m1 hides " + f)
	_check(FeatureFlags.enabled(&"flow_skip"), "m1 keeps the F9 skip")
	_check(not FeatureFlags.enabled(&"no_such_flag"), "unknown flag is off")
	_check(not FeatureFlags.set_profile("nope") and FeatureFlags.profile() == "m1", "unknown profile refused")
	_check(not FeatureFlags.valid({"schema": "feature_flags@1", "profile": "x", "profiles": {"m1": {}}}), "missing default profile refused")
	_check(not FeatureFlags.valid({"schema": "feature_flags@1", "profile": "m1", "profiles": {"m1": {"a": 1}}}), "non-boolean flag refused")
	_check(FeatureFlags.valid(JSON.parse_string(FileAccess.get_file_as_string(FeatureFlags.PATH))), "shipped file valid")

	# M1 arena: no debug readout, K and F6 do nothing.
	var arena := (load("res://scenes/arena/arena_grey.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	for i in 5: await process_frame
	var overlay := arena.get_node_or_null("CombatDebugOverlay") as CanvasLayer
	_check(overlay != null and not overlay.visible, "m1: debug readout hidden")
	var panel := arena.get_node_or_null("MenuLayer/SkillTreePanel") as Control
	_check(panel != null and not panel.visible, "m1: skill tree panel exists but hidden")
	await _press_action(&"skills")
	_check(panel != null and not panel.visible, "m1: K does not open other classes' trees")
	var binder: Node = arena.get("player").get_node_or_null("ClassResource")
	var before := String(binder.get("resource_id")) if binder != null else ""
	await _press_key(KEY_F6)
	_check(binder != null and String(binder.get("resource_id")) == before, "m1: F6 does not switch class resource")
	arena.queue_free()
	await process_frame

	# Dev profile turns them back on (code kept, not deleted).
	_check(FeatureFlags.set_profile("dev"), "dev profile")
	arena = (load("res://scenes/arena/arena_grey.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	for i in 5: await process_frame
	overlay = arena.get_node_or_null("CombatDebugOverlay") as CanvasLayer
	_check(overlay != null and overlay.visible, "dev: debug readout shown")
	panel = arena.get_node_or_null("MenuLayer/SkillTreePanel") as Control
	await _press_action(&"skills")
	_check(panel != null and panel.visible, "dev: K opens the skill tree")
	binder = arena.get("player").get_node_or_null("ClassResource")
	before = String(binder.get("resource_id")) if binder != null else ""
	await _press_key(KEY_F6)
	_check(binder != null and String(binder.get("resource_id")) != before, "dev: F6 switches class resource")
	FeatureFlags.set_override(&"combat_debug_overlay", false)
	_check(not FeatureFlags.enabled(&"combat_debug_overlay"), "override wins over profile")
	FeatureFlags.reset()
	_check(FeatureFlags.profile() == "m1" and not FeatureFlags.enabled(&"skill_tree_preview"), "reset back to the file")
	arena.queue_free()
	await process_frame
	print("Feature flag tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _press_action(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	root.push_input(ev)
	await process_frame
	ev = InputEventAction.new()
	ev.action = action
	ev.pressed = false
	root.push_input(ev)
	await process_frame

func _press_key(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	root.push_input(ev)
	await process_frame
