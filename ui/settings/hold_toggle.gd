## WP-3.11 accessibility: "toggle instead of hold" for guard / sprint / wai_khru (docs/09).
## Scene code asks is_active(action) instead of Input.is_action_pressed(action); in toggle mode
## each fresh press flips the state. Pure logic so it is testable without real input.
class_name HoldToggle
extends RefCounted

var _toggle := {}    # action -> bool (true = toggle mode)
var _state := {}     # action -> bool (latched state in toggle mode)

func set_mode(action: StringName, toggle: bool) -> void:
	_toggle[action] = toggle
	_state[action] = false

func is_toggle(action: StringName) -> bool:
	return _toggle.get(action, false)

## Feed this once per frame per action with the raw input. Returns whether the action is active.
func update(action: StringName, pressed: bool, just_pressed: bool) -> bool:
	if not is_toggle(action): return pressed
	if just_pressed: _state[action] = not _state.get(action, false)
	return _state.get(action, false)

## Drops a latched toggle (e.g. guard broken, ritual cancelled, menu opened).
func release(action: StringName) -> void:
	_state[action] = false

## Convenience for scene code: reads Godot Input for the action.
func poll(action: StringName) -> bool:
	if not InputMap.has_action(action): return false
	return update(action, Input.is_action_pressed(action), Input.is_action_just_pressed(action))
