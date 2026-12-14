## Headless WP-4.2 preview panel: loads the four P4 trees, starts hidden, and its unlock marks
## follow SkillTree.check for the preview state.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	var panel: Node = arena.get_node_or_null("MenuLayer/SkillTreePanel")
	if panel == null:
		_fail("SkillTreePanel missing")
		_finish(arena)
		return
	if panel.visible:
		_fail("panel should start hidden")
	var trees: Dictionary = panel.get("trees")
	for id in [&"tree_hunter", &"tree_sorcerer", &"tree_sage", &"tree_artisan"]:
		if not trees.has(id):
			_fail("tree %s not loaded" % id)
	if not bool(panel.call("show_tree", &"tree_hunter")):
		_fail("show_tree failed")
	panel.call("set_preview", 0, 1, 0)
	var low: Array = panel.call("unlocked_now")
	if not low.has(&"hunter_aimed_shot") or low.has(&"hunter_tracked_weak_point"):
		_fail("T1 preview wrong: %s" % [low])
	panel.call("set_preview", 1, 5, 10)
	var more: Array = panel.call("unlocked_now")
	if not more.has(&"hunter_tracked_weak_point"):
		_fail("T2 preview did not unlock tracked weak point: %s" % [more])
	var label: Label = panel.find_child("hunter_tracked_weak_point", true, false) as Label
	if label == null or label.modulate != Color.WHITE:
		_fail("unlocked node not shown as unlocked")
	_finish(arena)


func _finish(arena: Node) -> void:
	arena.queue_free()
	await process_frame
	if _failed:
		print("WP-4.2 panel tests FAILED")
		quit(1)
		return
	print("WP-4.2 panel tests passed")
	quit(0)


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-4.2: " + msg)
	print("FAIL: ", msg)
