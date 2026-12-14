## WP-V.1: the showcase flow (autoload "SceneFlow"). Steps come from data/defs/flow/m1_flow.json:
## menu -> intro -> village -> camp -> field -> boss -> ending -> credits -> menu. Changes scene behind a
## fade to black; a step may move on by itself when its exit_flag quest flag is set (CombatBus).
## F9 skips to the next step (developer and judge skip; V.18 builds judge mode on it).
## WP-V.5: state carries between steps and checkpoints through nodes in the "checkpoint" group
## (checkpoint_key() -> String, checkpoint_save() -> Dictionary, checkpoint_load(Dictionary) -> bool).
## Entering a step with "checkpoint": true records the carried state; when the player falls, a retry
## panel offers Retry (back to the last checkpoint with that state, quick fade) or the menu.
## C-04: the last checkpoint is also written to a save file (save_now: on checkpoint entry, on level
## up, on window close), so the title menu can Continue. Values are stored with var_to_str (ints stay
## ints) and written to a temp file first, then renamed over the old save, so a crash mid-write never
## leaves a broken save. The player's growth and clothes are refreshed into the save on every save_now.
extends Node

signal step_changed(step_id: StringName)
signal retry_offered

const FLOW_PATH := "res://data/defs/flow/m1_flow.json"
const SAVE_SCHEMA := "m1_save@1"
## State that is always current in the save, not only as it was at the checkpoint (C-04 growth,
## C-06 owned and worn clothes).
const LIVE_SAVE_KEYS := ["growth", "player_equipment"]

var steps: Array = []          # step rows in order
var current: StringName = &""
var fade_sec := 0.4
var retry_fade_sec := 0.25
var retry_delay_sec := 1.2
var busy := false
var carry := {}                     # checkpoint_key -> state, handed from step to step
var checkpoint_step: StringName = &""
var checkpoint_state := {}
var retry_panel: Control
var _fade: ColorRect
var _layer: CanvasLayer
var _retry_timer: SceneTreeTimer
var save_path := "user://m1_save.txt"
var save_enabled := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		save_path = "user://m1_save_headless.txt"     # test runs never touch the player's save
	load_flow(FLOW_PATH)
	_layer = CanvasLayer.new()
	_layer.name = "FadeLayer"
	_layer.layer = 120
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)
	_build_retry_panel()
	var bus := get_node_or_null("/root/CombatBus")
	if bus != null and bus.has_signal("quest_flag_set"):
		bus.quest_flag_set.connect(_on_flag)
	if bus != null and bus.has_signal("actor_died"):
		bus.actor_died.connect(_on_actor_died)


## Loads (or reloads) the step list. False when the file is not a valid flow@1.
func load_flow(path: String) -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not data is Dictionary or data.get("schema") != "flow@1" or not data.get("steps") is Array:
		return false
	var ids := {}
	for row in data.steps:
		if not row is Dictionary or not row.get("id") is String or not row.get("scene") is String or ids.has(row.id):
			return false
		ids[row.id] = true
	steps = data.steps
	fade_sec = float(data.get("fade_sec", 0.4))
	retry_fade_sec = float(data.get("retry_fade_sec", 0.25))
	retry_delay_sec = float(data.get("retry_delay_sec", 1.2))
	return true


func step(id: StringName) -> Dictionary:
	for row in steps:
		if row.id == String(id):
			return row
	return {}


func index_of(id: StringName) -> int:
	for i in steps.size():
		if steps[i].id == String(id):
			return i
	return -1


## Next step id after `id` (after the last step: the first, i.e. back to the menu).
func next_id(id: StringName) -> StringName:
	var i := index_of(id)
	return StringName(steps[(i + 1) % steps.size()].id) if i >= 0 and not steps.is_empty() else &""


## Fades out, changes to the step's scene, fades in. False for an unknown step or while changing.
## The leaving scene's carried state goes to the next one; a checkpoint step records it on entry.
func go_to(id: StringName) -> bool:
	return await _change(id, fade_sec, false)


## Back to the last checkpoint (or the current step if none) with the state it had on entry.
func retry() -> bool:
	var to := checkpoint_step if checkpoint_step != &"" else current
	if to == &"":
		return false
	return await _change(to, retry_fade_sec, true)


func _change(id: StringName, fade: float, restoring: bool) -> bool:
	var row := step(id)
	if row.is_empty() or busy or not ResourceLoader.exists(row.scene):
		return false
	busy = true
	_hide_retry()
	await _fade_to(1.0, fade)
	if restoring:
		carry = checkpoint_state.duplicate(true)
	else:
		_collect_carry()
	var packed := load(row.scene) as PackedScene
	current = id
	get_tree().paused = false
	get_tree().change_scene_to_packed(packed)
	await get_tree().process_frame
	await get_tree().process_frame
	_apply_carry()
	_collect_carry()     # the scene's own starting state counts too (first visit: its defaults)
	if row.get("checkpoint", false) and not restoring:
		checkpoint_step = id
		checkpoint_state = carry.duplicate(true)
		save_now()
	if row.id == "menu":
		carry = {}
		checkpoint_step = &""
		checkpoint_state = {}
	step_changed.emit(id)
	await _fade_to(0.0, fade)
	busy = false
	return true


func _providers() -> Array:
	return get_tree().get_nodes_in_group(&"checkpoint").filter(
		func(n: Node) -> bool: return n.has_method("checkpoint_key") and n.has_method("checkpoint_save") and n.has_method("checkpoint_load"))


func _collect_carry() -> void:
	for n in _providers():
		var key := String(n.checkpoint_key())
		var state: Variant = n.checkpoint_save()
		if key != "" and state is Dictionary:
			carry[key] = state


func _apply_carry() -> void:
	for n in _providers():
		var key := String(n.checkpoint_key())
		if carry.has(key) and not n.checkpoint_load(carry[key]):
			push_warning("SceneFlow: %s refused its carried state" % key)


## Writes the last checkpoint (with the player's current growth) to the save file. False when
## there is no checkpoint yet, saving is off, or the write failed (the old save is kept).
func save_now() -> bool:
	if not save_enabled or checkpoint_step == &"":
		return false
	var state := checkpoint_state.duplicate(true)
	for n in _providers():
		var key := String(n.checkpoint_key())
		if key in LIVE_SAVE_KEYS:
			var g: Variant = n.checkpoint_save()
			if g is Dictionary and not g.is_empty():
				state[key] = g
				checkpoint_state[key] = g.duplicate(true)
	var text := var_to_str({"schema": SAVE_SCHEMA, "step": String(checkpoint_step), "carry": state})
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(save_path)) != OK:
		return false
	return true


## The saved game ({"step", "carry"}), or {} when there is none or it is unreadable / unknown.
func read_save() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var v: Variant = str_to_var(FileAccess.get_file_as_string(save_path))
	if not v is Dictionary or v.get("schema") != SAVE_SCHEMA or not v.get("step") is String \
			or not v.get("carry") is Dictionary or index_of(StringName(v.step)) < 0:
		return {}
	return v


func has_save() -> bool:
	return not read_save().is_empty()


## Title menu Continue: back to the saved checkpoint with its state.
func continue_game() -> bool:
	var save := read_save()
	if save.is_empty():
		return false
	checkpoint_step = StringName(save.step)
	checkpoint_state = save.carry
	return await _change(checkpoint_step, fade_sec, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and current != &"" and current != &"menu":
		save_now()


func next() -> bool:
	if current == &"":
		return await go_to(StringName(steps[0].id)) if not steps.is_empty() else false
	return await go_to(next_id(current))


func _fade_to(alpha: float, sec: float = fade_sec) -> void:
	if sec <= 0.0 or _fade == null:
		if _fade != null:
			_fade.color.a = alpha
		return
	var t := create_tween()
	t.tween_property(_fade, "color:a", alpha, sec)
	await t.finished


## The player fell: offer Retry / Menu after a short beat (not on the menu, not twice).
func _on_actor_died(actor_id: StringName) -> void:
	if actor_id != &"player" or current == &"" or current == &"menu" or busy or retry_panel.visible:
		return
	_retry_timer = get_tree().create_timer(retry_delay_sec, true, false, true)
	_retry_timer.timeout.connect(_show_retry)


func _show_retry() -> void:
	if busy:
		return
	retry_panel.show()
	(retry_panel.find_child("Retry", true, false) as Button).grab_focus()
	retry_offered.emit()


func _hide_retry() -> void:
	if retry_panel != null:
		retry_panel.hide()


func _build_retry_panel() -> void:
	retry_panel = PanelContainer.new()
	retry_panel.name = "RetryPanel"
	retry_panel.set_anchors_preset(Control.PRESET_CENTER)
	retry_panel.custom_minimum_size = Vector2(360, 0)
	retry_panel.position = Vector2(-180, -90)
	retry_panel.hide()
	_layer.add_child(retry_panel)
	_layer.move_child(retry_panel, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	retry_panel.add_child(box)
	var title := Label.new()
	title.name = "Title"
	title.text = "FLOW_DEFEATED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	var again := Button.new()
	again.name = "Retry"
	again.text = "FLOW_RETRY"
	again.pressed.connect(retry)
	box.add_child(again)
	var menu := Button.new()
	menu.name = "Menu"
	menu.text = "FLOW_MENU"
	menu.pressed.connect(go_to.bind(&"menu"))
	box.add_child(menu)


func _on_flag(flag: StringName, value: Variant) -> void:
	var row := step(current)
	if not row.is_empty() and row.get("exit_flag", "") == String(flag) and value and not busy:
		# Deferred: every other listener of this flag (e.g. a reward) runs in the scene first.
		next.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F9 and current != &"" \
			and FeatureFlags.enabled(&"flow_skip"):
		get_viewport().set_input_as_handled()
		next()
