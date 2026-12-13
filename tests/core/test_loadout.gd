## WP-3.3: loadout slots unlock by default / rank / trial, emit CombatBus.loadout_slot_unlocked once.
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")

var failures := 0
var events := Bus.new()
var emitted: Array[int] = []
var row := {}
var ranks: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func make() -> Loadout:
	var l := Loadout.new()
	check(l.configure(row, ranks, events), "configure")
	return l

func _initialize() -> void:
	row = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/loadout/warrior_loadout.json"))
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/progression_rules.json"))
	ranks = Loadout.rank_ids(rules)
	events.loadout_slot_unlocked.connect(func(i: int) -> void: emitted.append(i))
	check(ranks == ["rank_novice", "rank_trainee", "rank_adept", "rank_expert", "rank_teacher", "rank_grandmaster"], "rank ids from data")
	check(rules.ranks[1].label_th == "ผู้ฝึกวิชา", "Thai label kept")
	var broken := rules.duplicate(true)
	broken.ranks[0].id = "ศิษย์ใหม่"
	check(Loadout.rank_ids(broken).is_empty(), "rank ids must be stable English rank_*")
	broken = rules.duplicate(true)
	broken.ranks[0].erase("label_th")
	check(Loadout.rank_ids(broken).is_empty() and Loadout.rank_ids({}).is_empty(), "label required")

	var l := make()
	check(l.slot_indices() == [1, 2, 3, 4], "4 slots")
	check(l.is_unlocked(1) and not l.is_unlocked(2) and not l.is_unlocked(3) and not l.is_unlocked(4), "only default open")
	check(emitted.is_empty(), "default does not emit")
	check(not l.configure(row, ranks, events), "configure once")

	# Rank unlocks: at or above the slot's rank.
	check(l.refresh("rank_novice", []).is_empty() and emitted.is_empty(), "novice unlocks nothing")
	check(l.refresh("rank_unknown", []).is_empty(), "unknown rank unlocks nothing")
	check(l.refresh("rank_trainee", []) == [2] and emitted == [2], "rank 2 unlocks slot 2")
	check(l.refresh("rank_trainee", []).is_empty() and emitted == [2], "no re-emit")
	# Trial unlocks slot 3; higher rank unlocks slot 4; one call can open several, ascending.
	var both := l.refresh("rank_grandmaster", ["trial_other", "trial_parry_3"])
	check(both == [3, 4] and emitted == [2, 3, 4], "trial + top rank")
	# Unlocks are permanent even if rank info goes back.
	l.refresh("rank_novice", [])
	check(l.is_unlocked(2) and l.is_unlocked(3) and l.is_unlocked(4), "permanent")

	# Equip rules.
	var known: Array = ["warrior_crocodile_tail", "warrior_monkey_sky"]
	var locked := make()
	check(not locked.equip(2, &"warrior_crocodile_tail", known), "locked slot")
	check(not l.equip(5, &"warrior_crocodile_tail", known), "missing slot")
	check(not l.equip(1, &"warrior_tiger_pounce", known), "unknown skill")
	check(not l.equip(1, &"", known), "empty skill")
	check(l.equip(1, &"warrior_crocodile_tail", known) and l.skill_at(1) == &"warrior_crocodile_tail", "equip")
	check(l.equip(3, &"warrior_crocodile_tail", known) and l.skill_at(1) == &"" and l.skill_at(3) == &"warrior_crocodile_tail", "moves, no duplicates")
	check(l.equip(1, &"warrior_monkey_sky", known) and l.equipped() == [&"warrior_monkey_sky", &"warrior_crocodile_tail"], "slot order")
	check(l.clear(3) and not l.clear(3) and l.equipped() == [&"warrior_monkey_sky"], "clear")

	# Save / atomic load (no signals on load).
	l.equip(4, &"warrior_crocodile_tail", known)
	var saved := l.save_data()
	check(saved == {"id":"warrior_loadout", "unlocked":[1, 2, 3, 4], "equipped":{"1":"warrior_monkey_sky", "4":"warrior_crocodile_tail"}}, "save shape")
	var fresh := make()
	emitted.clear()
	check(fresh.load_data(JSON.parse_string(JSON.stringify(saved)), known), "load after JSON round trip")
	check(fresh.save_data() == saved and emitted.is_empty(), "restored, silent")
	var bad := [{"id":"other", "unlocked":[1], "equipped":{}}, {"id":"warrior_loadout", "unlocked":[9], "equipped":{}},
		{"id":"warrior_loadout", "unlocked":[1], "equipped":{"2":"warrior_monkey_sky"}},
		{"id":"warrior_loadout", "unlocked":[1, 2], "equipped":{"1":"warrior_monkey_sky", "2":"warrior_monkey_sky"}},
		{"id":"warrior_loadout", "unlocked":[1], "equipped":{"1":"not_known"}},
		{"id":"warrior_loadout", "unlocked":[1], "equipped":{"x":"warrior_monkey_sky"}},
		{"id":"warrior_loadout", "unlocked":"1", "equipped":{}}, {"id":"warrior_loadout", "unlocked":[1.5], "equipped":{}}]
	for data in bad:
		check(not fresh.load_data(data, known) and fresh.save_data() == saved, "reject %s" % data)
	var partial := make()
	check(partial.load_data({"id":"warrior_loadout", "unlocked":[], "equipped":{}}, known) and partial.is_unlocked(1), "default always open")

	# Schema validation.
	check(Loadout.valid_def(row, ranks), "valid data")
	var cases := [["schema", "loadout@2"], ["id", ""], ["slots", []],
		["slots", [{"index":1, "unlock":"default"}, {"index":1, "unlock_trial":"t"}]],
		["slots", [{"index":0, "unlock":"default"}]], ["slots", [{"index":1.5, "unlock":"default"}]],
		["slots", [{"index":1, "unlock":"default", "unlock_trial":"t"}]], ["slots", [{"index":1}]],
		["slots", [{"index":1, "unlock":"later"}]], ["slots", [{"index":1, "unlock":"default"}, {"index":2, "unlock_rank":"rank_missing"}]],
		["slots", [{"index":1, "unlock_trial":"t"}]], ["slots", [{"index":1, "unlock":"default"}, {"index":2, "unlock_trial":""}]]]
	for item in cases:
		var r := row.duplicate(true)
		r[item[0]] = item[1]
		check(not Loadout.valid_def(r, ranks), "reject def %s" % [item])
	check(not Loadout.valid_ranks([]) and not Loadout.valid_ranks(["a", "a"]) and not Loadout.valid_ranks(["", "b"]), "bad ranks")
	check(not Loadout.new().configure(row, ranks, null) and not Loadout.new().configure(row, ranks, RefCounted.new()), "bad emitter")
	check(Loadout.new().refresh("rank_grandmaster", []).is_empty(), "unconfigured refresh")

	events.free()
	print("Loadout failures: ", failures)
	quit(1 if failures else 0)
