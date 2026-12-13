## Basic runtime remap for SYS_INPUT (WP-2.1). Persistence/settings UI is WP-3.11.
class_name InputRemap
extends RefCounted

const _ActionCatalog := preload("res://game/input/action_catalog.gd")


func replace_binding(action: StringName, event: InputEvent) -> bool:
	if not InputMap.has_action(action) or event == null:
		return false
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	return true


func add_binding(action: StringName, event: InputEvent) -> bool:
	if not InputMap.has_action(action) or event == null:
		return false
	InputMap.action_add_event(action, event)
	return true


func clear_bindings(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	InputMap.action_erase_events(action)
	return true


## Restore one action to docs/09 defaults from ActionCatalog.
func reset_action_to_defaults(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	InputMap.action_erase_events(action)
	for event in _ActionCatalog.default_events_for(action):
		InputMap.action_add_event(action, event)
	return true


## Restore every catalog action to docs/09 defaults.
func reset_all_to_defaults() -> void:
	_ActionCatalog.ensure_project_actions()
