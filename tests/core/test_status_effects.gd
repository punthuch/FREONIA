## WP-4.S: 12 docs/03 statuses — duration, stacks, refresh rules, immunity, removal, PvP DR, 60 Hz ticks.
extends SceneTree

var failures := 0
var rows: Array = []
var rules: Dictionary = {}
var dots: Array = []
var events: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func on_dot(id: StringName, amount: int, source: StringName) -> void: dots.append([id, amount, source])
func on_expired(id: StringName) -> void: events.append("exp:" + id)
func on_removed(id: StringName) -> void: events.append("rm:" + id)

func make(pvp := false) -> EffectManager:
	var m := EffectManager.new()
	check(m.setup(rows, rules, &"target", pvp), "setup")
	m.dot_tick.connect(on_dot)
	m.expired.connect(on_expired)
	m.removed.connect(on_removed)
	return m

func steps(m: EffectManager, n: int) -> void:
	for _i in n: m.step()

func _initialize() -> void:
	for f in DirAccess.get_files_at("res://data/defs/statuses"):
		if f.ends_with(".json"): rows.append(JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/statuses/" + f)))
	rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/status_rules.json"))
	_test_data()
	_test_dots()
	_test_control()
	_test_refresh_and_removal()
	_test_immunity_and_dr()
	print("Status failures: ", failures)
	quit(1 if failures else 0)

func _test_data() -> void:
	var ids := rows.map(func(r: Dictionary) -> String: return r.id)
	ids.sort()
	check(ids == ["armor_break", "bleed", "burn", "curse", "fear", "poison", "root", "seal", "slow", "stagger", "stun", "weaken"], "12 statuses " + str(ids))
	var reaction_ids: Array = ReactionDetector.STATUS_IDS.duplicate()
	reaction_ids.sort()
	check(ids == reaction_ids, "status ids match ReactionDetector.STATUS_IDS")
	for f in DirAccess.get_files_at("res://data/defs/reactions"):
		var reaction: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/reactions/" + f))
		if reaction.has("status"): check(reaction.status.id in ids, "reaction status exists " + f)
		for c in reaction.get("cleanse", []): check(c in ids, "cleanse id exists " + f)
	var csv := FileAccess.get_file_as_string("res://data/content/localization/strings.csv")
	for r in rows:
		check(EffectManager.valid_def(r), "valid " + r.id)
		check(r.id + ".json" in DirAccess.get_files_at("res://data/defs/statuses"), "file name " + r.id)
		check(csv.contains("\n" + r.label_key + ","), "Thai label " + r.label_key)
	check(EffectManager.valid_rules(rules), "rules")
	var base: Dictionary = rows[0]
	for bad in [{"schema": "x"}, {"duration_sec": 0}, {"max_stacks": 0}, {"max_stacks": 1.5}, {"refresh": "maybe"}, {"tags": "x"},
			{"dot": {"per_stack": 0, "tick_sec": 1}}, {"dot": {"per_stack": 1, "tick_sec": 0}}, {"modifiers": {"speed": 0.1}},
			{"modifiers": {"armor_pct": -2}}, {"flags": ["fly"]}, {"immunity_sec": -1}, {"pvp_dr": ""}, {"label_key": ""}]:
		check(not EffectManager.valid_def(base.merged(bad, true)), "reject " + str(bad))
	for bad in [{"hz": 0}, {"pvp_dr": {"window_sec": 0, "steps": [1]}}, {"pvp_dr": {"window_sec": 15, "steps": [0.5]}},
			{"pvp_dr": {"window_sec": 15, "steps": [1, 0.5, 0.75]}}]:
		check(not EffectManager.valid_rules(rules.merged(bad, true)), "reject rules " + str(bad))
	var twice := EffectManager.new()
	check(not twice.setup(rows + [rows[0]], rules, &"x"), "duplicate id")
	check(twice.setup(rows, rules, &"x") and not twice.setup(rows, rules, &"x"), "setup once")

func _test_dots() -> void:
	var m := make()
	dots.clear()
	check(m.apply(&"burn", &"mage"), "burn")
	steps(m, 60)
	check(dots == [[&"burn", 4, &"mage"]], "burn 4 after 1 s")
	steps(m, 180)
	check(dots.size() == 4 and not m.has(&"burn") and events.back() == "exp:burn", "4 ticks in 4 s then expires")
	# Bleed stacks to 5, each stack adds damage, a new stack resets the duration.
	dots.clear()
	for i in 7: m.apply(&"bleed", &"rogue")
	check(m.stacks(&"bleed") == 5, "bleed max 5")
	steps(m, 60)
	check(dots.back() == [&"bleed", 15, &"rogue"], "3 × 5 stacks")
	steps(m, 290)
	m.apply(&"bleed", &"rogue")
	check(m.has(&"bleed") and is_equal_approx(m.remaining(&"bleed"), 6.0), "new stack resets 6 s")
	m.clear()
	# tick(delta) uses whole 60 Hz steps.
	m.apply(&"poison")
	dots.clear()
	for _i in 30: m.tick(1.0 / 30.0)
	check(dots == [[&"poison", 2, &""]], "1 s in 30 frames = one poison tick")
	m.tick(-1.0)
	m.tick(INF)
	m.clear()

func _test_control() -> void:
	var m := make()
	check(m.can_move() and m.can_act() and m.can_use_skills(), "free")
	m.apply(&"root")
	check(not m.can_move() and m.can_act(), "root: no move")
	m.apply(&"seal")
	check(m.can_act() and not m.can_use_skills(), "seal: no skills")
	m.apply(&"stun")
	check(not m.can_act() and not m.can_use_skills(), "stun")
	m.apply(&"fear")
	check(m.is_feared() and not m.can_move(), "fear: flee (scene moves the actor)")
	m.clear()
	m.apply(&"stagger")
	check(not m.can_act() and m.can_move(), "stagger: no act")
	steps(m, 30)
	check(m.can_act(), "stagger 0.5 s")
	m.apply(&"slow")
	m.apply(&"armor_break")
	m.apply(&"weaken")
	m.apply(&"curse")
	check(is_equal_approx(m.modifier("move_speed_pct"), -0.3) and is_equal_approx(m.modifier("armor_pct"), -0.3), "slow + armor break")
	check(is_equal_approx(m.modifier("damage_dealt_pct"), -0.2) and is_equal_approx(m.modifier("heal_received_pct"), -0.5), "weaken + curse")
	check(m.modifier("unknown") == 0.0, "unknown modifier")
	m.clear()

func _test_refresh_and_removal() -> void:
	var m := make()
	m.apply(&"slow")
	steps(m, 120)
	m.apply(&"slow")
	check(is_equal_approx(m.remaining(&"slow"), 3.0), "refresh resets to 3 s")
	m.apply(&"slow", &"", 1.0)
	check(is_equal_approx(m.remaining(&"slow"), 3.0), "refresh never shortens")
	m.apply(&"stun")
	steps(m, 60)
	check(not m.apply(&"stun") and is_equal_approx(m.remaining(&"stun"), 1.0), "stun ignores reapply")
	check(m.remove(&"stun") and not m.has(&"stun") and not m.remove(&"stun"), "remove")
	check(m.apply(&"stun"), "removed (not expired) → no immunity")
	m.apply(&"burn")
	m.apply(&"poison")
	m.apply(&"curse")
	check(m.cleanse(["curse"]) == 1 and not m.has(&"curse"), "cleanse by id (ชำระอาถรรพ์)")
	check(m.cleanse(["dot"]) == 2 and not m.has(&"burn") and not m.has(&"poison"), "cleanse by tag")
	check(m.cleanse(["cc"]) == 2 and m.active_ids().is_empty(), "cleanse cc")
	check(not m.apply(&"unknown"), "unknown status")
	# extend rule (not used by the 12 defaults): adds time, capped at max_stacks × duration.
	var custom := EffectManager.new()
	check(custom.setup([{"schema": "status@1", "id": "haste_test", "label_key": "X", "duration_sec": 2, "max_stacks": 3, "refresh": "extend", "tags": []}], rules, &"x"), "extend setup")
	for i in 5: custom.apply(&"haste_test")
	check(is_equal_approx(custom.remaining(&"haste_test"), 6.0), "extend capped at 6 s")

func _test_immunity_and_dr() -> void:
	var m := make()
	m.apply(&"stun")
	steps(m, 120)
	check(not m.has(&"stun") and not m.apply(&"stun") and m.is_immune(&"stun"), "2 s immunity after stun expires")
	steps(m, 120)
	check(m.apply(&"stun"), "immunity over")
	m.clear()
	m.set_immune(&"cc")
	check(not m.apply(&"root") and not m.apply(&"slow") and m.apply(&"burn"), "boss immune to cc tag")
	m.set_immune(&"cc", false)
	m.set_immune(&"burn")
	check(m.apply(&"root") and m.apply(&"poison") and m.is_immune(&"burn") and not m.apply(&"burn"), "immune by id")
	m.clear()
	# PvE: no diminishing returns.
	for i in 4:
		check(m.apply(&"root") and is_equal_approx(m.remaining(&"root"), 2.0), "pve root %d full" % i)
		m.remove(&"root")
	# PvP: 2 s, 1 s, 0.5 s, then immune within 15 s; resets after the window.
	var p := make(true)
	var want := [2.0, 1.0, 0.5]
	for i in 3:
		check(p.apply(&"root") and is_equal_approx(p.remaining(&"root"), want[i]), "pvp root %d = %s" % [i, want[i]])
		p.remove(&"root")
	check(not p.apply(&"root"), "4th root within 15 s: immune")
	check(p.apply(&"stun") and is_equal_approx(p.remaining(&"stun"), 2.0), "DR is per group")
	p.remove(&"stun")
	check(p.apply(&"burn") and is_equal_approx(p.remaining(&"burn"), 4.0), "no DR on burn")
	steps(p, 15 * 60)
	check(p.apply(&"root") and is_equal_approx(p.remaining(&"root"), 2.0), "window expired: full again")
