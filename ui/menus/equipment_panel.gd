## WP-A.2b/A.2c arena wardrobe (paper doll), toggled with `inventory` (I). Four tabs:
## - Gear: one row per slot (any tier, mix and match), main hand, off-hand, a whole-set shortcut and the set bonus.
## - Looks: per slot a fashion look (shown instead of the gear's look, stats unchanged), hide, and dye for the
##   chosen colour channel.
## - Appearance: hair style and colour, skin, eyes, tattoo, sak yant.
## - Outfits: 5 saved outfits (save, wear at once, clear).
## Everything goes through PlayerEquipment (core Inventory and Wardrobe); this panel holds no rules.
class_name EquipmentPanel
extends PanelContainer

## Hair is picked in the Appearance tab (hair_style), not here.
const SLOT_ROWS: Array[StringName] = [&"head", &"top", &"bottom", &"cape", &"feet", &"hands", &"offhand"]
const PANEL_SIZE := Vector2(440, 560)

var equipment: PlayerEquipment
var pickers := {}          # slot -> OptionButton (Gear tab)
var fashion_pickers := {}  # slot -> OptionButton (Looks tab)
var hide_boxes := {}       # slot -> CheckBox
var dye_pickers := {}      # slot -> OptionButton
var appearance_pickers := {}  # key -> OptionButton
var outfit_labels: Array[Label] = []
var dye_channel: StringName = &"primary"
var set_picker: OptionButton
var set_bonus_label: Label
var tabs: TabContainer
var _values := {}          # slot -> Array[StringName] (option index -> item id or look id)
var _grid: GridContainer
var _looks_grid: GridContainer
var _app_grid: GridContainer
var _outfit_box: VBoxContainer
var _palette_ids: Array[StringName] = []


func _ready() -> void:
	var root := VBoxContainer.new()
	add_child(root)
	var title := Label.new()
	title.text = tr("UI_EQUIP_TITLE")
	root.add_child(title)
	tabs = TabContainer.new()
	tabs.name = "Tabs"
	tabs.custom_minimum_size = PANEL_SIZE
	tabs.focus_mode = Control.FOCUS_NONE
	root.add_child(tabs)
	var gear := _tab("UI_EQUIP_TAB_GEAR")
	var set_row := HBoxContainer.new()
	gear.add_child(set_row)
	var set_label := Label.new()
	set_label.text = tr("UI_EQUIP_SET")
	set_row.add_child(set_label)
	set_picker = _option("SetPicker")
	set_row.add_child(set_picker)
	var wear := Button.new()
	wear.name = "WearSet"
	wear.text = tr("UI_EQUIP_WEAR_SET")
	wear.focus_mode = Control.FOCUS_NONE
	wear.pressed.connect(func() -> void: wear_set_index(set_picker.selected))
	set_row.add_child(wear)
	set_bonus_label = Label.new()
	set_bonus_label.name = "SetBonus"
	set_bonus_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	set_bonus_label.custom_minimum_size.x = 400
	gear.add_child(set_bonus_label)
	_grid = GridContainer.new()
	_grid.columns = 3
	gear.add_child(_grid)
	var looks := _tab("UI_EQUIP_TAB_LOOKS")
	var ch_row := HBoxContainer.new()
	looks.add_child(ch_row)
	var ch_label := Label.new()
	ch_label.text = tr("UI_DYE_CHANNEL")
	ch_row.add_child(ch_label)
	var ch_pick := _option("DyeChannel")
	for ch in ["primary", "secondary", "accent"]:
		ch_pick.add_item(tr("UI_DYE_CHANNEL_" + ch.to_upper()))
	ch_pick.item_selected.connect(func(i: int) -> void: set_dye_channel([&"primary", &"secondary", &"accent"][i]))
	ch_row.add_child(ch_pick)
	_looks_grid = GridContainer.new()
	_looks_grid.columns = 4
	looks.add_child(_looks_grid)
	var app := _tab("UI_EQUIP_TAB_APPEARANCE")
	_app_grid = GridContainer.new()
	_app_grid.columns = 2
	app.add_child(_app_grid)
	_outfit_box = _tab("UI_EQUIP_TAB_OUTFITS")
	var hint := Label.new()
	hint.text = tr("UI_EQUIP_HINT")
	root.add_child(hint)
	hide()
	if equipment != null:
		bind(equipment)


func _tab(title_key: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title_key
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tabs.add_child(scroll)
	tabs.set_tab_title(tabs.get_tab_count() - 1, tr(title_key))
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box


func _option(node_name: String) -> OptionButton:
	var o := OptionButton.new()
	o.name = node_name
	o.focus_mode = Control.FOCUS_NONE
	# Keep the panel narrow: long item names are clipped (the open list shows them whole).
	o.fit_to_longest_item = false
	o.clip_text = true
	o.custom_minimum_size = Vector2(150, 0)
	return o


func _label(key: String) -> Label:
	var l := Label.new()
	l.text = tr(key)
	return l


static func slot_key(slot: StringName) -> String:
	return "UI_SLOT_WEAPON" if slot == &"hands" else "UI_SLOT_" + String(slot).to_upper()


func bind(eq: PlayerEquipment) -> void:
	equipment = eq
	if _grid == null:
		return
	for grid in [_grid, _looks_grid, _app_grid, _outfit_box]:
		for c in grid.get_children():
			c.queue_free()
	pickers.clear()
	fashion_pickers.clear()
	hide_boxes.clear()
	dye_pickers.clear()
	appearance_pickers.clear()
	outfit_labels.clear()
	_values.clear()
	set_picker.clear()
	for look in eq.set_ids():
		set_picker.add_item(tr("ITEM_SET_" + String(look).to_upper()))
	_bind_gear(eq)
	_bind_looks(eq)
	_bind_appearance(eq)
	_bind_outfits(eq)
	if not eq.equipment_changed.is_connected(_on_changed):
		eq.equipment_changed.connect(_on_changed)
	if eq.has_signal("owned_changed") and not eq.owned_changed.is_connected(_on_owned_changed):
		eq.owned_changed.connect(_on_owned_changed)
	if eq.wardrobe != null and not eq.wardrobe.changed.is_connected(_on_wardrobe):
		eq.wardrobe.changed.connect(_on_wardrobe)
	_refresh()


func _bind_gear(eq: PlayerEquipment) -> void:
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	var preview := TextureRect.new()
	preview.name = "Character"
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = Vector2(160, 260)
	var visual := eq.visuals()
	if visual != null:
		var viewport := visual.get_parent().get_node_or_null("SubViewport") as SubViewport
		if viewport != null: preview.texture = viewport.get_texture()
	_grid.add_child(left)
	_grid.add_child(preview)
	_grid.add_child(right)
	for side in [left, right]:
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.add_theme_constant_override("separation", 10)
	for slot in SLOT_ROWS:
		var column := left if slot in [&"head", &"top", &"bottom", &"cape", &"feet"] else right
		var label := _label(slot_key(slot))
		label.add_theme_color_override("font_color", Color("ffcf76"))
		column.add_child(label)
		var pick := _option(String(slot))
		var values: Array[StringName] = []
		if PlayerEquipment.COSMETIC_SLOTS.has(slot):
			for look in eq.cosmetic_options():
				values.append(look)
				pick.add_item(tr("UI_EQUIP_NONE") if look == &"" else tr("ITEM_SET_" + String(look).to_upper()))
		else:
			values.append(&"")
			pick.add_item(tr("UI_EQUIP_NONE"))
			for id in eq.items_for(slot):
				values.append(id)
				pick.add_item(tr(eq.label_key(id)))
		pick.item_selected.connect(func(index: int) -> void: choose(slot, values[index]))
		pick.custom_minimum_size.x = 124
		column.add_child(pick)
		pickers[slot] = pick
		_values[slot] = values


func _bind_looks(eq: PlayerEquipment) -> void:
	var w := eq.wardrobe
	if w == null:
		return
	_palette_ids.clear()
	for id in w.palette:
		_palette_ids.append(StringName(id))
	for slot in w.slots:
		_looks_grid.add_child(_label(slot_key(slot)))
		var fashion := _option("Fashion_" + String(slot))
		fashion.add_item(tr("UI_EQUIP_FASHION_NONE"))
		for look in eq.set_ids():
			fashion.add_item(tr("ITEM_SET_" + String(look).to_upper()))
		fashion.item_selected.connect(func(i: int) -> void: choose_fashion(slot, &"" if i == 0 else eq.set_ids()[i - 1]))
		_looks_grid.add_child(fashion)
		fashion_pickers[slot] = fashion
		var box := CheckBox.new()
		box.name = "Hide_" + String(slot)
		box.text = tr("UI_EQUIP_HIDE")
		box.focus_mode = Control.FOCUS_NONE
		box.toggled.connect(func(on: bool) -> void: set_hidden(slot, on))
		_looks_grid.add_child(box)
		hide_boxes[slot] = box
		var dye := _option("Dye_" + String(slot))
		dye.add_item(tr("UI_DYE_NONE"))
		for id in _palette_ids:
			dye.add_item(tr("UI_DYE_" + String(id).to_upper()))
		dye.item_selected.connect(func(i: int) -> void: choose_dye(slot, &"" if i == 0 else _palette_ids[i - 1]))
		_looks_grid.add_child(dye)
		dye_pickers[slot] = dye


func _bind_appearance(eq: PlayerEquipment) -> void:
	var w := eq.wardrobe
	if w == null:
		return
	for key in w.options:
		_app_grid.add_child(_label("UI_APPEAR_" + String(key).to_upper()))
		var pick := _option("Appear_" + String(key))
		var ids: Array = w.options[key]
		for id in ids:
			pick.add_item(tr("UI_APPEAR_" + String(id).to_upper()))
		pick.item_selected.connect(func(i: int) -> void: choose_appearance(key, StringName(ids[i])))
		_app_grid.add_child(pick)
		appearance_pickers[key] = pick


func _bind_outfits(eq: PlayerEquipment) -> void:
	var w := eq.wardrobe
	if w == null:
		return
	for i in w.max_outfits:
		var row := HBoxContainer.new()
		row.name = "Outfit_%d" % i
		var label := Label.new()
		label.custom_minimum_size = Vector2(160, 0)
		row.add_child(label)
		outfit_labels.append(label)
		for action in ["SAVE", "WEAR", "CLEAR"]:
			var b := Button.new()
			b.name = action.capitalize()
			b.text = tr("UI_OUTFIT_" + action)
			b.focus_mode = Control.FOCUS_NONE
			match action:
				"SAVE": b.pressed.connect(func() -> void: save_outfit(i))
				"WEAR": b.pressed.connect(func() -> void: wear_outfit(i))
				_: b.pressed.connect(func() -> void: clear_outfit(i))
			row.add_child(b)
		_outfit_box.add_child(row)


# --- Actions (also the test API) ---------------------------------------------------------------------

## Picks one value for one gear slot: an item id (gear, weapons), a look id (hair, effect) or &"" for none.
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


func choose_fashion(slot: StringName, look: StringName) -> bool:
	return equipment != null and equipment.wardrobe != null and equipment.wardrobe.set_fashion(slot, look)


func set_hidden(slot: StringName, on: bool) -> bool:
	return equipment != null and equipment.wardrobe != null and equipment.wardrobe.set_hidden(slot, on)


func set_dye_channel(channel: StringName) -> void:
	dye_channel = channel
	_refresh()


func choose_dye(slot: StringName, color_id: StringName) -> bool:
	return equipment != null and equipment.wardrobe != null and equipment.wardrobe.set_dye(slot, dye_channel, color_id)


func choose_appearance(key: StringName, id: StringName) -> bool:
	return equipment != null and equipment.wardrobe != null and equipment.wardrobe.set_appearance(key, id)


func save_outfit(index: int) -> bool:
	if equipment == null:
		return false
	var ok := equipment.save_outfit(index, tr("UI_OUTFIT_NAME") % (index + 1))
	_refresh()
	return ok


func wear_outfit(index: int) -> bool:
	if equipment == null:
		return false
	var ok := equipment.apply_outfit(index)
	_refresh()
	return ok


func clear_outfit(index: int) -> bool:
	if equipment == null or equipment.wardrobe == null:
		return false
	var ok := equipment.wardrobe.clear_outfit(index)
	_refresh()
	return ok


## True when the Gear picker of `slot` offers `item_id` (C-06 tests).
func offers(slot: StringName, item_id: StringName) -> bool:
	return _values.has(slot) and (_values[slot] as Array).has(item_id)


## C-06: a newly earned item appears in the pickers.
func _on_owned_changed() -> void:
	if equipment != null:
		bind(equipment)


func _on_changed(_slot: StringName, _value: StringName) -> void:
	_refresh()


func _on_wardrobe(_kind: StringName, _key: StringName) -> void:
	_refresh()


func _refresh() -> void:
	if equipment == null:
		return
	for slot in pickers:
		var i: int = _values[slot].find(equipment.equipped(slot))
		(pickers[slot] as OptionButton).select(i)
		if i >= 0: pickers[slot].tooltip_text = pickers[slot].get_item_text(i)
	var bonus := equipment.inventory.set_bonus() if equipment.inventory != null else {}
	if set_picker != null:
		# The set picker follows what is worn: the set with the most pieces, or nothing when mixed.
		set_picker.select(equipment.set_ids().find(StringName(bonus.look)) if not bonus.is_empty() else -1)
	if set_bonus_label != null:
		set_bonus_label.text = tr("UI_EQUIP_SET_BONUS_NONE") if bonus.is_empty() else tr("UI_EQUIP_SET_BONUS") % [
			tr("ITEM_SET_" + String(bonus.look).to_upper()), bonus.pieces, _mods_text(bonus.modifiers)]
	var w := equipment.wardrobe
	if w == null:
		return
	for slot in fashion_pickers:
		var f := w.fashion(slot)
		(fashion_pickers[slot] as OptionButton).select(0 if f == &"" else equipment.set_ids().find(f) + 1)
		(hide_boxes[slot] as CheckBox).set_pressed_no_signal(w.is_hidden(slot))
		var d := w.dye(slot, dye_channel)
		(dye_pickers[slot] as OptionButton).select(0 if d == &"" else _palette_ids.find(d) + 1)
	for key in appearance_pickers:
		(appearance_pickers[key] as OptionButton).select(w.options[key].find(String(w.appearance(key))))
	for i in outfit_labels.size():
		var o := w.outfit(i)
		outfit_labels[i].text = tr("UI_OUTFIT_EMPTY") % (i + 1) if o.is_empty() else String(o.name)


static func _mods_text(mods: Dictionary) -> String:
	var parts: Array[String] = []
	for id in mods:
		parts.append("%s +%d" % [id, mods[id]])
	return ", ".join(parts)


func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action(&"inventory") and event.is_action_pressed(&"inventory"):
		visible = not visible
		get_viewport().set_input_as_handled()
