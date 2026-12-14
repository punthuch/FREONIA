## WP-A.2b arena picker (paper doll): one row per slot, each picks any tier on its own (mix and match),
## a weapon row, and a whole-set shortcut. Gear and weapon go through PlayerEquipment (core Inventory →
## stats, then the warrior's look); hair and effect are looks only. Toggle with `inventory` (I).
class_name EquipmentPanel
extends PanelContainer

const SLOT_ROWS: Array[StringName] = [&"hair", &"head_1", &"head_2", &"face_1", &"face_2", &"neck", &"top", &"arms",
	&"bottom", &"cape", &"belt", &"feet", &"shins", &"knees", &"acc_1", &"acc_2", &"yant", &"effect", &"hands"]

var equipment: PlayerEquipment
var pickers := {}          # slot -> OptionButton
var _values := {}          # slot -> Array[StringName] (option index -> item id or look id)
var set_picker: OptionButton
var _grid: GridContainer


func _ready() -> void:
	var root := VBoxContainer.new()
	add_child(root)
	var title := Label.new()
	title.text = tr("UI_EQUIP_TITLE")
	root.add_child(title)
	var set_row := HBoxContainer.new()
	root.add_child(set_row)
	var set_label := Label.new()
	set_label.text = tr("UI_EQUIP_SET")
	set_row.add_child(set_label)
	set_picker = OptionButton.new()
	set_picker.name = "SetPicker"
	set_picker.focus_mode = Control.FOCUS_NONE
	set_row.add_child(set_picker)
	var wear := Button.new()
	wear.name = "WearSet"
	wear.text = tr("UI_EQUIP_WEAR_SET")
	wear.focus_mode = Control.FOCUS_NONE
	wear.pressed.connect(func() -> void: wear_set_index(set_picker.selected))
	set_row.add_child(wear)
	_grid = GridContainer.new()
	_grid.columns = 4
	root.add_child(_grid)
	var hint := Label.new()
	hint.text = tr("UI_EQUIP_HINT")
	root.add_child(hint)
	hide()
	if equipment != null:
		bind(equipment)


func bind(eq: PlayerEquipment) -> void:
	equipment = eq
	if _grid == null:
		return
	for c in _grid.get_children():
		c.queue_free()
	pickers.clear()
	_values.clear()
	set_picker.clear()
	for look in eq.set_ids():
		set_picker.add_item(tr("ITEM_SET_" + String(look).to_upper()))
	for slot in SLOT_ROWS:
		var label := Label.new()
		label.text = tr("UI_SLOT_WEAPON" if slot == &"hands" else "UI_SLOT_" + String(slot).to_upper())
		_grid.add_child(label)
		var pick := OptionButton.new()
		pick.name = String(slot)
		pick.focus_mode = Control.FOCUS_NONE
		var values: Array[StringName] = []
		if PlayerEquipment.COSMETIC_SLOTS.has(slot):
			for look in eq.cosmetic_options():
				values.append(look)
				pick.add_item(tr("UI_EQUIP_NONE") if look == &"" else tr("ITEM_SET_" + String(look).to_upper()))
		else:
			if slot != &"hands":
				values.append(&"")
				pick.add_item(tr("UI_EQUIP_NONE"))
			for id in eq.items_for(slot):
				values.append(id)
				pick.add_item(tr(eq.label_key(id)))
		pick.item_selected.connect(func(index: int) -> void: choose(slot, values[index]))
		_grid.add_child(pick)
		pickers[slot] = pick
		_values[slot] = values
	if not eq.equipment_changed.is_connected(_on_changed):
		eq.equipment_changed.connect(_on_changed)
	_refresh()


## Picks one value for one slot: an item id (gear, weapon), a look id (hair, effect) or &"" for none.
func choose(slot: StringName, value: StringName) -> bool:
	if equipment == null:
		return false
	var ok := false
	if PlayerEquipment.COSMETIC_SLOTS.has(slot):
		ok = equipment.set_cosmetic(slot, value)
	elif value == &"":
		ok = equipment.unequip(slot) or equipment.equipped(slot) == &""
	else:
		ok = equipment.equip(value)
	_refresh()
	return ok


func wear_set_index(index: int) -> bool:
	if equipment == null or index < 0 or index >= equipment.set_ids().size():
		return false
	var ok := equipment.wear_set(equipment.set_ids()[index])
	_refresh()
	return ok


func _on_changed(_slot: StringName, _value: StringName) -> void:
	_refresh()


func _refresh() -> void:
	if equipment == null:
		return
	for slot in pickers:
		var i: int = _values[slot].find(equipment.equipped(slot))
		(pickers[slot] as OptionButton).select(i)


func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action(&"inventory") and event.is_action_pressed(&"inventory"):
		visible = not visible
		get_viewport().set_input_as_handled()
