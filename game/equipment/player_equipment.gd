## WP-A.2b: the player's Inventory in the arena, linked to the warrior's look (paper doll).
## Gear pieces (owner slot list 2026-12-14: two head, two face, neck, top, arms, bottom, cape, belt, feet,
## shins, knees, two accessories, yant) and the weapon are item@1 rows: equipping goes
## through core Inventory (stats as "equip:<slot>" modifiers, armor), then the model's EquipmentVisuals shows
## it: gear → set_piece(slot, item.look), hands → set_weapon(item id). Hair and effect are looks only.
## Playtest: the bag starts with one of every equipment item, wearing the warrior_10 set and hand wraps.
class_name PlayerEquipment
extends Node

const ITEMS_DIR := "res://data/defs/items"
const RULES_PATH := "res://data/defs/rules/inventory_rules.json"
const GEAR_SLOTS: Array[StringName] = [&"head_1", &"head_2", &"face_1", &"face_2", &"neck", &"top", &"arms", &"bottom",
	&"cape", &"belt", &"feet", &"shins", &"knees", &"acc_1", &"acc_2", &"yant"]
## Old (WP-A.2b v1) slot -> new slot, for saves and for v1 models (reverse lookup in visual_slot).
const MIGRATED_SLOTS := {&"head": &"head_1", &"legs": &"shins"}
const LEGACY_VISUAL_SLOTS := {&"head_1": &"head", &"shins": &"legs"}
const COSMETIC_SLOTS: Array[StringName] = [&"hair", &"effect"]
const DEFAULT_SET := &"warrior_10"
const DEFAULT_WEAPON := &"hand_wraps_basic"

## slot is a gear slot, &"hands", or a cosmetic slot; value is the item id (gear, hands) or look id (cosmetic).
signal equipment_changed(slot: StringName, value: StringName)

var inventory: Inventory
var rows := {}            # item id -> item@1 row
var _order: Array[StringName] = []
var _sets: Array[StringName] = []      # look ids in tier order, e.g. warrior_10 … warrior_100
var _shown := {}          # slot -> what the visuals were last told
var cosmetics := {&"hair": &"", &"effect": &""}


func _ready() -> void:
	inventory = Inventory.new()
	var list := []
	var files := DirAccess.get_files_at(ITEMS_DIR)
	files.sort()
	for f in files:
		if not f.ends_with(".json"):
			continue
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_DIR.path_join(f)))
		if row is Dictionary:
			list.append(row)
	var rules: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
	var capacity := int(rules.capacity) if rules is Dictionary else 20
	# Playtest bag holds every item at once, so allow at least one stack per row.
	if not inventory.setup(list, maxi(capacity, list.size())):
		push_error("PlayerEquipment: inventory setup failed")
		return
	for row in list:
		rows[StringName(row.id)] = row
		if row.kind != "equipment":
			continue
		_order.append(StringName(row.id))
		inventory.add(StringName(row.id))
		if row.has("look") and not _sets.has(StringName(row.look)):
			_sets.append(StringName(row.look))
	_sets.sort_custom(func(a: StringName, b: StringName) -> bool: return _tier(a) < _tier(b))
	inventory.changed.connect(_apply_visuals)
	_wear_defaults.call_deferred()


func _wear_defaults() -> void:
	wear_set(DEFAULT_SET)
	equip(DEFAULT_WEAPON)


static func _tier(look: StringName) -> int:
	return String(look).get_slice("_", String(look).get_slice_count("_") - 1).to_int()


## Item ids for a slot (a gear slot or &"hands"), gear by tier.
func items_for(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in _order:
		if StringName(rows[id].slot) == slot:
			out.append(id)
	out.sort_custom(func(a: StringName, b: StringName) -> bool:
		return _tier(StringName(rows[a].get("look", "x_0"))) < _tier(StringName(rows[b].get("look", "x_0"))))
	return out


## Look ids that have pieces (whole-set choices), in tier order.
func set_ids() -> Array[StringName]:
	return _sets.duplicate()


## Cosmetic choices (looks only): &"" plus every set look.
func cosmetic_options() -> Array[StringName]:
	var out: Array[StringName] = [&""]
	out.append_array(_sets)
	return out


func equipped(slot: StringName) -> StringName:
	if COSMETIC_SLOTS.has(slot):
		return cosmetics[slot]
	return inventory.equipped(String(slot)) if inventory != null else &""


func label_key(item_id: StringName) -> String:
	return String(rows[item_id].label_key) if rows.has(item_id) else String(item_id)


## Equips one item through the Inventory. True when it is now worn.
func equip(item_id: StringName) -> bool:
	if inventory == null or not rows.has(item_id) or rows[item_id].kind != "equipment":
		return false
	if inventory.equipped(String(rows[item_id].slot)) == item_id:
		return true
	var attrs := _attributes()
	return attrs != null and inventory.equip(item_id, attrs)


## Empties a gear slot (the weapon slot cannot be emptied in the playtest picker but may be here).
func unequip(slot: StringName) -> bool:
	if inventory == null or inventory.equipped(String(slot)) == &"":
		return false
	var attrs := _attributes()
	return attrs != null and inventory.unequip(String(slot), attrs)


## Wears every gear piece of one set (e.g. &"warrior_30"). The weapon and cosmetics stay.
func wear_set(look: StringName) -> bool:
	if not _sets.has(look):
		return false
	var ok := true
	for slot in GEAR_SLOTS:
		var id := StringName("%s_%s" % [look, slot])
		if rows.has(id):
			ok = equip(id) and ok
	for slot in COSMETIC_SLOTS:
		set_cosmetic(slot, look)
	# Models that only know whole outfits still show the set.
	var ev := visuals()
	if ev != null and not ev.has_method("set_piece") and ev.has_method("set_outfit"):
		ev.call("set_outfit", look)
	return ok


## Hair or effect look: &"" or a set look id. Visual only, no stats.
func set_cosmetic(slot: StringName, look: StringName) -> bool:
	if not COSMETIC_SLOTS.has(slot) or (look != &"" and not _sets.has(look)):
		return false
	cosmetics[slot] = look
	_show(slot, look)
	return true


func _attributes() -> RefCounted:
	var actor := get_parent().get_node_or_null("CombatActor")
	return actor.get("attributes") if actor != null else null


func visuals() -> Node:
	var v := get_parent().get_node_or_null("MeshInstance3D/Visual")
	return v.call("equipment_visuals") if v != null and v.has_method("equipment_visuals") else null


func _apply_visuals() -> void:
	for slot in GEAR_SLOTS:
		var id := inventory.equipped(String(slot))
		_show(slot, StringName(rows[id].get("look", "")) if id != &"" else &"", id)
	var weapon := inventory.equipped("hands")
	_show(&"hands", weapon)


## Tells EquipmentVisuals about one slot when it changed. signal_value defaults to value.
func _show(slot: StringName, value: StringName, signal_value: Variant = null) -> void:
	var report: StringName = value if signal_value == null else signal_value
	if _shown.get(slot) == report:
		return
	_shown[slot] = report
	var ev := visuals()
	if ev != null:
		if slot == &"hands":
			if value != &"":
				ev.call("set_weapon", value)
		elif ev.has_method("set_piece"):
			var target := visual_slot(slot)
			if target != &"":
				ev.call("set_piece", target, value)
	equipment_changed.emit(slot, report)


## WP-A.2c migration: the slot the model shows a game slot in. Models that only know the WP-A.2b v1 slots
## (hair, head, top, arms, belt, bottom, legs, cape, effect) get head_1 as head and shins as legs; slots
## they lack are skipped. &"" = not shown.
func visual_slot(slot: StringName) -> StringName:
	var ev := visuals()
	if ev == null or not ev.has_method("list_slots"):
		return slot
	var known: Array = ev.call("list_slots")
	if known.has(slot):
		return slot
	var legacy: StringName = LEGACY_VISUAL_SLOTS.get(slot, &"")
	return legacy if known.has(legacy) else &""
