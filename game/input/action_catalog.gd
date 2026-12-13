## Stable action IDs and docs/09 default bindings (SYS_INPUT / WP-2.1).
## Gameplay must reference these IDs — never raw keys/buttons.
class_name ActionCatalog
extends Object

## Every PC action ID from docs/09-player-controls.md (mobile-only IDs excluded).
const ALL_ACTION_IDS: Array[StringName] = [
	&"click_primary",
	&"move_up",
	&"move_down",
	&"move_left",
	&"move_right",
	&"aim_x",
	&"aim_y",
	&"atk_a",
	&"atk_b",
	&"atk_c",
	&"atk_d",
	&"dodge",
	&"guard",
	&"skill_1",
	&"skill_2",
	&"skill_3",
	&"skill_4",
	&"class_burst",
	&"lock_on",
	&"wai_khru",
	&"interact",
	&"sprint",
	&"cam_rotate_left",
	&"cam_rotate_right",
	&"cam_rotate_drag",
	&"cam_reset_north",
	&"cam_zoom_in",
	&"cam_zoom_out",
	&"menu",
	&"inventory",
	&"skills",
	&"journal",
	&"map",
]


## Build default InputEvent list for one action (keyboard/mouse + 1:1 pad where defined).
## Pad chords (LT+face, LT+RT, LB+stick) are resolved by InputRouter — not as native InputMap events.
static func default_events_for(action_id: StringName) -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	match action_id:
		&"click_primary":
			events.append(_mouse(MOUSE_BUTTON_LEFT))
		&"move_up":
			events.append(_key(KEY_W))
			events.append(_joy_axis(JOY_AXIS_LEFT_Y, -1.0))
		&"move_down":
			events.append(_key(KEY_S))
			events.append(_joy_axis(JOY_AXIS_LEFT_Y, 1.0))
		&"move_left":
			events.append(_key(KEY_A))
			events.append(_joy_axis(JOY_AXIS_LEFT_X, -1.0))
		&"move_right":
			events.append(_key(KEY_D))
			events.append(_joy_axis(JOY_AXIS_LEFT_X, 1.0))
		&"aim_x":
			# Stick aim X; mouse ground aim is WP-2.2 raycast (not InputMap).
			events.append(_joy_axis(JOY_AXIS_RIGHT_X, -1.0))
			events.append(_joy_axis(JOY_AXIS_RIGHT_X, 1.0))
		&"aim_y":
			events.append(_joy_axis(JOY_AXIS_RIGHT_Y, -1.0))
			events.append(_joy_axis(JOY_AXIS_RIGHT_Y, 1.0))
		&"atk_a":
			events.append(_key(KEY_Q))
			events.append(_joy_button(JOY_BUTTON_X))
		&"atk_b":
			events.append(_key(KEY_E))
			events.append(_joy_button(JOY_BUTTON_Y))
		&"atk_c":
			events.append(_key(KEY_R))
			events.append(_joy_button(JOY_BUTTON_RIGHT_SHOULDER))
		&"atk_d":
			events.append(_key(KEY_F))
			events.append(_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
		&"dodge":
			events.append(_key(KEY_SPACE))
			events.append(_joy_button(JOY_BUTTON_A))
		&"guard":
			events.append(_key(KEY_SHIFT))
			events.append(_joy_button(JOY_BUTTON_LEFT_SHOULDER))
		&"skill_1":
			events.append(_key(KEY_1))
		&"skill_2":
			events.append(_key(KEY_2))
		&"skill_3":
			events.append(_key(KEY_3))
		&"skill_4":
			events.append(_key(KEY_4))
		&"class_burst":
			events.append(_key(KEY_T))
		&"lock_on":
			events.append(_key(KEY_TAB))
			events.append(_joy_button(JOY_BUTTON_RIGHT_STICK))
		&"wai_khru":
			events.append(_key(KEY_V))
			events.append(_joy_button(JOY_BUTTON_LEFT_STICK))
		&"interact":
			events.append(_key(KEY_G))
			events.append(_joy_button(JOY_BUTTON_B))
		&"sprint":
			events.append(_key(KEY_CTRL))
			events.append(_joy_button(JOY_BUTTON_LEFT_STICK))
		&"cam_rotate_left":
			events.append(_key(KEY_Z))
			events.append(_joy_button(JOY_BUTTON_DPAD_LEFT))
		&"cam_rotate_right":
			events.append(_key(KEY_C))
			events.append(_joy_button(JOY_BUTTON_DPAD_RIGHT))
		&"cam_rotate_drag":
			# RMB held; mouse motion is read raw while this action is pressed.
			events.append(_mouse(MOUSE_BUTTON_RIGHT))
		&"cam_reset_north":
			# Keyboard Home. Joypad D-pad ↓ hold→reset is handled in camera (tap = cam_zoom_out).
			events.append(_key(KEY_HOME))
		&"cam_zoom_in":
			events.append(_mouse(MOUSE_BUTTON_WHEEL_UP))
			events.append(_joy_button(JOY_BUTTON_DPAD_UP))
		&"cam_zoom_out":
			# Wheel down + D-pad ↓ tap. Hold D-pad ↓ → reset north (camera, avoids InputMap clash).
			events.append(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
			events.append(_joy_button(JOY_BUTTON_DPAD_DOWN))
		&"menu":
			events.append(_key(KEY_ESCAPE))
			events.append(_joy_button(JOY_BUTTON_START))
		&"inventory":
			events.append(_key(KEY_I))
			events.append(_joy_button(JOY_BUTTON_BACK))
		&"skills":
			events.append(_key(KEY_K))
		&"journal":
			events.append(_key(KEY_J))
		&"map":
			events.append(_key(KEY_M))
		_:
			pass
	return events


## Ensure every catalog action exists and has default events (idempotent for boot/tests).
static func ensure_project_actions() -> void:
	for action_id in ALL_ACTION_IDS:
		if not InputMap.has_action(action_id):
			InputMap.add_action(action_id)
		InputMap.action_erase_events(action_id)
		for event in default_events_for(action_id):
			InputMap.action_add_event(action_id, event)


static func _key(physical_keycode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode as Key
	return ev


static func _mouse(button_index: int) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index as MouseButton
	return ev


static func _joy_button(button_index: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button_index as JoyButton
	return ev


static func _joy_axis(axis: int, axis_value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis as JoyAxis
	ev.axis_value = axis_value
	return ev
