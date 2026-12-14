## Minimal inventory + equipment (WP-3.6 core half). item@1 defs: equipment (slot, armor, attribute
## modifiers) or consumable (effect.heal_hp). Equipped items leave the bag; their modifiers go to
## CharacterAttributes.set_modifier("equip:<slot>", ...) and their armor to equipment_armor(),
## which the caller adds to derived armor for CombatContext.defender_armor (docs/13).
class_name Inventory
extends RefCounted

const ATTR_IDS := ["PWR", "SPD", "END", "FOC", "MND", "KNO", "DEX", "INS"]
## hands = weapon; the rest are warrior gear pieces that mix and match (WP-A.2b, owner paper-doll reference).
const SLOTS := ["hands", "head_1", "head_2", "face_1", "face_2", "neck", "top", "arms", "bottom", "cape", "belt", "feet", "shins", "knees", "acc_1", "acc_2", "yant"]

signal changed

var _defs := {}       # item id -> item@1 row
var _bag := {}        # item id -> count
var _equipped := {}   # slot -> item id
var _capacity: int = 0

## capacity = number of distinct item stacks the bag can hold (draft, from data).
func setup(rows: Array, capacity: int) -> bool:
	if not _defs.is_empty() or rows.is_empty() or capacity < 1: return false
	var defs := {}
	for row in rows:
		if not valid_def(row) or defs.has(row.id): return false
		defs[StringName(row.id)] = row.duplicate(true)
	_defs = defs
	_capacity = capacity
	return true

func count(item_id: StringName) -> int:
	return _bag.get(item_id, 0)

## All-or-nothing: false if unknown, over the stack limit or no room for a new stack.
func add(item_id: StringName, amount: int = 1) -> bool:
	if not _defs.has(item_id) or amount <= 0: return false
	var total := count(item_id) + amount
	if total > int(_defs[item_id].stack): return false
	if not _bag.has(item_id) and _bag.size() >= _capacity: return false
	_bag[item_id] = total
	changed.emit()
	return true

func remove(item_id: StringName, amount: int = 1) -> bool:
	if amount <= 0 or count(item_id) < amount: return false
	_bag[item_id] -= amount
	if _bag[item_id] == 0: _bag.erase(item_id)
	changed.emit()
	return true

## Uses one consumable on `resources` (ActorResources). Nothing is spent if the effect fails
## (dead actor, or already at full HP).
func use(item_id: StringName, resources: ActorResources) -> bool:
	if count(item_id) < 1 or resources == null or _defs[item_id].kind != "consumable": return false
	var heal := int(_defs[item_id].effect.heal_hp)
	if resources.dead or resources.current(&"hp") >= resources.maximum(&"hp"): return false
	if not resources.heal(heal): return false
	return remove(item_id)

## Equips from the bag; a previously equipped item goes back to the bag (fails if it cannot).
func equip(item_id: StringName, attrs: RefCounted) -> bool:
	if count(item_id) < 1 or attrs == null or _defs[item_id].kind != "equipment": return false
	var slot: String = _defs[item_id].slot
	var old: StringName = _equipped.get(slot, &"")
	if old != &"" and not _bag.has(old) and _bag.size() >= _capacity and count(item_id) > 1: return false
	if not attrs.set_modifier("equip:" + slot, _modifiers(item_id)): return false
	_bag[item_id] -= 1
	if _bag[item_id] == 0: _bag.erase(item_id)
	if old != &"": _bag[old] = count(old) + 1
	_equipped[slot] = item_id
	changed.emit()
	return true

func unequip(slot: String, attrs: RefCounted) -> bool:
	if not _equipped.has(slot) or attrs == null: return false
	var item: StringName = _equipped[slot]
	if not _bag.has(item) and _bag.size() >= _capacity: return false
	attrs.remove_modifier("equip:" + slot)
	_equipped.erase(slot)
	_bag[item] = count(item) + 1
	changed.emit()
	return true

func equipped(slot: String) -> StringName:
	return _equipped.get(slot, &"")

func equipment_armor() -> int:
	var total := 0
	for slot in _equipped: total += int(_defs[_equipped[slot]].get("armor", 0))
	return total

## Weapon family of the item in "hands" (for CombatContext.weapon_id); &"" when empty.
func hand_weapon() -> StringName:
	return StringName(_defs[_equipped.hands].weapon) if _equipped.has("hands") else &""

## SaveGame v2 block "inventory": {"bag": {id: count}, "equipped": {slot: id}}.
func save_data() -> Dictionary:
	var bag := {}
	for id in _bag: bag[String(id)] = _bag[id]
	var eq := {}
	for slot in _equipped: eq[slot] = String(_equipped[slot])
	return {"bag": bag, "equipped": eq}

## Atomic; re-applies equipment modifiers on `attrs` only after everything validated. No signals.
func load_data(data: Dictionary, attrs: RefCounted) -> bool:
	data = migrate_save(data)
	if _defs.is_empty() or attrs == null or not data.get("bag") is Dictionary or not data.get("equipped") is Dictionary: return false
	var bag := {}
	for key in data.bag:
		var n: Variant = data.bag[key]
		if not key is String or not _defs.has(StringName(key)): return false
		if not WeaponDef.numeric(n) or floor(n) != n or n < 1 or n > _defs[StringName(key)].stack: return false
		bag[StringName(key)] = int(n)
	if bag.size() > _capacity: return false
	var eq := {}
	for slot in data.equipped:
		var item: Variant = data.equipped[slot]
		if not slot in SLOTS or not item is String or not _defs.has(StringName(item)): return false
		var row: Dictionary = _defs[StringName(item)]
		if row.kind != "equipment" or row.slot != slot: return false
		eq[slot] = StringName(item)
	for slot in SLOTS: attrs.remove_modifier("equip:" + slot)
	_bag = bag
	_equipped = eq
	for slot in _equipped: attrs.set_modifier("equip:" + slot, _modifiers(_equipped[slot]))
	return true

## WP-A.2c: saves from the WP-A.2b v1 picker used slots "head" and "legs" (items warrior_<lv>_head/_legs).
## They become "head_1" and "shins". Returns a migrated copy; other data passes through unchanged.
const MIGRATED_SLOTS := {"head": "head_1", "legs": "shins"}

static func migrate_save(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	if out.get("bag") is Dictionary:
		var bag := {}
		for key in out.bag:
			bag[_migrate_item(key)] = out.bag[key]
		out.bag = bag
	if out.get("equipped") is Dictionary:
		var eq := {}
		for slot in out.equipped:
			var item: Variant = out.equipped[slot]
			eq[MIGRATED_SLOTS.get(slot, slot) if slot is String else slot] = _migrate_item(item)
		out.equipped = eq
	return out

static func _migrate_item(item: Variant) -> Variant:
	if not item is String:
		return item
	for old in MIGRATED_SLOTS:
		if item.begins_with("warrior_") and item.ends_with("_" + old):
			return item.trim_suffix("_" + old) + "_" + MIGRATED_SLOTS[old]
	return item

func _modifiers(item_id: StringName) -> Dictionary:
	var out := {}
	var mods: Dictionary = _defs[item_id].get("modifiers", {})
	for id in mods: out[id] = int(mods[id])
	return out

## item@1 (new, WP-3.6): equipment needs slot in SLOTS, weapon id, armor >= 0, integer attribute
## modifiers; consumable needs effect.heal_hp > 0. stack >= 1 (equipment stack 1).
static func valid_def(row: Variant) -> bool:
	if not row is Dictionary or row.get("schema") != "item@1": return false
	if not row.get("id") is String or row.id.is_empty() or not row.get("label_key") is String: return false
	var stack: Variant = row.get("stack")
	if not WeaponDef.numeric(stack) or stack < 1 or floor(stack) != stack: return false
	match row.get("kind"):
		"equipment":
			if stack != 1 or not row.get("slot") in SLOTS: return false
			# hands items name their weapon family; other slots carry no weapon (WP-A.2b).
			if (row.slot == "hands") != row.has("weapon"): return false
			if row.has("weapon") and (not row.weapon is String or row.weapon.is_empty()): return false
			# Optional "look": the visual id the model shows for this item (e.g. a tier "warrior_30").
			if row.has("look") and (not row.look is String or row.look.is_empty()): return false
			var armor: Variant = row.get("armor", 0)
			if not WeaponDef.numeric(armor) or armor < 0 or floor(armor) != armor: return false
			var mods: Variant = row.get("modifiers", {})
			if not mods is Dictionary: return false
			for id in mods:
				if not id in ATTR_IDS or not WeaponDef.numeric(mods[id]) or floor(mods[id]) != mods[id]: return false
			return true
		"consumable":
			var effect: Variant = row.get("effect")
			if not effect is Dictionary or effect.size() != 1: return false
			var heal: Variant = effect.get("heal_hp")
			return WeaponDef.numeric(heal) and heal > 0 and floor(heal) == heal
	return false
