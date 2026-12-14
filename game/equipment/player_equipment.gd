## WP-A.2b/A.2c: the player's Inventory and Wardrobe in the arena, linked to the warrior's look.
## Gear pieces (23 slots, docs/wp/WP-A.2c-wardrobe.md), the main weapon and the off-hand are item@1 rows:
## equipping goes through core Inventory (stats as "equip:<slot>" modifiers, armor, set bonus), then the
## model's EquipmentVisuals shows it: gear → set_piece(slot, look), where look = the Wardrobe's fashion look
## or the item's look, &"" when hidden; hands → set_weapon(id); offhand → set_offhand(id); then dye
## (set_dye) and appearance (set_appearance) when the model supports them. Hair and effect are looks only.
## Playtest: the bag starts with one of every equipment item, wearing the warrior_10 set and hand wraps.
class_name PlayerEquipment
extends Node

const ITEMS_DIR := "res://data/defs/items"
const RULES_PATH := "res://data/defs/rules/inventory_rules.json"
const WARDROBE_RULES := "res://data/defs/rules/wardrobe_rules.json"
const SET_BONUS_RULES := "res://data/defs/rules/set_bonus_rules.json"
## C-06: clothes earned in play (item_rewards@1); they start outside the bag.
const REWARDS_PATH := "res://data/defs/rules/item_rewards.json"
## Every gear piece slot of core Inventory (WP-A.2c: 23), i.e. all but the main and off hand.
const GEAR_SLOTS: Array[StringName] = [&"head_1", &"head_2", &"mongkhon", &"face_1", &"face_2", &"neck", &"back", &"cape",
	&"top", &"arms", &"prajiad", &"gloves", &"wrist", &"bottom", &"belt", &"shins", &"knees", &"ankle", &"feet",
	&"acc_1", &"acc_2", &"yant", &"amulet"]
## Old (WP-A.2b v1) slot -> new slot, for saves and for v1 models (reverse lookup in visual_slot).
const MIGRATED_SLOTS := {&"head": &"head_1", &"legs": &"shins"}
const LEGACY_VISUAL_SLOTS := {&"head_1": &"head", &"shins": &"legs"}
const COSMETIC_SLOTS: Array[StringName] = [&"hair", &"effect"]
const DEFAULT_SET := &"warrior_10"
const DEFAULT_WEAPON := &"hand_wraps_basic"

## slot is a gear slot, &"hands", or a cosmetic slot; value is the item id (gear, hands) or look id (cosmetic).
signal equipment_changed(slot: StringName, value: StringName)
signal item_granted(item_id: StringName)
## What the player owns changed (an item granted, or a carried / saved bag loaded).
signal owned_changed

var inventory: Inventory
## WP-A.2c: fashion, hide, dye, appearance and saved outfits (looks only; stats stay with the real gear).
var wardrobe: Wardrobe
var rows := {}            # item id -> item@1 row
var _order: Array[StringName] = []
var _sets: Array[StringName] = []      # look ids in tier order, e.g. warrior_10 … warrior_100
var _shown := {}          # slot -> what the visuals were last told
var cosmetics := {&"hair": &"", &"effect": &""}
var reward_items := {}    # item id -> true: earned in play, not in the starting bag


func _ready() -> void:
	add_to_group(&"checkpoint")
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
	var rw: Variant = JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH)) if FileAccess.file_exists(REWARDS_PATH) else null
	if rw is Dictionary and rw.get("rewards") is Array:
		for r in rw.rewards:
			if r is Dictionary and r.get("item") is String:
				reward_items[StringName(r.item)] = true
	for row in list:
		rows[StringName(row.id)] = row
		if row.kind != "equipment":
			continue
		_order.append(StringName(row.id))
		if not reward_items.has(StringName(row.id)):
			inventory.add(StringName(row.id))
		if row.has("look") and not _sets.has(StringName(row.look)):
			_sets.append(StringName(row.look))
	_sets.sort_custom(func(a: StringName, b: StringName) -> bool: return _tier(a) < _tier(b))
	if not inventory.setup_set_bonus(JSON.parse_string(FileAccess.get_file_as_string(SET_BONUS_RULES))):
		push_error("PlayerEquipment: set bonus rules invalid")
	wardrobe = Wardrobe.new()
	if not wardrobe.setup(JSON.parse_string(FileAccess.get_file_as_string(WARDROBE_RULES)), _sets):
		push_error("PlayerEquipment: wardrobe rules invalid")
	inventory.changed.connect(_apply_visuals)
	wardrobe.changed.connect(func(_k: StringName, _key: StringName) -> void: _apply_visuals())
	_wear_defaults.call_deferred()


## WP-V.5: carried between showcase steps and restored on Retry (SceneFlow "checkpoint" group).
func checkpoint_key() -> String:
	return "player_equipment"


func checkpoint_save() -> Dictionary:
	return {"inventory": inventory.save_data(), "wardrobe": wardrobe.save_data(), "cosmetics": cosmetics.duplicate()}


func checkpoint_load(state: Dictionary) -> bool:
	if not state.get("inventory") is Dictionary or not inventory.load_data(state.inventory, _attributes()):
		return false
	if state.has("wardrobe") and not wardrobe.load_data(state.wardrobe):
		return false
	if state.get("cosmetics") is Dictionary:
		for slot in cosmetics:
			cosmetics[slot] = StringName(state.cosmetics.get(slot, cosmetics[slot]))
	_apply_visuals()
	owned_changed.emit()
	return true


func _wear_defaults() -> void:
	wear_set(DEFAULT_SET)
	equip(DEFAULT_WEAPON)


static func _tier(look: StringName) -> int:
	return String(look).get_slice("_", String(look).get_slice_count("_") - 1).to_int()


## True when the item is in the bag or worn.
func owns(item_id: StringName) -> bool:
	if inventory == null or not rows.has(item_id):
		return false
	return inventory.count(item_id) > 0 or inventory.equipped(String(rows[item_id].get("slot", ""))) == item_id


## C-06: gives an earned item once (into the bag) and wears it so it shows at once. False when the
## item is unknown or already owned.
func grant(item_id: StringName, wear := true) -> bool:
	if inventory == null or not rows.has(item_id) or owns(item_id) or not inventory.add(item_id):
		return false
	if wear and rows[item_id].kind == "equipment":
		equip(item_id)
	item_granted.emit(item_id)
	owned_changed.emit()
	return true


## Item ids for a slot (a gear slot or &"hands") that the player owns, gear by tier.
func items_for(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in _order:
		if StringName(rows[id].slot) == slot and owns(id):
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
	_apply_visuals()
	return true


func _attributes() -> RefCounted:
	var actor := get_parent().get_node_or_null("CombatActor")
	return actor.get("attributes") if actor != null else null


func visuals() -> Node:
	var v := get_parent().get_node_or_null("MeshInstance3D/Visual")
	return v.call("equipment_visuals") if v != null and v.has_method("equipment_visuals") else null


func _apply_visuals() -> void:
	if inventory == null:
		return
	for slot in GEAR_SLOTS:
		var id := inventory.equipped(String(slot))
		var gear_look := StringName(rows[id].get("look", "")) if id != &"" else &""
		_show(slot, _shown_look(slot, gear_look), id)
	for slot in COSMETIC_SLOTS:
		_show(slot, _shown_look(slot, cosmetics[slot]), cosmetics[slot])
	_show(&"hands", inventory.equipped("hands"))
	_show(&"offhand", inventory.equipped("offhand"))
	_push_dye_and_appearance()


func _shown_look(slot: StringName, gear_look: StringName) -> StringName:
	if wardrobe == null or not wardrobe.slots.has(slot):
		return gear_look
	return wardrobe.shown_look(slot, gear_look)


## Tells EquipmentVisuals about one slot when what it shows changed. signal_value (default: value) is what
## equipment_changed reports: the item id for gear, the look for hair and effect.
func _show(slot: StringName, value: StringName, signal_value: Variant = null) -> void:
	var report: StringName = value if signal_value == null else signal_value
	var key := [value, report]
	if _shown.get(slot) == key:
		return
	_shown[slot] = key
	var ev := visuals()
	if ev != null:
		if slot == &"hands":
			ev.call("set_weapon", value)
		elif slot == &"offhand":
			if ev.has_method("set_offhand"):
				ev.call("set_offhand", value)
		elif ev.has_method("set_piece"):
			var target := visual_slot(slot)
			if target != &"":
				ev.call("set_piece", target, value)
	equipment_changed.emit(slot, report)


## Dye colours and appearance ids, sent only when they changed and only if the model supports them.
func _push_dye_and_appearance() -> void:
	var ev := visuals()
	if wardrobe == null or ev == null:
		return
	if ev.has_method("set_dye"):
		for slot in wardrobe.slots:
			var target := visual_slot(slot)
			if target == &"":
				continue
			for ch in wardrobe.channels:
				var c := wardrobe.dye_color(slot, ch)
				var k := "dye:%s:%s" % [slot, ch]
				if _shown.get(k, Color(0, 0, 0, 0)) != c:
					_shown[k] = c
					ev.call("set_dye", target, ch, c)
	if ev.has_method("set_appearance"):
		for key in wardrobe.options:
			var id := wardrobe.appearance(key)
			if _shown.get("app:" + String(key)) != id:
				_shown["app:" + String(key)] = id
				ev.call("set_appearance", key, id)


# --- WP-A.2c wardrobe (looks only) ---------------------------------------------------------------

## Saves the current gear and look as outfit `index` (0..4).
func save_outfit(index: int, outfit_name: String) -> bool:
	return wardrobe != null and wardrobe.save_outfit(index, outfit_name, inventory.save_data().equipped)


## Wears outfit `index` at once: gear through the Inventory, then the look.
func apply_outfit(index: int) -> bool:
	var attrs := _attributes()
	return wardrobe != null and attrs != null and wardrobe.apply_outfit(index, inventory, attrs)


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
