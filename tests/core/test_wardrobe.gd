## WP-A.2c: Wardrobe (fashion layer, hide, dye, appearance, saved outfits) and its rules file.
extends SceneTree

const Model = preload("res://core/attributes/character_attributes.gd")

var failures := 0
var rules: Dictionary
var rows: Array = []
var looks: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func fresh() -> Wardrobe:
	var w := Wardrobe.new()
	check(w.setup(rules, looks), "setup")
	return w

func _initialize() -> void:
	rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/wardrobe_rules.json"))
	for file in DirAccess.get_files_at("res://data/defs/items"):
		if not file.ends_with(".json"): continue
		var row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/items/" + file))
		rows.append(row)
		if row.has("look") and not looks.has(row.look): looks.append(row.look)
	check(Wardrobe.rules_valid(rules) and looks.size() == 11, "rules valid, 10 tier looks and the starter look")
	# Every gear slot (except the hands) is a look slot, plus hair.
	for slot in Inventory.SLOTS:
		if not slot in ["hands", "offhand"]: check(rules.slots.has(slot), "look slot " + slot)
	check(rules.slots.has("hair") and not rules.slots.has("effect") and rules.dye_channels.size() == 3, "hair, no effect, 3 channels")

	var w := fresh()
	var old := w.save_data()
	old.fashion = {"head_1":"warrior_10", "head_2":"warrior_20", "arms":"warrior_40"}
	old.hidden = ["head_1", "mongkhon", "feet"]
	old.dye = {"head_1":{"accent":"jade"}, "head_2":{"accent":"gold"}}
	for i in old.outfits.size():
		var outfit := old.duplicate(true)
		outfit.erase("outfits")
		outfit["name"] = "legacy"
		outfit["gear"] = {"mongkhon":"warrior_20_mongkhon", "feet":"warrior_10_feet"}
		old.outfits[i] = outfit
	var migrated := fresh()
	check(migrated.load_data(old), "legacy wardrobe")
	for outfit in migrated.save_data().outfits:
		check(outfit.gear == {"head":"warrior_20_head"} and outfit.hidden == ["head"] and outfit.fashion == {"head":"warrior_10"} and outfit.dye == {"head":{"accent":"jade"}}, "legacy outfit")
	check(not w.setup(rules, looks), "setup once")
	var events: Array = []
	w.changed.connect(func(kind: StringName, key: StringName) -> void: events.append([kind, key]))

	# Fashion layer: overrides the look, never the stats (shown_look only).
	check(w.shown_look(&"top", &"warrior_10") == &"warrior_10", "no fashion: gear look")
	check(w.set_fashion(&"top", &"warrior_90") and w.shown_look(&"top", &"warrior_10") == &"warrior_90", "fashion look shows")
	check(w.shown_look(&"top", &"") == &"warrior_90", "fashion shows over an empty slot")
	check(not w.set_fashion(&"top", &"warrior_999") and not w.set_fashion(&"wings", &"warrior_10"), "unknown look or slot refused")
	check(w.fashion(&"top") == &"warrior_90", "refusal changes nothing")
	check(w.set_fashion(&"top", &"") and w.shown_look(&"top", &"warrior_10") == &"warrior_10", "clear fashion")

	# Hide: shows nothing, whatever the fashion.
	w.set_fashion(&"cape", &"warrior_100")
	check(w.set_hidden(&"cape", true) and w.shown_look(&"cape", &"warrior_50") == &"", "hidden cape")
	check(w.set_hidden(&"cape", false) and w.shown_look(&"cape", &"warrior_50") == &"warrior_100", "unhide")
	check(not w.set_hidden(&"wings", true), "hide unknown slot refused")

	# Dye: three channels, palette ids only.
	check(w.set_dye(&"top", &"primary", &"crimson") and w.set_dye(&"top", &"accent", &"gold"), "dye two channels")
	check(w.dye(&"top", &"primary") == &"crimson" and w.dye(&"top", &"secondary") == &"", "dye read")
	check(w.dye_color(&"top", &"primary") == Color.html("#B3262E") and w.dye_color(&"top", &"secondary").a == 0.0, "dye colour")
	check(not w.set_dye(&"top", &"glow", &"gold") and not w.set_dye(&"top", &"primary", &"plaid") and not w.set_dye(&"wings", &"primary", &"gold"), "bad dye refused")
	check(w.set_dye(&"top", &"primary", &"") and w.dye(&"top", &"primary") == &"", "clear one channel")

	# Appearance: hair, skin, eyes, tattoos, sak yant.
	check(w.appearance(&"hair_style") == &"hair_undercut" and w.appearance(&"sak_yant") == &"none", "appearance defaults")
	check(w.set_appearance(&"hair_style", &"hair_long") and w.set_appearance(&"sak_yant", &"sak_yant_chest"), "set appearance")
	check(w.set_appearance(&"skin", &"skin_3") and w.set_appearance(&"eyes", &"jade") and w.set_appearance(&"hair_color", &"crimson"), "skin, eyes, hair colour")
	check(not w.set_appearance(&"hair_style", &"hair_mohawk") and not w.set_appearance(&"horns", &"none"), "bad appearance refused")
	check(events.has([&"fashion", &"top"]) and events.has([&"dye", &"top"]) and events.has([&"appearance", &"sak_yant"]), "signals")
	var n := events.size()
	w.set_fashion(&"cape", &"warrior_100")
	w.set_appearance(&"skin", &"skin_3")
	check(events.size() == n, "no signal without a real change")

	# Saved outfits: up to 5, apply at once through the Inventory.
	var attrs := Model.new()
	var inv := Inventory.new()
	check(inv.setup(rows, rows.size()), "inventory")
	for id in [&"warrior_50_top", &"warrior_50_cape", &"warrior_90_top", &"sword_single", &"ngao", &"shield_round", &"hand_wraps_basic"]: inv.add(id)
	check(inv.equip(&"warrior_50_top", attrs) and inv.equip(&"sword_single", attrs) and inv.equip(&"shield_round", attrs), "wear A")
	var gear_a: Dictionary = inv.save_data().equipped
	check(w.save_outfit(0, "  Battle ", gear_a) and w.outfit(0).name == "Battle", "save outfit A (name trimmed)")
	check(not w.save_outfit(5, "x", {}) and not w.save_outfit(-1, "x", {}) and not w.save_outfit(1, "   ", {}), "bad index or name")
	check(not w.save_outfit(1, "x".repeat(int(rules.outfit_name_max) + 1), {}), "name too long")
	check(not w.save_outfit(1, "Bad", {"top": ""}), "empty gear id refused")
	# Change everything, then apply outfit A.
	check(inv.equip(&"ngao", attrs) and inv.equip(&"warrior_90_top", attrs) and inv.equip(&"warrior_50_cape", attrs), "wear B")
	w.set_fashion(&"top", &"warrior_10")
	w.set_appearance(&"hair_style", &"hair_shaved")
	check(w.apply_outfit(0, inv, attrs), "apply A")
	check(inv.equipped("top") == &"warrior_50_top" and inv.equipped("hands") == &"sword_single" and inv.equipped("offhand") == &"shield_round", "gear back to A")
	check(inv.equipped("cape") == &"", "slots not in the outfit are emptied")
	check(w.fashion(&"top") == &"" and w.appearance(&"hair_style") == &"hair_long" and w.fashion(&"cape") == &"warrior_100", "look back to A")
	check(attrs.effective("END") == 11, "stats from the real gear")
	# Missing items: the rest applies, result false.
	check(w.save_outfit(2, "Gone", {"hands": "hand_wraps_basic", "top": "warrior_100_top"}), "outfit with an item not owned")
	check(not w.apply_outfit(2, inv, attrs) and inv.equipped("hands") == &"hand_wraps_basic" and inv.equipped("top") == &"warrior_50_top", "partial apply reports false, missing item keeps the old piece")
	check(not w.apply_outfit(3, inv, attrs) and not w.apply_outfit(0, null, attrs), "empty slot or no inventory")
	check(w.clear_outfit(2) and w.outfit(2).is_empty() and not w.clear_outfit(2), "clear outfit")

	# Save round trip and atomic load.
	var data := w.save_data()
	var copy := fresh()
	check(copy.load_data(JSON.parse_string(JSON.stringify(data))) and copy.save_data() == data, "round trip")
	check(copy.load_data(copy.default_data()) and copy.fashion(&"cape") == &"" and copy.outfit(0).is_empty(), "default data")
	var before := w.save_data()
	var breakers := [
		func(d: Dictionary) -> void: d.fashion = {"top": "warrior_7"},
		func(d: Dictionary) -> void: d.hidden = ["wings"],
		func(d: Dictionary) -> void: d.dye = {"top": {"glow": "gold"}},
		func(d: Dictionary) -> void: d.appearance = {"skin": "skin_99"},
		func(d: Dictionary) -> void: d.outfits = [],
		func(d: Dictionary) -> void: d.outfits[0].name = "",
		func(d: Dictionary) -> void: d.outfits[0].gear = {"wings": "warrior_10_top"},
		func(d: Dictionary) -> void: d.outfits[0].dye = {"top": {"primary": "plaid"}},
		func(d: Dictionary) -> void: d.erase("hidden"),
	]
	for i in breakers.size():
		var bad: Dictionary = before.duplicate(true)
		breakers[i].call(bad)
		check(not w.load_data(bad) and w.save_data() == before, "reject broken save %d" % i)

	# Rules validation.
	for key_value in [["schema", "wardrobe@2"], ["slots", []], ["slots", ["top", "top"]], ["dye_channels", [1]],
			["palette", {"red": "not a colour"}], ["appearance", {"skin": []}], ["max_outfits", 0], ["max_outfits", 2.5]]:
		var r := rules.duplicate(true)
		r[key_value[0]] = key_value[1]
		check(not Wardrobe.rules_valid(r), "reject rules %s" % [key_value])
	check(not Wardrobe.new().setup(rules, []) and not Wardrobe.new().setup(rules, [""]), "bad looks")

	print("Wardrobe failures: ", failures)
	quit(1 if failures else 0)
