## WP-3.7: SaveGame v2 round trip across all P3 systems, atomic load (any bad block = no change), file I/O.
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const Model = preload("res://core/attributes/character_attributes.gd")
const QUEST := {"schema":"quest@1","id":"warrior_first_lesson","giver":"npc_teacher_warrior",
	"steps":[{"id":"talk","type":"talk","target":"npc_teacher_warrior"},
		{"id":"trial","type":"trial","trial":"trial_parry_3"},
		{"id":"report","type":"talk","target":"npc_teacher_warrior"}],
	"rewards":{"exp":120,"flags":{"learned_basic_muay":true}}}

var failures := 0
var events := Bus.new()
var known: Array = ["warrior_crocodile_tail", "warrior_monkey_sky"]

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func known_skills() -> Array:
	return known

## A fresh, fully wired game state. Returns {save, attrs, progression, classes, loadout, inventory, quests}.
func world() -> Dictionary:
	var exp_rules: Dictionary = json("res://data/defs/rules/exp_rules.json")
	var attrs := Model.new()
	var progression := CharacterProgression.new()
	check(progression.setup(attrs, exp_rules), "progression")
	var classes := ClassBook.new()
	check(classes.setup([json("res://data/defs/classes/class_warrior.json")], exp_rules), "classes")
	var loadout := Loadout.new()
	check(loadout.configure(json("res://data/defs/loadout/warrior_loadout.json"),
		Loadout.rank_ids(json("res://data/defs/rules/progression_rules.json")), events), "loadout")
	var items: Array = []
	for file in DirAccess.get_files_at("res://data/defs/items"):
		if file.ends_with(".json"): items.append(json("res://data/defs/items/" + file))
	var inventory := Inventory.new()
	check(inventory.setup(items, int(json("res://data/defs/rules/inventory_rules.json").capacity)), "inventory")
	var quests := QuestRunner.new()
	check(quests.setup([QUEST], events), "quests")
	var save := SaveGame.new()
	check(save.setup(attrs, progression, classes, loadout, inventory, quests, known_skills), "save setup")
	return {"save": save, "attrs": attrs, "progression": progression, "classes": classes, "loadout": loadout,
		"inventory": inventory, "quests": quests}

func _initialize() -> void:
	var a := world()
	# Play a little: levels, class, loadout, items, quest progress and flags.
	a.progression.add_exp(100 + 283 + 10)
	check(a.attrs.level() == 3 and a.attrs.allocate("PWR"), "level 3, allocate")
	a.classes.switch_to(&"class_warrior")
	a.classes.add_class_exp(90)
	a.loadout.refresh("rank_trainee", ["trial_parry_3"])
	a.loadout.equip(2, &"warrior_crocodile_tail", known)
	a.inventory.add(&"potion_heal_small", 3)
	a.inventory.add(&"hand_wraps_basic")
	a.inventory.equip(&"hand_wraps_basic", a.attrs)
	a.quests.start(&"warrior_first_lesson")
	a.quests.notify_talk(&"npc_teacher_warrior")
	a.quests.set_flag(&"teased_teacher")
	var saved: Dictionary = a.save.save_data()
	check(saved.version == 2 and saved.keys().size() == 8, "v2 with 7 blocks")
	for key in SaveGame.BLOCKS: check(saved.has(key), "block " + key)
	check(a.attrs.effective("PWR") == 12, "PWR 10 + 1 allocated + 1 wraps")

	# Round trip through JSON text into a fresh world.
	var b := world()
	var text: String = a.save.to_json()
	check(b.save.load_json(text), "load into fresh world")
	check(b.save.save_data() == saved, "identical after round trip")
	check(b.attrs.effective("PWR") == 12 and b.progression.level() == 3 and b.classes.class_level() == 2, "systems restored")
	check(b.loadout.skill_at(2) == &"warrior_crocodile_tail" and b.quests.current_step(&"warrior_first_lesson") == &"trial", "loadout + quest")

	# Atomic: break one block at a time; the live world must not change at all.
	var before: Dictionary = b.save.save_data()
	var breakers := {
		"attributes": func(d: Dictionary) -> void: d.attributes.level = 101,
		"progression": func(d: Dictionary) -> void: d.progression.level = 7,
		"classes": func(d: Dictionary) -> void: d.classes.active = "class_unknown",
		"loadout": func(d: Dictionary) -> void: d.loadout.equipped = {"4": "warrior_crocodile_tail"},
		"inventory": func(d: Dictionary) -> void: d.inventory.bag = {"potion_heal_small": 99},
		"quests": func(d: Dictionary) -> void: d.quests = {"warrior_first_lesson": {"step": 9, "done": false}},
		"flags": func(d: Dictionary) -> void: d.flags = {"bad": {}},
	}
	# A valid-looking different save (level 1 world) so a partial apply would be visible.
	var other: Dictionary = world().save.save_data()
	for key in breakers:
		var broken: Dictionary = other.duplicate(true)
		breakers[key].call(broken)
		check(not b.save.load_data(broken), "reject broken " + key)
		check(b.save.save_data() == before and b.attrs.effective("PWR") == 12, "unchanged after broken " + key)
	for bad in [{}, other.merged({"version": 1}, true), other.merged({"extra": {}}, true)]:
		check(not b.save.load_data(bad) and b.save.save_data() == before, "reject shape")
	var missing: Dictionary = other.duplicate(true)
	missing.erase("flags")
	check(not b.save.load_data(missing), "missing block")
	check(not b.save.load_json("{not json") and not b.save.load_json("[]"), "bad json")
	# The valid other save applies fully.
	check(b.save.load_data(other) and b.save.save_data() == other and b.attrs.effective("PWR") == 10, "valid other save")

	# v1 migration: an attributes-only save becomes v2 with fresh other blocks.
	var v1: Dictionary = a.attrs.save_data()
	var m := world()
	check(m.save.load_json(JSON.stringify(v1)), "v1 save migrates")
	check(m.attrs.level() == 3 and m.progression.level() == 3 and m.progression.track.points == 0, "v1 level kept, exp 0")
	check(m.attrs.effective("PWR") == 11 and m.classes.active == &"" and m.inventory.save_data().bag.is_empty(), "v1 attributes, empty rest")
	check(m.loadout.is_unlocked(1) and not m.loadout.is_unlocked(2), "v1 default loadout")
	var bad_v1: Dictionary = v1.duplicate(true)
	bad_v1.level = 0
	var m_before: Dictionary = m.save.save_data()
	check(not m.save.load_data(bad_v1) and m.save.save_data() == m_before, "invalid v1 rejected atomically")

	# File I/O: temp → old slot to .bak → temp to slot.
	var path := "user://wp37_slot.json"
	for suffix in ["", ".tmp", ".bak"]: DirAccess.remove_absolute(path + suffix)
	check(a.save.save_to(path) and not FileAccess.file_exists(path + ".tmp"), "first save")
	var c := world()
	check(c.save.load_from(path) and c.save.save_data() == saved, "load_from")
	# Second save with a newer state keeps the previous one as .bak.
	a.inventory.add(&"potion_heal_small")
	var newer: Dictionary = a.save.save_data()
	check(a.save.save_to(path) and FileAccess.file_exists(path + ".bak"), "overwrite keeps .bak")
	check(c.save.load_from(path) and c.save.save_data() == newer, "newest loads")
	# Interrupt each step of a third save: the last complete save (newer) must always load.
	a.inventory.add(&"potion_heal_small")
	for step in [0, 1, 2, 3]:
		a.save._interrupt_after = step
		check(not a.save.save_to(path), "interrupted at %d" % step)
		var r := world()
		check(r.save.load_from(path) and r.save.save_data() == newer, "after interruption %d the last good save loads" % step)
		# Repair the files to the "newer" state for the next case.
		a.save._interrupt_after = -1
		DirAccess.remove_absolute(path + ".tmp")
		if not FileAccess.file_exists(path): DirAccess.rename_absolute(path + ".bak", path)
	# Corrupt slot falls back to .bak.
	var good: Dictionary = c.save.save_data()
	check(a.save.save_to(path), "save again")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"version\": 2, \"broken\"")
	f.close()
	var r2 := world()
	check(r2.save.load_from(path) and r2.save.save_data() == good, "corrupt slot → .bak")
	check(not c.save.load_from("user://missing_slot.json"), "missing file")
	for suffix in ["", ".tmp", ".bak"]: DirAccess.remove_absolute(path + suffix)
	check(not SaveGame.new().setup(null, null, null, null, null, null, known_skills), "bad setup")
	check(SaveGame.new().save_data().is_empty() and not SaveGame.new().load_data(saved), "unconfigured")

	events.free()
	print("SaveGame failures: ", failures)
	quit(1 if failures else 0)
