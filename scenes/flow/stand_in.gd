## WP-V.1: grey stand-in for a showcase step until its own WP builds it. Shows the step's title and a
## one-line description, and moves on with Continue (Enter / Space / click).
extends Control

var title: Label
var body: Label
var button: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.16, 0.18)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(700, 0)
	box.position = Vector2(-350, -120)
	add_child(box)
	var flow := get_node_or_null("/root/SceneFlow")
	var row: Dictionary = flow.step(flow.current) if flow != null else {}
	title = Label.new()
	title.name = "Title"
	title.text = tr(row.get("title_key", "FLOW_STAND_IN"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)
	body = Label.new()
	body.name = "Body"
	body.text = tr(row.get("body_key", "FLOW_STAND_IN"))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(body)
	button = Button.new()
	button.name = "Continue"
	button.text = tr("FLOW_CONTINUE")
	button.pressed.connect(_continue)
	box.add_child(button)
	button.grab_focus()


func _continue() -> void:
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null:
		flow.next()
