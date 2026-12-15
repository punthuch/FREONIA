## WP-A.2s: the WP-A.2c wardrobe visuals API (docs/wp/WP-A.2c-wardrobe.md 2.2) for the paper doll.
## Ids only, so the game's PlayerEquipment, Wardrobe and picker work unchanged. The spike draws
## top, bottom and cape plus the main weapon; other slots are not listed, so callers skip them.
class_name PaperDollEquipmentVisuals
extends Node

signal visuals_changed(slot: StringName, id: StringName)

const CHANNELS: Array[StringName] = [&"primary", &"secondary", &"accent"]

var _dye := {}


func _doll() -> PaperDoll2D:
	return get_parent().get_node_or_null("SubViewport/Doll") as PaperDoll2D


func list_slots() -> Array[StringName]:
	return _doll().piece_slots()


func list_looks() -> Array[StringName]:
	return _doll().looks()


## Same as list_looks (A.2b name).
func list_outfits() -> Array[StringName]:
	return list_looks()


func list_weapons() -> Array[StringName]:
	return _doll().weapons()


func list_offhands() -> Array[StringName]:
	return []


## C-17: head part keys (face_shape, eye_shape, mouth, hair_style) list the parts this doll has art for;
## colour keys (skin, eyes, hair_color) list their colour ids. Other keys (tattoo, sak yant) are not drawn yet.
func list_appearance(key: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var row := _appearance()
	var part: Variant = row.get("part_keys", {}).get(String(key))
	if part is String:
		return _doll().face_parts(StringName(part))
	if key in [&"skin", &"eyes"] and row.get(String(key)) is Dictionary:
		for id in row[String(key)]:
			out.append(StringName(id))
	elif key == &"hair_color":
		for id in _palette():
			out.append(StringName(id))
	return out


## Tier looks without art yet (e.g. warrior_20 while only 10, 50 and 100 are drawn) show the nearest
## drawn tier at or below it (else the lowest above), so a piece never stays on the previous tier.
## QA-admin-sandbox finding 1. Returns &"" when nothing of that family is drawn.
func art_look(look: StringName) -> StringName:
	var d := _doll()
	if look == &"" or d.looks().has(look):
		return look
	var at := String(look).rfind("_")
	if at < 0 or not String(look).substr(at + 1).is_valid_int():
		return &""
	var family := String(look).substr(0, at + 1)
	var tier := String(look).substr(at + 1).to_int()
	var below := -1
	var above := -1
	for l in d.looks():
		var s := String(l)
		if not s.begins_with(family) or not s.substr(family.length()).is_valid_int():
			continue
		var t := s.substr(family.length()).to_int()
		if t <= tier and t > below:
			below = t
		elif t > tier and (above < 0 or t < above):
			above = t
	var pick := below if below >= 0 else above
	return StringName(family + str(pick)) if pick >= 0 else &""


func set_piece(slot: StringName, look: StringName) -> bool:
	var d := _doll()
	var drawn := art_look(look)
	if not d.piece_slots().has(slot) or (look != &"" and drawn == &""):
		return false
	look = drawn
	if d.piece(slot) == look:
		return true
	d.set_piece(slot, look)
	visuals_changed.emit(slot, look)
	return true


func get_piece(slot: StringName) -> StringName:
	return _doll().piece(slot)


func set_outfit(look: StringName) -> bool:
	if look != &"" and art_look(look) == &"":
		return false
	for slot in list_slots():
		set_piece(slot, look)
	return true


func get_outfit() -> StringName:
	var slots := list_slots()
	var first := get_piece(slots[0])
	for slot in slots:
		if get_piece(slot) != first:
			return &""
	return first


## Every weapon id is accepted: one without art (hand wraps) or &"" clears the weapon layer, so changing
## from the sword never leaves it drawn.
func set_weapon(id: StringName) -> bool:
	var d := _doll()
	if d.weapon() == id:
		return true
	d.set_weapon(id)
	visuals_changed.emit(&"weapon", id)
	return true


func get_weapon() -> StringName:
	return _doll().weapon()


func set_offhand(_id: StringName) -> bool:
	return false


func get_offhand() -> StringName:
	return &""


func set_dye(slot: StringName, channel: StringName, color: Color) -> bool:
	if not list_slots().has(slot) or not CHANNELS.has(channel):
		return false
	var key := "%s:%s" % [slot, channel]
	if _dye.get(key) == color:
		return true
	_dye[key] = color
	_doll().set_dye(slot, channel, color)
	visuals_changed.emit(&"dye", slot)
	return true


## C-17: swaps a head part or tints skin (body and face), eyes or hair. False for keys not drawn.
func set_appearance(key: StringName, id: StringName) -> bool:
	var d := _doll()
	var row := _appearance()
	var part: Variant = row.get("part_keys", {}).get(String(key))
	if part is String:
		return d.set_face_part(StringName(part), id)
	var hex: Variant = null
	if key in [&"skin", &"eyes"] and row.get(String(key)) is Dictionary:
		hex = row[String(key)].get(String(id))
	elif key == &"hair_color":
		hex = _palette().get(String(id))
	if not hex is String:
		return false
	var c := Color(0, 0, 0, 0) if hex == "" else Color.html(hex)
	match key:
		&"skin":
			d.set_dye(&"body", &"primary", c)
			d.set_dye(&"face", &"primary", c)
		&"eyes":
			d.set_dye(&"eyes", &"primary", c)
		&"hair_color":
			d.set_dye(&"hair", &"primary", c)
	visuals_changed.emit(&"appearance", id)
	return true


var _app_row := {}
var _palette_row := {}


func _appearance() -> Dictionary:
	if _app_row.is_empty():
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(PaperDoll2D.APPEARANCE_PATH))
		_app_row = row if row is Dictionary else {}
	return _app_row


func _palette() -> Dictionary:
	if _palette_row.is_empty():
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/wardrobe_rules.json"))
		_palette_row = row.get("palette", {}) if row is Dictionary else {}
	return _palette_row
