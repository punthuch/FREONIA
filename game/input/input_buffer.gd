## Scene-side noncombat input buffer (docs/09 draft window).
## Combat requests are NOT buffered here — InputRouter forwards them immediately to the FSM consumer.
## Cancel windows remain WP-2.4 ActionStateMachine (core).
class_name InputBuffer
extends Node

const RULES_PATH := "res://data/defs/rules/input_rules.json"
const DEFAULT_WINDOW_SEC := 0.20

signal buffered(action_id: StringName)
signal cleared()

## Loaded from data/defs/rules/input_rules.json (draft 0.20 in docs/09).
var buffer_window_sec: float = DEFAULT_WINDOW_SEC

var _buffered_action: StringName = &""
var _time_left: float = 0.0


func _ready() -> void:
	_load_rules()


func _physics_process(delta: float) -> void:
	if _buffered_action == &"":
		return
	_time_left -= delta
	if _time_left <= 0.0:
		clear()


## Record a noncombat press; newer presses replace the prior buffered action within the window.
func push(action_id: StringName) -> void:
	if action_id == &"":
		return
	_buffered_action = action_id
	_time_left = buffer_window_sec
	buffered.emit(action_id)


func peek() -> StringName:
	return _buffered_action


## Return and clear the buffered action (or &"" if empty).
func consume() -> StringName:
	var action := _buffered_action
	clear()
	return action


func clear() -> void:
	var had := _buffered_action != &""
	_buffered_action = &""
	_time_left = 0.0
	if had:
		cleared.emit()


func has_buffered() -> bool:
	return _buffered_action != &""


func _load_rules() -> void:
	if not FileAccess.file_exists(RULES_PATH):
		push_warning("InputBuffer: missing %s; using draft default %.2f" % [RULES_PATH, DEFAULT_WINDOW_SEC])
		buffer_window_sec = DEFAULT_WINDOW_SEC
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("InputBuffer: invalid JSON in %s" % RULES_PATH)
		buffer_window_sec = DEFAULT_WINDOW_SEC
		return
	var data: Dictionary = parsed
	buffer_window_sec = float(data.get("buffer_window_sec", DEFAULT_WINDOW_SEC))
