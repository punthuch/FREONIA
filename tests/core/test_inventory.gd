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
	check(rows.size() == 57 and capacity == 20, "40 warrior pieces, 3 starter pieces and 14 other items")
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
	check(wear.equipment_armor() == 11 and wear.hand_weapon() == &"sword_single", "mixed armor")
	check(attrs3.effective("END") == 12 and attrs3.effective("PWR") == 14, "mixed stats")
	check(wear.equip(&"warrior_10_top", attrs3) and wear.equipped("cape") == &"warrior_90_cape" and wear.equipped("hands") == &"sword_single", "top swap keeps the rest")
	check(wear.equip(BASIC, attrs3) and wear.equipped("top") == &"warrior_10_top", "weapon swap keeps gear")
	check(attrs3.effective("END") == 11 and wear.count(&"warrior_50_top") == 1, "old top back in bag")
	check(wear.unequip("cape", attrs3) and wear.equipped("cape") == &"", "unequip one piece")
	var saved3 := wear.save_data()
	var attrs4 := Model.new()
	var copy3 := bag()
	check(copy3.load_data(JSON.parse_string(JSON.stringify(saved3)), attrs4) and copy3.equipped("top") == &"warrior_10_top", "gear saves")
	for lv in range(10, 101, 10):
		for slot in Inventory.SLOTS.filter(func(x: String) -> bool: return not x in ["hands", "offhand", "feet"]):
			var id := "warrior_%d_%s" % [lv, slot]
			check(rows.any(func(r: Dictionary) -> bool: return r.id == id and r.slot == slot and r.look == "warrior_%d" % lv), "piece " + id)

	# Legacy slots
	var old_save := {"bag": {"warrior_30_head": 1, "potion_heal_small": 2}, "equipped": {"head": "warrior_50_head", "legs": "warrior_20_legs", "hands": "hand_wraps_basic"}}
	var migrated := Inventory.migrate_save(old_save)
	check(migrated.equipped == {"head": "warrior_50_head", "hands": "hand_wraps_basic"}, "migrate equipped")
	check(migrated.bag.has("warrior_30_head") and migrated.bag.potion_heal_small == 2, "migrate bag")
	check(old_save.equipped.has("head"), "migration does not change the input")
	var attrs5 := Model.new()
	var mig := bag()
	check(mig.load_data(old_save, attrs5) and mig.equipped("head") == &"warrior_50_head" and mig.equipped("shins") == &"", "v1 save loads")
	for cap in [20, 40]:
		var full := Inventory.new()
		check(full.setup(rows, cap), "legacy capacity")
		var legacy := {"bag": {}, "equipped": {"head_1":"warrior_10_head_1","head_2":"warrior_20_head_2","mongkhon":"warrior_30_mongkhon"}}
		for row in rows:
			if row.get("slot") != "head" and legacy.bag.size() < cap: legacy.bag[row.id] = 1
		for slot in Inventory.RETIRED:
			legacy.equipped[slot] = "warrior_10_" + slot
			legacy.bag["warrior_20_" + slot] = 1
		check(full.load_data(legacy, attrs5) and full.equipped("head") == &"warrior_10_head", "head priority")
		check(full.save_data().bag.size() == cap + 2 and full.count(&"warrior_20_head") == 1 and full.count(&"warrior_30_head") == 1, "keep overflow")
		check(not full.add(&"warrior_40_head") and full.load_data(full.save_data(), attrs5), "overflow survives reload")
		var worn: StringName = full.equipped("head")
		check(worn != &"" and full.count(worn) == 0, "a worn hat to test unequip")
		var before: int = full.save_data().bag.size()
		check(not full.unequip("head", attrs5) and full.save_data().bag.size() == before and full.equipped("head") == worn, "over capacity: unequip into a new stack refused")
		check(not full.equip(&"warrior_10_arms", attrs5), "retired slot")
	check(mig.load_data({"bag": {}, "equipped": {"mongkhon":"warrior_10_mongkhon"}}, attrs5) and mig.equipped("head") == &"warrior_10_head", "mongkhon alone")

	# WP-A.2c: off-hand and the two-handed rule.
	var a6 := Model.new()
	var hand := bag()
	for id in [&"sword_single", &"ngao", &"shield_round", &"khen", BASIC]: check(hand.add(id), "add " + id)
	check(hand.equip(&"sword_single", a6) and hand.equip(&"shield_round", a6), "one-handed + shield")
	check(hand.equipment_armor() == 2 + 0 and hand.equipped("offhand") == &"shield_round", "shield armor")
	check(hand.equip(&"ngao", a6), "two-handed equips")
	check(hand.equipped("offhand") == &"" and hand.count(&"shield_round") == 1 and hand.count(&"sword_single") == 1, "two-handed puts the shield back")
	check(not hand.equip(&"khen", a6) and hand.count(&"khen") == 1, "no off-hand under a two-handed weapon")
	check(hand.equip(BASIC, a6) and hand.equip(&"khen", a6) and a6.effective("DEX") == 11, "off-hand again after one-handed; khen DEX")
	check(hand.is_two_handed(&"ngao") and hand.is_two_handed(&"staff") and not hand.is_two_handed(BASIC), "two_handed flags")
	var bad2 := hand.save_data()
	bad2.equipped.hands = "ngao"
	bad2.bag.erase("ngao")
	bad2.bag[BASIC] = 1
	check(not bag().load_data(bad2, Model.new()), "save with off-hand under a two-handed weapon rejected")
	# Full bag: two-handed fails when the off-hand has no room to go back.
	var t2 := Inventory.new()
	var a8 := Model.new()
	check(t2.setup(rows, 2) and t2.add(BASIC) and t2.add(&"khen"), "t2 fill")
	check(t2.equip(BASIC, a8) and t2.equip(&"khen", a8) and t2.add(&"ngao") and t2.add(&"potion_heal_small"), "t2 bag: ngao + potion")
	check(not t2.equip(&"ngao", a8) and t2.equipped("offhand") == &"khen" and t2.equipped("hands") == BASIC, "no room: nothing changes")

	# WP-A.2c: set bonus at 2/3/4 real pieces of the most-worn look.
	var sb_rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/set_bonus_rules.json"))
	check(Inventory.set_rules_valid(sb_rules), "set bonus rules valid")
	var a9 := Model.new()
	var sb := bag()
	check(sb.setup_set_bonus(sb_rules) and not sb.setup_set_bonus(sb_rules), "set bonus setup once")
	var pieces := ["top", "bottom", "head", "cape"]
	for slot in pieces: check(sb.add(StringName("warrior_50_" + slot)), "add 50 " + slot)
	check(sb.add(&"warrior_90_head"), "add mixed tier")
	var end0: int = a9.effective("END")
	check(sb.equip(&"warrior_50_top", a9) and sb.set_bonus().is_empty(), "1 piece: no bonus")
	check(sb.equip(&"warrior_50_bottom", a9) and sb.set_bonus().threshold == 2 and sb.set_bonus().look == "warrior_50", "2 pieces")
	check(a9.effective("END") == end0 + 3, "two gear points and one bonus")
	check(sb.equip(&"warrior_50_head", a9) and sb.set_bonus().threshold == 3 and sb.set_bonus().modifiers == {"END":2,"PWR":1}, "3 pieces")

	check(sb.equip(&"warrior_50_cape", a9) and sb.set_bonus().threshold == 4 and sb.set_bonus().modifiers == {"END": 3, "PWR": 2, "MND": 1}, "4 pieces")
	check(sb.equip(&"warrior_90_head", a9) and sb.set_bonus().look == "warrior_50" and sb.set_bonus().threshold == 3, "most worn")
	check(sb.unequip("cape", a9) and sb.set_bonus().threshold == 2, "unequip lowers bonus")
	# C-20: footwear and the plain starter clothes never count toward a set.
	check(sb.add(&"sandals_plain") and sb.equip(&"sandals_plain", a9) and sb.equipped("feet") == &"sandals_plain" and not sb.set_counts().has(&"sandals_plain"), "sandals worn, no set count")
	check(sb.add(&"starter_shirt_plain") and sb.add(&"starter_trousers_plain") and sb.equip(&"starter_shirt_plain", a9) and sb.equip(&"starter_trousers_plain", a9) and not sb.set_counts().has(&"starter_plain"), "starter clothes are not a set")
	check(sb.equip(&"warrior_50_top", a9) and sb.equip(&"warrior_50_bottom", a9) and sb.set_bonus().threshold == 2, "warrior_50 pieces back on")
	check(not Inventory.set_rules_valid({"schema": "set_bonus@1", "thresholds": {"2": {"END": 1}}, "exclude_slots": "feet"}), "exclude list must be an array")
	var sb_save := sb.save_data()
	var a10 := Model.new()
	var sb2 := bag()
	check(sb2.setup_set_bonus(sb_rules) and sb2.load_data(sb_save, a10) and sb2.set_bonus().threshold == 2, "bonus after load")
	check(a10.effective("END") == a9.effective("END") and a10.effective("PWR") == a9.effective("PWR"), "same stats after load")
	for bad in [{}, {"schema": "set_bonus@1", "thresholds": {}}, {"schema": "set_bonus@1", "thresholds": {"1": {"END": 1}}},
			{"schema": "set_bonus@1", "thresholds": {"2": {"LUK": 1}}}, {"schema": "set_bonus@1", "thresholds": {"2": {"END": 1.5}}},
			{"schema": "set_bonus@1", "thresholds": {"x": {"END": 1}}}]:
		check(not Inventory.set_rules_valid(bad), "reject set rules %s" % [bad])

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
	var two: Dictionary = base.duplicate(true)
	two.two_handed = "yes"
	check(not Inventory.valid_def(two), "reject non-bool two_handed")
	var two_top: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r.id == "warrior_10_top")[0].duplicate(true)
	two_top.two_handed = true
	check(not Inventory.valid_def(two_top), "reject two_handed off the hands slot")
	check(not Inventory.new().setup(rows, 0) and not Inventory.new().setup([base, base], 5), "bad setup")

	events.free()
	print("Inventory failures: ", failures)
	quit(1 if failures else 0)
