## Minimal inventory + equipment (WP-3.6 core half). item@1 defs: equipment (slot, armor, attribute
## modifiers) or consumable (effect.heal_hp). Equipped items leave the bag; their modifiers go to
## CharacterAttributes.set_modifier("equip:<slot>", ...) and their armor to equipment_armor(),
## which the caller adds to derived armor for CombatContext.defender_armor (docs/13).
class_name Inventory
extends RefCounted

const ATTR_IDS := ["PWR", "SPD", "END", "FOC", "MND", "KNO", "DEX", "INS"]
const SLOTS := ["hands", "offhand", "head", "top", "bottom", "cape", "feet"]
## Attribute modifier id of the set bonus (WP-A.2c).
const SET_BONUS_MOD := "equip:set_bonus"

signal changed

var _defs := {}       # item id -> item@1 row
var _bag := {}        # item id -> count
var _equipped := {}   # slot -> item id
var _capacity: int = 0
var _set_rules := {}  # set_bonus@1 row, or {} for no set bonus
var _set_bonus := {}  # {"look": id, "pieces": n, "modifiers": {}} currently applied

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
	if _bag.size() > _capacity: return false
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
	# Two-handed rule (WP-A.2c): no off-hand while a two-handed weapon is held.
	if slot == "offhand" and is_two_handed(equipped("hands")): return false
	var old: StringName = _equipped.get(slot, &"")
	var drop_offhand: StringName = equipped("offhand") if slot == "hands" and is_two_handed(item_id) else &""
	# Room check: items going back to the bag that need a new stack, minus the stack freed by item_id.
	var new_stacks := 0
	for back in [old, drop_offhand]:
		if back != &"" and not _bag.has(back): new_stacks += 1
	var freed := 1 if count(item_id) == 1 else 0
	if _bag.size() - freed + new_stacks > maxi(_capacity, _bag.size()): return false
	if not attrs.set_modifier("equip:" + slot, _modifiers(item_id)): return false
	_bag[item_id] -= 1
	if _bag[item_id] == 0: _bag.erase(item_id)
	if old != &"": _bag[old] = count(old) + 1
	if drop_offhand != &"":
		attrs.remove_modifier("equip:offhand")
		_equipped.erase("offhand")
		_bag[drop_offhand] = count(drop_offhand) + 1
	_equipped[slot] = item_id
	_apply_set_bonus(attrs)
	changed.emit()
	return true

func unequip(slot: String, attrs: RefCounted) -> bool:
	if not _equipped.has(slot) or attrs == null: return false
	var item: StringName = _equipped[slot]
	# Over capacity (legacy overflow) a new stack never enters; only equip, discard and swaps free room.
	if not _bag.has(item) and _bag.size() >= _capacity: return false
	attrs.remove_modifier("equip:" + slot)
	_equipped.erase(slot)
	_bag[item] = count(item) + 1
	_apply_set_bonus(attrs)
	changed.emit()
	return true

func is_two_handed(item_id: StringName) -> bool:
	return _defs.has(item_id) and _defs[item_id].get("two_handed", false) == true

func look_of(item_id: StringName) -> StringName:
	return StringName(_defs[item_id].get("look", "")) if _defs.has(item_id) else &""

func def(item_id: StringName) -> Dictionary:
	return _defs.get(item_id, {}).duplicate(true)

# --- Set bonus (WP-A.2c) ---------------------------------------------------------------------------

## rules: set_bonus@1 {"schema", "thresholds": {"2": {attr: n}, "4": {...}, "6": {...}}, optional
## "exclude_slots" and "exclude_looks" (string arrays)}. Once only.
func setup_set_bonus(rules: Variant) -> bool:
	if not _set_rules.is_empty() or not set_rules_valid(rules): return false
	_set_rules = rules.duplicate(true)
	return true

static func set_rules_valid(r: Variant) -> bool:
	if not r is Dictionary or r.get("schema") != "set_bonus@1" or not r.get("thresholds") is Dictionary: return false
	if r.thresholds.is_empty(): return false
	for key in ["exclude_slots", "exclude_looks"]:
		if r.has(key):
			if not r[key] is Array: return false
			for id in r[key]:
				if not id is String or id.is_empty(): return false
	for key in r.thresholds:
		if not key is String or not key.is_valid_int() or int(key) < 2: return false
		var mods: Variant = r.thresholds[key]
		if not mods is Dictionary or mods.is_empty(): return false
		for id in mods:
			if not id in ATTR_IDS or not WeaponDef.numeric(mods[id]) or floor(mods[id]) != mods[id]: return false
	return true

## Real (equipped) pieces per look, e.g. {"warrior_50": 4}. Weapons and items without a look do not count,
## nor slots or looks the set_bonus@1 row excludes (C-20: "exclude_slots": ["feet"], "exclude_looks").
func set_counts() -> Dictionary:
	var out := {}
	for slot in _equipped:
		if slot in _set_rules.get("exclude_slots", []): continue
		var look := look_of(_equipped[slot])
		if look != &"" and not String(look) in _set_rules.get("exclude_looks", []): out[look] = out.get(look, 0) + 1
	return out

## The applied bonus: {"look", "pieces", "threshold", "modifiers"} or {} when none.
## Only the look with the most pieces counts (ties: the look that sorts last, e.g. the higher tier id).
func set_bonus() -> Dictionary:
	return _set_bonus.duplicate(true)

func _apply_set_bonus(attrs: RefCounted) -> void:
	if _set_rules.is_empty(): return
	var counts := set_counts()
	var best: StringName = &""
	for look in counts:
		if best == &"" or counts[look] > counts[best] or (counts[look] == counts[best] and String(look) > String(best)): best = look
	var reached := 0
	if best != &"":
		for key in _set_rules.thresholds:
			if counts[best] >= int(key) and int(key) > reached: reached = int(key)
	if reached == 0:
		_set_bonus = {}
		attrs.remove_modifier(SET_BONUS_MOD)
		return
	var mods := {}
	for id in _set_rules.thresholds[str(reached)]: mods[id] = int(_set_rules.thresholds[str(reached)][id])
	_set_bonus = {"look": String(best), "pieces": counts[best], "threshold": reached, "modifiers": mods}
	attrs.set_modifier(SET_BONUS_MOD, mods)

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
	var state := {"bag": bag, "equipped": eq}
	if bag.size() > _capacity: state["legacy_excess"] = bag.size() - _capacity
	return state

## Atomic; re-applies equipment modifiers on `attrs` only after everything validated. No signals.
func load_data(data: Dictionary, attrs: RefCounted) -> bool:
	var original_count := 0
	var legacy := false
	if data.get("bag") is Dictionary:
		for id in data.bag:
			if _legacy_slot(id) not in RETIRED: original_count += 1
	if data.get("equipped") is Dictionary:
		for slot in OLD_HEAD:
			if data.equipped.has(slot): legacy = true
	data = migrate_save(data)
	if _defs.is_empty() or attrs == null or not data.get("bag") is Dictionary or not data.get("equipped") is Dictionary: return false
	var bag := {}
	for key in data.bag:
		var n: Variant = data.bag[key]
		if not key is String or not _defs.has(StringName(key)): return false
		if not WeaponDef.numeric(n) or floor(n) != n or n < 1 or n > _defs[StringName(key)].stack: return false
		bag[StringName(key)] = int(n)
	# Legacy helmets can temporarily push a full bag over capacity.
	if bag.size() > _capacity:
		var excess := bag.size() - _capacity
		if legacy:
			if original_count > _capacity or excess > OLD_HEAD.size() - 1: return false
		elif data.get("legacy_excess") != excess or excess > OLD_HEAD.size() - 1 + SLOTS.size() - data.equipped.size():
			return false
	var eq := {}
	for slot in data.equipped:
		var item: Variant = data.equipped[slot]
		if not slot in SLOTS or not item is String or not _defs.has(StringName(item)): return false
		var row: Dictionary = _defs[StringName(item)]
		if row.kind != "equipment" or row.slot != slot: return false
		eq[slot] = StringName(item)
	if eq.has("offhand") and eq.has("hands") and _defs[eq.hands].get("two_handed", false) == true: return false
	for slot in SLOTS: attrs.remove_modifier("equip:" + slot)
	attrs.remove_modifier(SET_BONUS_MOD)
	_bag = bag
	_equipped = eq
	for slot in _equipped: attrs.set_modifier("equip:" + slot, _modifiers(_equipped[slot]))
	_apply_set_bonus(attrs)
	return true

const OLD_HEAD := ["head_1", "head_2", "mongkhon"]
const RETIRED := ["legs", "face_1", "face_2", "neck", "back", "arms", "prajiad", "gloves",
	"wrist", "shins", "knees", "ankle", "feet", "acc_1", "acc_2", "yant", "amulet", "belt", "effect"]

static func _legacy_slot(id: Variant) -> String:
	if not id is String or not id.begins_with("warrior_"): return ""
	var parts: PackedStringArray = id.split("_", true, 2)
	if parts.size() != 3 or not parts[1].is_valid_int(): return ""
	var tier := int(parts[1])
	if tier < 10 or tier > 100 or tier % 10 != 0 or str(tier) != parts[1]: return ""
	return parts[2]

static func migrate_save(data: Dictionary) -> Dictionary:
	var result := data.duplicate(true)
	if not result.get("equipped") is Dictionary or not result.get("bag") is Dictionary: return result
	var gear: Dictionary = result.equipped
	var bag: Dictionary = result.bag
	for slot in RETIRED:
		if _legacy_slot(gear.get(slot)) == slot: gear.erase(slot)
	for id in bag.keys():
		var slot := _legacy_slot(id)
		if slot in RETIRED:
			bag.erase(id)
		elif slot in OLD_HEAD and bag[id] == 1:
			var target: String = id.trim_suffix(slot) + "head"
			if not bag.has(target): bag[target] = 1
			bag.erase(id)
	for slot in OLD_HEAD:
		if not gear.has(slot): continue
		var id: Variant = gear[slot]
		if _legacy_slot(id) != slot: continue
		var target: String = id.trim_suffix(slot) + "head"
		gear.erase(slot)
		if not gear.has("head"): gear.head = target
		if gear.head == target:
			if bag.get(target) == 1: bag.erase(target)
		elif not bag.has(target):
			bag[target] = 1
	return result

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
			# Optional "two_handed": true on hands items only (WP-A.2c): wearing one removes the off-hand.
			if row.has("two_handed") and (row.slot != "hands" or not row.two_handed is bool): return false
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
