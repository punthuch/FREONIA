## WP-3.2: trial parry x3 from combat events, time limit; class switching keeps levels; teacher gating.
extends SceneTree

var failures := 0
var finished: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func event(defender: StringName, parried: bool, hit: bool = true) -> CombatEvent:
	var e := CombatEvent.new()
	e.context = CombatContext.new()
	e.context.attacker_id = &"training_dummy"
	e.context.defender_id = defender
	e.result = CombatResult.new()
	e.result.hit = hit
	e.result.parried = parried
	return e

func _initialize() -> void:
	_test_trial()
	_test_classes()
	print("Class/trial failures: ", failures)
	quit(1 if failures else 0)

func _test_trial() -> void:
	var def := json("res://data/defs/trials/trial_parry_3.json")
	check(TrialRunner.valid_def(def), "data valid")
	var t := TrialRunner.new()
	t.finished.connect(func(id: StringName, ok: bool) -> void: finished.append([id, ok]))
	check(t.start(def) and t.status == &"running" and not t.start(def), "start once")
	# Only parried hits on the player count.
	t.on_combat_event(event(&"player", false))
	t.on_combat_event(event(&"training_dummy", true))
	t.on_combat_event(null)
	check(t.progress == 0, "non-matching ignored")
	t.on_combat_event(event(&"player", true))
	t.on_combat_event(event(&"player", true))
	check(t.progress == 2 and t.status == &"running" and finished.is_empty(), "2 of 3")
	t.tick(89.0)
	t.on_combat_event(event(&"player", true))
	check(t.status == &"passed" and finished == [[&"trial_parry_3", true]], "passed on 3rd parry")
	t.on_combat_event(event(&"player", true))
	t.tick(10.0)
	check(t.progress == 3 and finished.size() == 1, "no events after finishing")

	# Time limit 90 s fails the trial; restart resets progress.
	finished.clear()
	check(t.start(def) and t.progress == 0, "restart")
	t.on_combat_event(event(&"player", true))
	t.tick(89.99)
	check(t.status == &"running" and is_equal_approx(t.time_left(), 0.01), "still running at 89.99 s")
	t.tick(0.01)
	check(t.status == &"failed" and finished == [[&"trial_parry_3", false]], "failed at 90 s")
	var u := TrialRunner.new()
	check(u.start(def), "abandon start")
	u.abandon()
	check(u.status == &"failed", "abandon")
	var no_limit := def.duplicate(true)
	no_limit.time_limit = 0
	var v := TrialRunner.new()
	check(v.start(no_limit), "no limit")
	v.tick(100000.0)
	check(v.status == &"running" and v.time_left() == INF, "no time limit")

	# Other filter keys.
	var broke := {"schema":"trial@1", "id":"trial_break_1", "condition":{"event":"combat_event",
		"filter":{"broke_poise":true, "attacker":"player", "quality":"critical"}, "count":1}}
	var w := TrialRunner.new()
	check(w.start(broke), "multi-key filter")
	var e := event(&"training_dummy", false)
	e.context.attacker_id = &"player"
	e.result.broke_poise = true
	e.result.quality = &"normal"
	w.on_combat_event(e)
	check(w.status == &"running", "quality mismatch")
	e.result.quality = &"critical"
	w.on_combat_event(e)
	check(w.status == &"passed", "all keys match")

	var bad := [["schema", "trial@2"], ["id", ""], ["condition", null],
		["condition", {"event":"other", "filter":{"hit":true}, "count":1}],
		["condition", {"event":"combat_event", "filter":{}, "count":1}],
		["condition", {"event":"combat_event", "filter":{"hp":1}, "count":1}],
		["condition", {"event":"combat_event", "filter":{"parried":"yes"}, "count":1}],
		["condition", {"event":"combat_event", "filter":{"defender":""}, "count":1}],
		["condition", {"event":"combat_event", "filter":{"hit":true}, "count":0}],
		["condition", {"event":"combat_event", "filter":{"hit":true}, "count":1.5}], ["time_limit", -1]]
	for item in bad:
		var row := def.duplicate(true)
		row[item[0]] = item[1]
		check(not TrialRunner.valid_def(row), "reject %s" % [item])
	check(not TrialRunner.new().start({}), "bad start")

func _test_classes() -> void:
	var rules := json("res://data/defs/rules/exp_rules.json")
	var warrior := json("res://data/defs/classes/class_warrior.json")
	var teacher := json("res://data/defs/teachers/npc_teacher_warrior.json")
	# A second class row for switching tests only (P3 ships warrior only).
	var other := {"schema":"class@1", "id":"class_test_other", "label_key":"CLASS_TEST", "loadout":"none"}
	var book := ClassBook.new()
	check(book.setup([warrior, other], rules) and not book.setup([warrior], rules), "setup once")
	check(book.active == &"" and book.class_level() == 0, "no class yet")
	var changes: Array = []
	book.class_changed.connect(func(id: StringName) -> void: changes.append(id))
	var ups: Array = []
	book.class_leveled_up.connect(func(id: StringName, lv: int) -> void: ups.append([id, lv]))

	# Teacher gating.
	check(ClassBook.valid_teacher(teacher) and book.can_learn_from(teacher, []), "warrior teacher needs no trial")
	var strict := teacher.duplicate(true)
	strict.requires_trials = ["trial_parry_3"]
	check(not book.learn_from(strict, []) and book.active == &"", "required trial missing")
	check(book.learn_from(strict, ["trial_parry_3"]) and book.active == &"class_warrior", "learned")
	check(book.class_level() == 1 and changes == [&"class_warrior"], "new class starts at 1")
	var ghost := teacher.duplicate(true)
	ghost["class"] = "class_unknown"
	check(not book.can_learn_from(ghost, []), "unknown class")

	# Class EXP to active class, then switching keeps levels (docs/01).
	check(book.add_class_exp(80 + 7) == 1 and book.class_level() == 2 and ups == [[&"class_warrior", 2]], "class level 2")
	check(book.switch_to(&"class_test_other") and book.class_level() == 1, "other class at 1")
	check(book.class_level(&"class_warrior") == 2, "warrior kept level 2")
	book.add_class_exp(80)
	check(book.class_level() == 2 and book.class_level(&"class_warrior") == 2, "exp to active only")
	check(book.switch_to(&"class_warrior") and book.class_level() == 2 and book._tracks[&"class_warrior"].points == 7, "back to warrior, exp kept")
	check(book.switch_to(&"class_warrior") and changes.size() == 3, "same class: no signal")
	check(not book.switch_to(&"class_missing"), "unknown class")

	# Save / atomic load.
	var saved := book.save_data()
	check(saved.active == "class_warrior" and saved.levels.class_warrior == {"level":2, "exp":7}, "save shape")
	var copy := ClassBook.new()
	check(copy.setup([warrior, other], rules), "copy setup")
	check(copy.load_data(JSON.parse_string(JSON.stringify(saved))) and copy.save_data() == saved, "round trip")
	for bad in [{"active":"class_warrior", "levels":{}}, {"active":"x", "levels":{"x":{"level":1, "exp":0}}},
			{"active":"class_warrior", "levels":{"class_warrior":{"level":51, "exp":0}}},
			{"active":"class_warrior", "levels":{"class_warrior":{"level":1}}}, {"active":1, "levels":{}}]:
		check(not copy.load_data(bad) and copy.save_data() == saved, "reject %s" % bad)
	check(copy.load_data({"active":"", "levels":{}}) and copy.active == &"", "empty book loads")

	check(not ClassBook.new().setup([], rules) and not ClassBook.new().setup([warrior, warrior], rules), "bad rows")
	check(not ClassBook.new().setup([{"schema":"class@1", "id":"warrior"}], rules), "id needs class_ prefix and fields")
	check(not ClassBook.new().setup([warrior], {}), "bad rules")
	check(not ClassBook.valid_teacher({"schema":"teacher@1", "id":"t", "class":"class_warrior", "requires_trials":[1], "trials":[]}), "bad teacher")
