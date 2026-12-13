## SYS_INPUT router (WP-2.1): pad chords, stick aim/cam vectors, combat vs noncombat routing.
## Combat → combat_request signal immediately (FSM owns cancel/buffer). Noncombat → InputBuffer 0.20s.
## Mouse ground raycast aim is WP-2.2. Hold-vs-tap (guard/zoom/sprint share) deferred. Remap persistence WP-3.11.
class_name InputRouter
extends Node

const InputBufferScript := preload("res://game/input/input_buffer.gd")

const LT_AXIS := JOY_AXIS_TRIGGER_LEFT
const RT_AXIS := JOY_AXIS_TRIGGER_RIGHT
const TRIGGER_THRESHOLD := 0.5
const STICK_DEADZONE := 0.2

## Immediate combat intents for ActionStateMachine / scene consumers (no scene-side buffer).
signal combat_request(action_id: StringName)
## Signed stick aim when LB is not held (mouse raycast later).
signal aim_vector(vector: Vector2)
## Right-stick camera when LB is held (docs/09 cam_rotate pad chord).
signal cam_rotate_vector(vector: Vector2)

const COMBAT_ACTION_IDS: Array[StringName] = [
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
]

## Discrete noncombat presses that use the 0.20s scene buffer only.
const NONCOMBAT_BUFFER_IDS: Array[StringName] = [
	&"interact",
	&"menu",
	&"inventory",
	&"skills",
	&"journal",
	&"map",
]

## Face buttons used with LT for skill_1..4 (docs/09).
const _LT_FACE_SKILLS: Array = [
	[JOY_BUTTON_X, &"skill_1"],
	[JOY_BUTTON_Y, &"skill_2"],
	[JOY_BUTTON_A, &"skill_3"],
	[JOY_BUTTON_B, &"skill_4"],
]

var buffer: Node = null

## Test seams (null = read hardware / InputMap).
var test_lb_held: Variant = null
var test_stick: Variant = null

var _prev_face_down: Dictionary = {}
var _prev_rt_held: bool = false


func _ready() -> void:
	if buffer == null:
		buffer = InputBufferScript.new()
		buffer.name = "InputBuffer"
		add_child(buffer)


func _physics_process(_delta: float) -> void:
	_emit_stick_vectors()
	_poll_pad_chords_and_actions()


## Pure chord map for tests: LT+face → skill, LT+RT → class_burst.
static func resolve_lt_chord(lt_held: bool, face_button: int, rt_held: bool) -> StringName:
	if not lt_held:
		return &""
	if rt_held:
		return &"class_burst"
	match face_button:
		JOY_BUTTON_X:
			return &"skill_1"
		JOY_BUTTON_Y:
			return &"skill_2"
		JOY_BUTTON_A:
			return &"skill_3"
		JOY_BUTTON_B:
			return &"skill_4"
		_:
			return &""


func get_aim_vector() -> Vector2:
	if _lb_held():
		return Vector2.ZERO
	return _read_right_stick()


func get_cam_rotate_vector() -> Vector2:
	if not _lb_held():
		return Vector2.ZERO
	return _read_right_stick()


func is_combat_action(action_id: StringName) -> bool:
	return COMBAT_ACTION_IDS.has(action_id)


func is_noncombat_buffer_action(action_id: StringName) -> bool:
	return NONCOMBAT_BUFFER_IDS.has(action_id)


## Route a resolved action ID (combat immediate / noncombat buffer). Ignores unknown IDs.
func route_action(action_id: StringName) -> void:
	if action_id == &"":
		return
	if is_combat_action(action_id):
		combat_request.emit(action_id)
		return
	if is_noncombat_buffer_action(action_id) and buffer != null:
		buffer.call("push", action_id)


func _emit_stick_vectors() -> void:
	var aim := get_aim_vector()
	var cam := get_cam_rotate_vector()
	aim_vector.emit(aim)
	cam_rotate_vector.emit(cam)


func _poll_pad_chords_and_actions() -> void:
	var lt_held := _lt_held()
	var rt_held := _rt_held()

	# LT + RT edge → class_burst (suppress atk_d from RT while LT held).
	if lt_held and rt_held and not _prev_rt_held:
		route_action(&"class_burst")
	elif lt_held:
		for pair in _LT_FACE_SKILLS:
			var button: int = pair[0]
			var skill_id: StringName = pair[1]
			if _joy_button_just_pressed(button):
				route_action(skill_id)

	_prev_rt_held = rt_held
	_snapshot_face_buttons()

	# Keyboard / non-chorded pad actions (suppress face/RT base actions while LT held).
	_poll_action_if(&"atk_a", lt_held and _any_joy_button(JOY_BUTTON_X))
	_poll_action_if(&"atk_b", lt_held and _any_joy_button(JOY_BUTTON_Y))
	_poll_action_if(&"atk_c", false)
	_poll_action_if(&"atk_d", lt_held and rt_held)
	_poll_action_if(&"dodge", lt_held and _any_joy_button(JOY_BUTTON_A))
	_poll_action_if(&"guard", false)
	_poll_action_if(&"skill_1", false)
	_poll_action_if(&"skill_2", false)
	_poll_action_if(&"skill_3", false)
	_poll_action_if(&"skill_4", false)
	_poll_action_if(&"class_burst", false)
	_poll_action_if(&"lock_on", false)
	_poll_action_if(&"wai_khru", false)
	_poll_action_if(&"interact", lt_held and _any_joy_button(JOY_BUTTON_B))
	_poll_action_if(&"menu", false)
	_poll_action_if(&"inventory", false)
	_poll_action_if(&"skills", false)
	_poll_action_if(&"journal", false)
	_poll_action_if(&"map", false)


func _poll_action_if(action_id: StringName, suppress: bool) -> void:
	if suppress:
		return
	if not InputMap.has_action(action_id):
		return
	if Input.is_action_just_pressed(action_id):
		route_action(action_id)


func _read_right_stick() -> Vector2:
	if test_stick is Vector2:
		var forced: Vector2 = test_stick
		if forced.length() < STICK_DEADZONE:
			return Vector2.ZERO
		if forced.length() > 1.0:
			return forced.normalized()
		return forced
	var raw := Vector2(_read_signed_axis(&"aim_x"), _read_signed_axis(&"aim_y"))
	if raw.length() < STICK_DEADZONE:
		return Vector2.ZERO
	if raw.length() > 1.0:
		return raw.normalized()
	return raw


## Signed axis from aim_x / aim_y InputMap joy events (remap-safe).
func _read_signed_axis(action: StringName) -> float:
	if not InputMap.has_action(action):
		return 0.0
	var positive := 0.0
	var negative := 0.0
	for event in InputMap.action_get_events(action):
		if not (event is InputEventJoypadMotion):
			continue
		var motion := event as InputEventJoypadMotion
		var devices: Array = Input.get_connected_joypads()
		if devices.is_empty():
			devices = [motion.device if motion.device >= 0 else 0]
		for device_variant in devices:
			var device := int(device_variant)
			if motion.device >= 0 and device != motion.device:
				continue
			var strength := Input.get_joy_axis(device, motion.axis)
			if motion.axis_value > 0.0 and strength > 0.0:
				positive = maxf(positive, strength)
			elif motion.axis_value < 0.0 and strength < 0.0:
				negative = maxf(negative, absf(strength))
	return positive - negative


func _lt_held() -> bool:
	return _any_trigger(LT_AXIS)


func _rt_held() -> bool:
	return _any_trigger(RT_AXIS)


func _lb_held() -> bool:
	if test_lb_held != null:
		return bool(test_lb_held)
	# LB is bound to guard in docs/09; hold-vs-tap semantics deferred.
	# Keyboard Shift alone must not steal stick into camera mode.
	return _any_joy_button(JOY_BUTTON_LEFT_SHOULDER)


func _any_trigger(axis: int) -> bool:
	var devices: Array = Input.get_connected_joypads()
	if devices.is_empty():
		return Input.get_joy_axis(0, axis) >= TRIGGER_THRESHOLD
	for device_variant in devices:
		if Input.get_joy_axis(int(device_variant), axis) >= TRIGGER_THRESHOLD:
			return true
	return false


func _any_joy_button(button: int) -> bool:
	var devices: Array = Input.get_connected_joypads()
	if devices.is_empty():
		return Input.is_joy_button_pressed(0, button)
	for device_variant in devices:
		if Input.is_joy_button_pressed(int(device_variant), button):
			return true
	return false


func _joy_button_just_pressed(button: int) -> bool:
	var down := _any_joy_button(button)
	var was: bool = bool(_prev_face_down.get(button, false))
	return down and not was


func _snapshot_face_buttons() -> void:
	for pair in _LT_FACE_SKILLS:
		var button: int = pair[0]
		_prev_face_down[button] = _any_joy_button(button)
