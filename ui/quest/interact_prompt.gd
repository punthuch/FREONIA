## WP-3.5: floating "[E] Talk to ครูมวย" prompt. The scene's interact area calls show_for()
## when an NPC is in range and hide_prompt() when it leaves; the key comes from the InputMap.
class_name InteractPrompt
extends Label

var target: StringName = &""

func _init() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # text is built from tr() below
	hide()

func show_for(npc_id: StringName, name_key: String) -> void:
	target = npc_id
	text = tr("UI_INTERACT_TALK").format({"key": key_text(), "name": tr(name_key)})
	show()

func hide_prompt() -> void:
	target = &""
	hide()

## The first keyboard key bound to `interact` (e.g. "E"), or "?" when unbound.
static func key_text(action: StringName = &"interact") -> String:
	if not InputMap.has_action(action): return "?"
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: Key = event.physical_keycode if event.keycode == KEY_NONE else event.keycode
			return OS.get_keycode_string(code)
	return "?"
