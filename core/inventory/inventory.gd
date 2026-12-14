## Minimal inventory + equipment (WP-3.6 core half). item@1 defs: equipment (slot, armor, attribute
## modifiers) or consumable (effect.heal_hp and/or effect.apply_status, WP-V.13 food buffs). Equipped items leave the bag; their modifiers go to
## CharacterAttributes.set_modifier("equip:<slot>", ...) and their armor to equipment_armor(),
## which the caller adds to derived armor for CombatContext.defender_armor (docs/13).
class_name Inventory
extends RefCounted

const ATTR_IDS := ["PWR", "SPD", "END", "FOC", "MND", "KNO", "DEX", "INS"]
const SLOTS := ["hands"]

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

## Uses one consumable on `resources` (ActorResources). Nothing is spent if no part of the effect
## works (dead actor, already at full HP with nothing else to give, or the status is refused).
## WP-V.13: effect.apply_status needs `effects` (the actor's EffectManager); food can be eaten at full HP
## for its buff, and its heal part is then skipped.
func use(item_id: StringName, resources: ActorResources, effects: RefCounted = null) -> bool:
	if count(item_id) < 1 or resources == null or _defs[item_id].kind != "consumable": return false
	if resources.dead: return false
	var effect: Dictionary = _defs[item_id].effect
	var status: StringName = StringName(effect.get("apply_status", ""))
	if status != &"" and (effects == null or not effects.has_method("apply")): return false
	var heal := int(effect.get("heal_hp", 0))
	var can_heal := heal > 0 and resources.current(&"hp") < resources.maximum(&"hp")
	var worked := false
	if status != &"": worked = effects.apply(status, StringName("item:" + item_id))
	if can_heal and resources.heal(heal): worked = true
	if not worked: return false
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

func _modifiers(item_id: StringName) -> Dictionary:
	var out := {}
	var mods: Dictionary = _defs[item_id].get("modifiers", {})
	for id in mods: out[id] = int(mods[id])
	return out

## item@1 (new, WP-3.6): equipment needs slot in SLOTS, weapon id, armor >= 0, integer attribute
## modifiers; consumable needs effect with heal_hp > 0 (integer) and/or apply_status (status@1 id), and no
## other keys (WP-V.13). stack >= 1 (equipment stack 1).
static func valid_def(row: Variant) -> bool:
	if not row is Dictionary or row.get("schema") != "item@1": return false
	if not row.get("id") is String or row.id.is_empty() or not row.get("label_key") is String: return false
	var stack: Variant = row.get("stack")
	if not WeaponDef.numeric(stack) or stack < 1 or floor(stack) != stack: return false
	match row.get("kind"):
		"equipment":
			if stack != 1 or not row.get("slot") in SLOTS or not row.get("weapon") is String: return false
			var armor: Variant = row.get("armor", 0)
			if not WeaponDef.numeric(armor) or armor < 0 or floor(armor) != armor: return false
			var mods: Variant = row.get("modifiers", {})
			if not mods is Dictionary: return false
			for id in mods:
				if not id in ATTR_IDS or not WeaponDef.numeric(mods[id]) or floor(mods[id]) != mods[id]: return false
			return true
		"consumable":
			var effect: Variant = row.get("effect")
			if not effect is Dictionary or effect.is_empty(): return false
			for key in effect:
				if not key in ["heal_hp", "apply_status"]: return false
			if effect.has("heal_hp"):
				var heal: Variant = effect.heal_hp
				if not WeaponDef.numeric(heal) or heal <= 0 or floor(heal) != heal: return false
			if effect.has("apply_status") and (not effect.apply_status is String or effect.apply_status.is_empty()): return false
			return true
	return false
