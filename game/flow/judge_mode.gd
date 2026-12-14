## WP-V.18: judge mode (autoload "JudgeMode", feature flag judge_mode). F1 opens an overlay that lets a
## judge see every M1 system within minutes: jump straight to any showcase step, make the player take no
## damage (kept across steps), the keys for skip / glossary / wardrobe, and a live line with the step,
## FPS and the field's rust or freed state. Closed, it does nothing.
extends Node

var layer: CanvasLayer
var panel: PanelContainer
var status: Label
var god_box: CheckBox
var god := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = CanvasLayer.new()
	layer.name = "JudgeLayer"
	layer.layer = 110
	add_child(layer)
	panel = PanelContainer.new()
	panel.name = "Judge"
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(380, 0)
	panel.hide()
	layer.add_child(panel)
	var col := VBoxContainer.new()
	col.name = "Col"
	panel.add_child(col)
	var title := Label.new()
	title.name = "Title"
	col.add_child(title)
	status = Label.new()
	status.name = "Status"
	col.add_child(status)
	var jump := Label.new()
	jump.name = "JumpLabel"
	col.add_child(jump)
	var grid := GridContainer.new()
	grid.name = "Steps"
	grid.columns = 2
	col.add_child(grid)
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null:
		for row in flow.steps:
			var b := Button.new()
			b.name = "Go_" + String(row.id)
			b.set_meta("title_key", String(row.get("title_key", row.id)))
			b.pressed.connect(func() -> void: flow.go_to(StringName(row.id)))
			grid.add_child(b)
		flow.step_changed.connect(func(_s: StringName) -> void: _apply_god())
	god_box = CheckBox.new()
	god_box.name = "God"
	god_box.toggled.connect(set_god)
	col.add_child(god_box)
	var keys := Label.new()
	keys.name = "Keys"
	col.add_child(keys)


func toggle() -> void:
	if not FeatureFlags.enabled(&"judge_mode"):
		panel.hide()
		return
	panel.visible = not panel.visible
	if panel.visible:
		_refresh_text()


func set_god(on: bool) -> void:
	god = on
	god_box.set_pressed_no_signal(on)
	_apply_god()


func _apply_god() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var player := scene.find_child("Player", true, false)
	var actor := player.get_node_or_null("CombatActor") if player != null else null
	if actor != null:
		if not actor.has_meta("judge_base"):
			actor.set_meta("judge_base", actor.takes_damage)
		actor.takes_damage = false if god else bool(actor.get_meta("judge_base"))


func _refresh_text() -> void:
	(panel.find_child("Title", true, false) as Label).text = tr("JUDGE_TITLE")
	(panel.find_child("JumpLabel", true, false) as Label).text = tr("JUDGE_JUMP")
	(panel.find_child("Keys", true, false) as Label).text = tr("JUDGE_KEYS")
	god_box.text = tr("JUDGE_GOD")
	for b in panel.find_child("Steps", true, false).get_children():
		b.text = tr(String(b.get_meta("title_key")))


func _process(_delta: float) -> void:
	if not panel.visible:
		return
	var flow := get_node_or_null("/root/SceneFlow")
	var ws := get_node_or_null("/root/WorldState")
	var step := String(flow.current) if flow != null else ""
	var field := String(ws.state(&"region_rice_plain")) if ws != null else ""
	status.text = tr("JUDGE_STATUS") % [step, Engine.get_frames_per_second(), field]


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or k.keycode != KEY_F1:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path.begins_with("res://scenes/admin/"):
		return          # the admin room uses F1 for its own panel
	toggle()
	get_viewport().set_input_as_handled()
