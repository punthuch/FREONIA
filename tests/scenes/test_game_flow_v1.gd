## WP-V.1: the showcase flow goes menu -> intro -> village -> camp -> field -> boss -> ending -> credits
## -> menu; each step loads its scene; the camp moves on when its exit flag is set; F9 skips; bad steps
## and bad flow files are refused; the menu's language button switches ไทย / English.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var flow := root.get_node("SceneFlow")
	flow.fade_sec = 0.0
	var order := ["menu", "intro", "village", "camp", "field", "boss", "ending", "credits"]
	_check(flow.steps.map(func(r: Dictionary) -> String: return r.id) == order, "showcase order")
	_check(flow.next_id(&"credits") == &"menu" and flow.next_id(&"nope") == &"", "credits loop back to the menu")
	_check(not await flow.go_to(&"nope"), "unknown step refused")
	_check(not flow.load_flow("res://data/defs/flow/missing.json") and flow.steps.size() == 8, "bad flow file refused, old one kept")

	# Menu: buttons, language switch.
	_check(await flow.go_to(&"menu") and flow.current == &"menu", "menu")
	await process_frame
	var menu := current_scene
	_check(menu != null and menu.scene_file_path == "res://scenes/flow/main_menu.tscn", "menu scene")
	for b in ["Start", "Language", "Settings", "Quit"]:
		_check(menu.find_child(b, true, false) is Button, "menu button " + b)
	var before := TranslationServer.get_locale().substr(0, 2)
	(menu.find_child("Language", true, false) as Button).pressed.emit()
	var after := TranslationServer.get_locale().substr(0, 2)
	_check(before != after and after in ["th", "en"], "language switches %s -> %s" % [before, after])
	(menu.find_child("Language", true, false) as Button).pressed.emit()
	_check(TranslationServer.get_locale().substr(0, 2) == before, "and back")

	# Start walks the stand-ins with Continue.
	(menu.find_child("Start", true, false) as Button).pressed.emit()
	await _settle()
	_check(flow.current == &"intro" and current_scene.scene_file_path == "res://scenes/flow/stand_in.tscn", "start -> intro")
	_check((current_scene.find_child("Title", true, false) as Label).text == tr("FLOW_INTRO"), "stand-in shows its title")
	(current_scene.find_child("Continue", true, false) as Button).pressed.emit()
	await _settle()
	_check(flow.current == &"village", "continue -> village")
	(current_scene.find_child("Continue", true, false) as Button).pressed.emit()
	await _settle()
	_check(flow.current == &"camp" and current_scene.scene_file_path == "res://scenes/arena/arena_grey.tscn", "village -> camp (arena)")

	# Camp ends when the lesson's flag is set; another flag does nothing.
	var bus := root.get_node("CombatBus")
	bus.quest_flag_set.emit(&"teased_teacher", true)
	await _settle()
	_check(flow.current == &"camp", "other flags keep the camp")
	bus.quest_flag_set.emit(&"learned_basic_muay", true)
	await _settle()
	_check(flow.current == &"field", "lesson learned -> field")

	# F9 skips through the rest and loops to the menu.
	for want in ["boss", "ending", "credits", "menu"]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_F9
		ev.pressed = true
		root.push_input(ev)
		await _settle()
		_check(flow.current == StringName(want), "F9 -> " + want)
	_check(current_scene.scene_file_path == "res://scenes/flow/main_menu.tscn", "back at the menu")

	# Every step's scene exists and loads.
	for row in flow.steps:
		_check(ResourceLoader.exists(row.scene) and load(row.scene) is PackedScene, "scene for " + row.id)
	print("Game flow tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _settle() -> void:
	for i in 6:
		await process_frame
