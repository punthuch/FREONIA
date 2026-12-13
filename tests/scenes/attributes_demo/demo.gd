extends Control
const Attributes = preload("res://core/attributes/character_attributes.gd")
const Rules = preload("res://core/attributes/attribute_rules.gd")
const Derived = preload("res://core/attributes/derived_stats.gd")
var model = Attributes.new()
var info: Label
var rows := {}
var result: Label
func _ready() -> void:
	var panel := VBoxContainer.new()
	panel.position = Vector2(24, 24)
	panel.custom_minimum_size.x = 500
	add_child(panel)
	info = Label.new()
	panel.add_child(info)
	for id in Rules.IDS:
		var row := HBoxContainer.new()
		panel.add_child(row)
		var label := Label.new()
		label.custom_minimum_size.x = 320
		row.add_child(label)
		rows[id] = label
		var button := Button.new()
		button.text = "+"
		button.pressed.connect(func(): model.allocate(id))
		row.add_child(button)
	for action in ["Level up", "Retrain"]:
		var button := Button.new()
		button.text = action
		panel.add_child(button)
		if action == "Level up": button.pressed.connect(func(): model.set_level(model.level()+1))
		else: button.pressed.connect(model.retrain)
	result = Label.new()
	panel.add_child(result)
	model.changed.connect(refresh)
	model.set_level(10)
func refresh() -> void:
	info.text = "Level %d | Points remaining: %d" % [model.level(), model.remaining()]
	for id in Rules.IDS:
		rows[id].text = "%s   %d (permanent %d)" % [id, model.effective(id), model.permanent(id)]
	result.text = str(Derived.calculate(model.snapshot()))
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
