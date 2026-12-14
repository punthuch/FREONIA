## WP-V.1: the showcase flow (autoload "SceneFlow"). Steps come from data/defs/flow/m1_flow.json:
## menu -> intro -> village -> camp -> field -> boss -> ending -> credits -> menu. Changes scene behind a
## fade to black; a step may move on by itself when its exit_flag quest flag is set (CombatBus).
## F9 skips to the next step (developer and judge skip; V.18 builds judge mode on it).
extends Node

signal step_changed(step_id: StringName)

const FLOW_PATH := "res://data/defs/flow/m1_flow.json"

var steps: Array = []          # step rows in order
var current: StringName = &""
var fade_sec := 0.4
var busy := false
var _fade: ColorRect
var _layer: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	var bus := get_node_or_null("/root/CombatBus")
	if bus != null and bus.has_signal("quest_flag_set"):
		bus.quest_flag_set.connect(_on_flag)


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
func go_to(id: StringName) -> bool:
	var row := step(id)
	if row.is_empty() or busy or not ResourceLoader.exists(row.scene):
		return false
	busy = true
	await _fade_to(1.0)
	var packed := load(row.scene) as PackedScene
	current = id
	get_tree().change_scene_to_packed(packed)
	await get_tree().process_frame
	await get_tree().process_frame
	step_changed.emit(id)
	await _fade_to(0.0)
	busy = false
	return true


func next() -> bool:
	if current == &"":
		return await go_to(StringName(steps[0].id)) if not steps.is_empty() else false
	return await go_to(next_id(current))


func _fade_to(alpha: float) -> void:
	if fade_sec <= 0.0 or _fade == null:
		if _fade != null:
			_fade.color.a = alpha
		return
	var t := create_tween()
	t.tween_property(_fade, "color:a", alpha, fade_sec)
	await t.finished


func _on_flag(flag: StringName, value: Variant) -> void:
	var row := step(current)
	if not row.is_empty() and row.get("exit_flag", "") == String(flag) and value and not busy:
		next()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F9 and current != &"" \
			and FeatureFlags.enabled(&"flow_skip"):
		get_viewport().set_input_as_handled()
		next()
