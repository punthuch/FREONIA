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


func list_appearance(_key: StringName) -> Array[StringName]:
	return []


func set_piece(slot: StringName, look: StringName) -> bool:
	var d := _doll()
	if not d.piece_slots().has(slot) or (look != &"" and not d.looks().has(look)):
		return false
	if d.piece(slot) == look:
		return true
	d.set_piece(slot, look)
	visuals_changed.emit(slot, look)
	return true


func get_piece(slot: StringName) -> StringName:
	return _doll().piece(slot)


func set_outfit(look: StringName) -> bool:
	if look != &"" and not list_looks().has(look):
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


func set_appearance(_key: StringName, _id: StringName) -> bool:
	return false
