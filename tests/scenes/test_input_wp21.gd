## Headless WP-2.1: InputMap IDs, kb/pad, aim_x/y, router chords, combat signal vs noncombat buffer, remap.
extends SceneTree

const ActionCatalog := preload("res://game/input/action_catalog.gd")
const InputBufferScript := preload("res://game/input/input_buffer.gd")
const InputRemapScript := preload("res://game/input/input_remap.gd")
const InputRouterScript := preload("res://game/input/input_router.gd")
const INPUT_RULES_PATH := "res://data/defs/rules/input_rules.json"

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _async_main()


func _async_main() -> void:
	_check_all_action_ids_present()
	_check_aim_split()
	_check_keyboard_and_pad_bindings()
	_check_input_rules_data()
	_check_lt_chord_resolve()
	await _check_input_buffer()
	await _check_router_routing()
	_check_basic_remap()
	if _failed:
		print("WP-2.1 input scene tests FAILED")
		quit(1)
		return
	print("WP-2.1 input scene tests passed")
	quit(0)


func _check_all_action_ids_present() -> void:
	var missing: Array[String] = []
	for action_id in ActionCatalog.ALL_ACTION_IDS:
		if not InputMap.has_action(action_id):
			missing.append(String(action_id))
	if not missing.is_empty():
		_fail("InputMap missing action IDs: %s" % ", ".join(missing))
	# WP-2.3 LEAD: legacy cam_rotate / cam_zoom must be split away.
	for legacy in [&"cam_rotate", &"cam_zoom"]:
		if InputMap.has_action(legacy):
			_fail("legacy action '%s' must be removed; use split cam_* actions" % String(legacy))


func _check_aim_split() -> void:
	if InputMap.has_action(&"aim"):
		_fail("legacy action 'aim' must be removed; use aim_x / aim_y")
	if not InputMap.has_action(&"aim_x") or not InputMap.has_action(&"aim_y"):
		_fail("aim_x and aim_y must both exist in InputMap")
		return
	_expect_event_matches(&"aim_x", _joy_axis(JOY_AXIS_RIGHT_X, -1.0))
	_expect_event_matches(&"aim_x", _joy_axis(JOY_AXIS_RIGHT_X, 1.0))
	_expect_event_matches(&"aim_y", _joy_axis(JOY_AXIS_RIGHT_Y, -1.0))
	_expect_event_matches(&"aim_y", _joy_axis(JOY_AXIS_RIGHT_Y, 1.0))


func _check_keyboard_and_pad_bindings() -> void:
	_expect_event_matches(&"move_up", _key(KEY_W))
	_expect_event_matches(&"move_left", _key(KEY_A))
	_expect_event_matches(&"atk_a", _key(KEY_Q))
	_expect_event_matches(&"atk_b", _key(KEY_E))
	_expect_event_matches(&"atk_c", _key(KEY_R))
	_expect_event_matches(&"atk_d", _key(KEY_F))
	_expect_event_matches(&"dodge", _key(KEY_SPACE))
	_expect_event_matches(&"guard", _key(KEY_SHIFT))
	_expect_event_matches(&"skill_1", _key(KEY_1))
	_expect_event_matches(&"click_primary", _mouse(MOUSE_BUTTON_LEFT))

	_expect_event_matches(&"dodge", _joy_button(JOY_BUTTON_A))
	_expect_event_matches(&"atk_a", _joy_button(JOY_BUTTON_X))
	_expect_event_matches(&"atk_b", _joy_button(JOY_BUTTON_Y))
	_expect_event_matches(&"atk_c", _joy_button(JOY_BUTTON_RIGHT_SHOULDER))
	_expect_event_matches(&"guard", _joy_button(JOY_BUTTON_LEFT_SHOULDER))
	_expect_event_matches(&"move_left", _joy_axis(JOY_AXIS_LEFT_X, -1.0))
	_expect_event_matches(&"move_right", _joy_axis(JOY_AXIS_LEFT_X, 1.0))

	# WP-2.3 split camera InputMap (LEAD REQUEST CHANGES PR #17).
	_expect_event_matches(&"cam_rotate_left", _key(KEY_Z))
	_expect_event_matches(&"cam_rotate_left", _joy_button(JOY_BUTTON_DPAD_LEFT))
	_expect_event_matches(&"cam_rotate_right", _key(KEY_C))
	_expect_event_matches(&"cam_rotate_right", _joy_button(JOY_BUTTON_DPAD_RIGHT))
	_expect_event_matches(&"cam_rotate_drag", _mouse(MOUSE_BUTTON_RIGHT))
	_expect_event_matches(&"cam_reset_north", _key(KEY_HOME))
	_expect_event_matches(&"cam_zoom_in", _mouse(MOUSE_BUTTON_WHEEL_UP))
	_expect_event_matches(&"cam_zoom_in", _joy_button(JOY_BUTTON_DPAD_UP))
	_expect_event_matches(&"cam_zoom_out", _mouse(MOUSE_BUTTON_WHEEL_DOWN))
	_expect_event_matches(&"cam_zoom_out", _joy_button(JOY_BUTTON_DPAD_DOWN))


func _check_input_rules_data() -> void:
	if not FileAccess.file_exists(INPUT_RULES_PATH):
		_fail("missing %s" % INPUT_RULES_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INPUT_RULES_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("input_rules.json is not an object")
		return
	var data: Dictionary = parsed
	if str(data.get("schema", "")) != "input_rules@1":
		_fail("input_rules schema must be input_rules@1")
		return
	var window_sec := float(data.get("buffer_window_sec", -1.0))
	if not is_equal_approx(window_sec, 0.20):
		_fail("buffer_window_sec expected draft 0.20 from docs/09, got %s" % str(window_sec))


func _check_lt_chord_resolve() -> void:
	if InputRouterScript.resolve_lt_chord(false, JOY_BUTTON_X, false) != &"":
		_fail("no chord without LT")
	if InputRouterScript.resolve_lt_chord(true, JOY_BUTTON_X, false) != &"skill_1":
		_fail("LT+X should be skill_1")
	if InputRouterScript.resolve_lt_chord(true, JOY_BUTTON_Y, false) != &"skill_2":
		_fail("LT+Y should be skill_2")
	if InputRouterScript.resolve_lt_chord(true, JOY_BUTTON_A, false) != &"skill_3":
		_fail("LT+A should be skill_3")
	if InputRouterScript.resolve_lt_chord(true, JOY_BUTTON_B, false) != &"skill_4":
		_fail("LT+B should be skill_4")
	if InputRouterScript.resolve_lt_chord(true, JOY_BUTTON_X, true) != &"class_burst":
		_fail("LT+RT should be class_burst")
	if InputRouterScript.resolve_lt_chord(false, JOY_BUTTON_X, true) != &"":
		_fail("RT without LT is not class_burst chord")


func _check_input_buffer() -> void:
	var buffer: Node = InputBufferScript.new()
	root.add_child(buffer)
	await process_frame

	if not is_equal_approx(float(buffer.get("buffer_window_sec")), 0.20):
		_fail("InputBuffer window should load 0.20 from data")
		buffer.queue_free()
		return

	buffer.call("push", &"interact")
	if buffer.call("peek") != &"interact":
		_fail("buffer peek expected interact")
		buffer.queue_free()
		return

	for _i in 6:
		await physics_frame
	if buffer.call("peek") != &"interact":
		_fail("buffer expired too early before 0.20s")
		buffer.queue_free()
		return

	buffer.call("push", &"menu")
	if buffer.call("peek") != &"menu":
		_fail("buffer should keep latest action")
		buffer.queue_free()
		return

	var consumed: StringName = buffer.call("consume")
	if consumed != &"menu" or buffer.call("peek") != &"":
		_fail("consume should return menu and clear")
		buffer.queue_free()
		return

	buffer.call("push", &"inventory")
	for _j in 20:
		await physics_frame
	if buffer.call("peek") != &"":
		_fail("buffer should clear after window expires")
		buffer.queue_free()
		return

	buffer.queue_free()
	await process_frame


func _check_router_routing() -> void:
	var router: Node = InputRouterScript.new()
	root.add_child(router)
	await process_frame

	var combat_got: Array[StringName] = []
	router.combat_request.connect(func(action_id: StringName) -> void:
		combat_got.append(action_id)
	)

	router.call("route_action", &"atk_a")
	if combat_got.size() != 1 or combat_got[0] != &"atk_a":
		_fail("combat_request should fire immediately for atk_a")
		router.queue_free()
		return
	var buf: Node = router.get("buffer")
	if buf != null and buf.call("peek") != &"":
		_fail("combat must not enter noncombat InputBuffer")
		router.queue_free()
		return

	combat_got.clear()
	router.call("route_action", &"interact")
	if not combat_got.is_empty():
		_fail("interact must not emit combat_request")
		router.queue_free()
		return
	if buf == null or buf.call("peek") != &"interact":
		_fail("interact should land in noncombat buffer")
		router.queue_free()
		return

	# Stick aim vs LB+stick camera (test seams; mouse raycast is WP-2.2).
	router.set("test_stick", Vector2(0.8, 0.0))
	router.set("test_lb_held", false)
	var aim: Vector2 = router.call("get_aim_vector")
	var cam: Vector2 = router.call("get_cam_rotate_vector")
	if not aim.is_equal_approx(Vector2(0.8, 0.0)) or not cam.is_equal_approx(Vector2.ZERO):
		_fail("without LB, stick should be aim only")
		router.queue_free()
		return

	router.set("test_lb_held", true)
	aim = router.call("get_aim_vector")
	cam = router.call("get_cam_rotate_vector")
	if not aim.is_equal_approx(Vector2.ZERO) or not cam.is_equal_approx(Vector2(0.8, 0.0)):
		_fail("with LB, stick should be cam_rotate only")
		router.queue_free()
		return

	# Chord helpers route to combat_request (no double buffer).
	combat_got.clear()
	var chord: StringName = InputRouterScript.resolve_lt_chord(true, JOY_BUTTON_X, false)
	router.call("route_action", chord)
	if combat_got.size() != 1 or combat_got[0] != &"skill_1":
		_fail("LT+face skill should forward via combat_request")
		router.queue_free()
		return

	router.queue_free()
	await process_frame


func _check_basic_remap() -> void:
	var remap = InputRemapScript.new()
	var original_count := InputMap.action_get_events(&"interact").size()
	if original_count < 1:
		_fail("interact should have at least one default binding")
		return

	var new_key := _key(KEY_H)
	if not bool(remap.call("replace_binding", &"interact", new_key)):
		_fail("replace_binding returned false")
		return
	if not InputMap.event_is_action(new_key, &"interact", true):
		_fail("remap did not bind KEY_H to interact")
		return
	if InputMap.event_is_action(_key(KEY_G), &"interact", true):
		_fail("replace_binding should erase prior events")
		return

	if not bool(remap.call("reset_action_to_defaults", &"interact")):
		_fail("reset_action_to_defaults returned false")
		return
	if not InputMap.event_is_action(_key(KEY_G), &"interact", true):
		_fail("reset should restore docs/09 default KEY_G for interact")
		return


func _expect_event_matches(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		_fail("missing action %s" % String(action))
		return
	if not InputMap.event_is_action(event, action, true):
		_fail("event does not match action %s" % String(action))


func _key(physical_keycode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode as Key
	ev.pressed = true
	return ev


func _mouse(button_index: int) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index as MouseButton
	ev.pressed = true
	return ev


func _joy_button(button_index: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button_index as JoyButton
	ev.pressed = true
	return ev


func _joy_axis(axis: int, axis_value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis as JoyAxis
	ev.axis_value = axis_value
	return ev


func _fail(message: String) -> void:
	_failed = true
	push_error("test_input_wp21: " + message)
	print("WP-2.1 input FAIL: ", message)
