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
	check(rows.size() == 3 and capacity == 20, "data: 2 wraps + 1 potion, capacity 20")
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

	# Schema.
	var base: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == "hand_wraps_basic")[0]
	var potion: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == "potion_heal_small")[0]
	for item in [[base, "stack", 2], [base, "slot", "feet"], [base, "armor", -1], [base, "modifiers", {"LUK":1}],
			[base, "modifiers", {"PWR":1.5}], [base, "kind", "trinket"], [potion, "effect", {"heal_hp":0}],
			[potion, "effect", {"heal_hp":5, "heal_mp":5}], [potion, "stack", 0], [base, "schema", "item@2"]]:
		var row: Dictionary = item[0].duplicate(true)
		row[item[1]] = item[2]
		check(not Inventory.valid_def(row), "reject %s=%s" % [item[1], item[2]])
	check(not Inventory.new().setup(rows, 0) and not Inventory.new().setup([base, base], 5), "bad setup")

	events.free()
	print("Inventory failures: ", failures)
	quit(1 if failures else 0)
