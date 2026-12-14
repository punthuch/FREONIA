## WP-3.6 core: two hand wraps + one potion; equip modifiers/armor, potion heal, atomic save/load.
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const Model = preload("res://core/attributes/character_attributes.gd")
const Stats = preload("res://core/attributes/derived_stats.gd")
const BASIC := &"hand_wraps_basic"
const STRONG := &"hand_wraps_reinforced"
const POTION := &"potion_heal_small"

var failures := 0
var events := Bus.new()
var rows: Array = []
var capacity := 0

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func bag() -> Inventory:
	var inv := Inventory.new()
	check(inv.setup(rows, capacity), "setup")
	return inv

func _initialize() -> void:
	for file in DirAccess.get_files_at("res://data/defs/items"):
		if file.ends_with(".json"): rows.append(JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/items/" + file)))
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/inventory_rules.json"))
	capacity = int(rules.capacity)
	check(rows.size() == 166 and capacity == 20, "data: 5 hand items, 160 warrior pieces, 1 potion; capacity 20")
	for row in rows: check(Inventory.valid_def(row), "valid " + row.id)

	var attrs := Model.new()
	var inv := bag()
	check(not inv.setup(rows, capacity), "setup once")
	# Stacks and capacity.
	check(inv.add(POTION, 20) and not inv.add(POTION) and inv.count(POTION) == 20, "potion stack 20")
	check(inv.add(BASIC) and not inv.add(BASIC) and inv.add(STRONG), "equipment stack 1")
	check(not inv.add(&"missing") and not inv.add(POTION, 0) and not inv.remove(POTION, 21), "bad add/remove")
	check(inv.remove(POTION, 19) and inv.count(POTION) == 1, "remove")

	# Equip: modifiers through CharacterAttributes, armor for the context.
	check(attrs.effective("PWR") == 10, "base PWR")
	check(inv.equip(BASIC, attrs) and inv.equipped("hands") == BASIC and inv.count(BASIC) == 0, "equip basic")
	check(attrs.effective("PWR") == 11 and inv.equipment_armor() == 1 and inv.hand_weapon() == &"muay", "basic bonuses")
	check(inv.equip(STRONG, attrs) and inv.count(BASIC) == 1 and inv.count(STRONG) == 0, "swap returns old to bag")
	check(attrs.effective("PWR") == 12 and attrs.effective("END") == 11 and inv.equipment_armor() == 3, "no stacking of both wraps")
	var armor: int = Stats.calculate(attrs.snapshot()).armor + inv.equipment_armor()
	check(armor == 5 + 3, "derived 5 + equipment 3")
	check(not inv.equip(POTION, attrs) and not inv.equip(STRONG, attrs), "cannot equip potion or missing item")
	check(inv.unequip("hands", attrs) and attrs.effective("PWR") == 10 and inv.equipment_armor() == 0, "unequip")
	check(not inv.unequip("hands", attrs) and inv.hand_weapon() == &"", "nothing to unequip")

	# Potion: heals, consumed only when it works.
	var res := ActorResources.new()
	check(res.setup(&"p", Stats.calculate(attrs.snapshot()), {"regen_per_sec":{"hp":0,"mp":0,"sta":0},
		"resource_step":0.1, "sta_regen_delay":1.0}, events), "resources")
	check(not inv.use(POTION, res) and inv.count(POTION) == 1, "full HP: not used")
	res.take_damage(100)
	check(inv.use(POTION, res) and res.current(&"hp") == 140 and inv.count(POTION) == 0, "heal 50, consumed")
	check(not inv.use(POTION, res), "none left")
	inv.add(POTION)
	res.take_damage(1000)
	check(not inv.use(POTION, res) and inv.count(POTION) == 1, "dead: not used")
	check(not inv.use(BASIC, res), "wraps are not consumable")

	# Save / atomic load re-applies equipment.
	inv.equip(BASIC, attrs)
	var saved := inv.save_data()
	check(saved == {"bag":{"hand_wraps_reinforced":1, "potion_heal_small":1}, "equipped":{"hands":"hand_wraps_basic"}}, "save shape")
	var attrs2 := Model.new()
	var copy := bag()
	check(copy.load_data(JSON.parse_string(JSON.stringify(saved)), attrs2) and copy.save_data() == saved, "round trip")
	check(attrs2.effective("PWR") == 11 and copy.equipment_armor() == 1, "modifiers re-applied")
	for bad in [{"bag":{"x":1}, "equipped":{}}, {"bag":{"potion_heal_small":21}, "equipped":{}},
			{"bag":{"hand_wraps_basic":2}, "equipped":{}}, {"bag":{}, "equipped":{"hands":"potion_heal_small"}},
			{"bag":{}, "equipped":{"feet":"hand_wraps_basic"}}, {"bag":{"potion_heal_small":0.5}, "equipped":{}}, {"bag":{}}]:
		check(not copy.load_data(bad, attrs2) and copy.save_data() == saved and attrs2.effective("PWR") == 11, "reject %s" % bad)

	# Capacity of distinct stacks.
	var tiny := Inventory.new()
	check(tiny.setup(rows, 1) and tiny.add(POTION) and not tiny.add(BASIC), "capacity 1")
	tiny.remove(POTION)
	check(tiny.add(BASIC) and tiny.equip(BASIC, attrs2) and tiny.add(STRONG), "equipping frees the stack")
	check(tiny.add(POTION) == false and tiny.equip(STRONG, attrs2) and tiny.count(BASIC) == 1, "swap into freed stack")

	# WP-A.2b: gear pieces mix and match; the weapon is independent.
	var attrs3 := Model.new()
	var wear := bag()
	for id in [&"warrior_10_top", &"warrior_50_top", &"warrior_90_cape", &"sword_single", BASIC]: check(wear.add(id), "add " + id)
	check(wear.equip(&"warrior_50_top", attrs3) and wear.equip(&"warrior_90_cape", attrs3) and wear.equip(&"sword_single", attrs3), "mixed tiers + weapon")
	check(wear.equipped("top") == &"warrior_50_top" and wear.equipped("cape") == &"warrior_90_cape" and wear.equipped("hands") == &"sword_single", "three slots worn")
	check(wear.hand_weapon() == &"sword_single" and wear.equipment_armor() == 5 + 3, "weapon family; top 5 + cape 3 armor")
	check(attrs3.effective("END") == 12 and attrs3.effective("PWR") == 12, "top END +2, sword PWR +2")
	check(wear.equip(&"warrior_10_top", attrs3) and wear.equipped("cape") == &"warrior_90_cape" and wear.equipped("hands") == &"sword_single", "top swap keeps the rest")
	check(wear.equip(BASIC, attrs3) and wear.equipped("top") == &"warrior_10_top", "weapon swap keeps gear")
	check(attrs3.effective("END") == 10 and wear.count(&"warrior_50_top") == 1, "old top back in bag")
	check(wear.unequip("cape", attrs3) and wear.equipped("cape") == &"", "unequip one piece")
	var saved3 := wear.save_data()
	var attrs4 := Model.new()
	var copy3 := bag()
	check(copy3.load_data(JSON.parse_string(JSON.stringify(saved3)), attrs4) and copy3.equipped("top") == &"warrior_10_top", "gear saves")
	for lv in range(10, 101, 10):
		for slot in ["head_1", "head_2", "face_1", "face_2", "neck", "top", "arms", "bottom", "cape", "belt", "feet", "shins", "knees", "acc_1", "acc_2", "yant"]:
			var id := "warrior_%d_%s" % [lv, slot]
			check(rows.any(func(r: Dictionary) -> bool: return r.id == id and r.slot == slot and r.look == "warrior_%d" % lv), "piece " + id)

	# WP-A.2c: v1 saves (head/legs) migrate to head_1/shins.
	var old_save := {"bag": {"warrior_30_head": 1, "potion_heal_small": 2}, "equipped": {"head": "warrior_50_head", "legs": "warrior_20_legs", "hands": "hand_wraps_basic"}}
	var migrated := Inventory.migrate_save(old_save)
	check(migrated.equipped == {"head_1": "warrior_50_head_1", "shins": "warrior_20_shins", "hands": "hand_wraps_basic"}, "migrate equipped")
	check(migrated.bag.has("warrior_30_head_1") and migrated.bag.potion_heal_small == 2, "migrate bag")
	check(old_save.equipped.has("head"), "migration does not change the input")
	var attrs5 := Model.new()
	var mig := bag()
	check(mig.load_data(old_save, attrs5) and mig.equipped("head_1") == &"warrior_50_head_1" and mig.equipped("shins") == &"warrior_20_shins", "v1 save loads")

	# Schema.
	var base: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == "hand_wraps_basic")[0]
	var potion: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == "potion_heal_small")[0]
	for item in [[base, "stack", 2], [base, "slot", "feet"], [base, "armor", -1], [base, "modifiers", {"LUK":1}],
			[base, "modifiers", {"PWR":1.5}], [base, "kind", "trinket"], [potion, "effect", {"heal_hp":0}],
			[potion, "effect", {"heal_hp":5, "heal_mp":5}], [potion, "stack", 0], [base, "schema", "item@2"],
			[base, "weapon", ""], [base, "weapon", 3], [base, "slot", "top"], [base, "look", 1]]:
		var row: Dictionary = item[0].duplicate(true)
		row[item[1]] = item[2]
		check(not Inventory.valid_def(row), "reject %s=%s" % [item[1], item[2]])
	var garb: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == "warrior_10_top")[0].duplicate(true)
	var bad_look: Dictionary = garb.duplicate(true)
	bad_look.look = ""
	check(not Inventory.valid_def(bad_look), "reject empty look")
	garb.weapon = "muay"
	check(not Inventory.valid_def(garb), "reject body item with a weapon")
	var wraps: Dictionary = base.duplicate(true)
	wraps.erase("weapon")
	check(not Inventory.valid_def(wraps), "reject hands item without a weapon")
	check(not Inventory.new().setup(rows, 0) and not Inventory.new().setup([base, base], 5), "bad setup")

	events.free()
	print("Inventory failures: ", failures)
	quit(1 if failures else 0)
