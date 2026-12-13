## WP-2.6: SkillExecutor (requirements, cooldown, atomic cost) and MasteryTrack.
extends SceneTree

const Stats = preload("res://core/attributes/derived_stats.gd")
const Model = preload("res://core/attributes/character_attributes.gd")
const Bus = preload("res://core/contracts/combat_bus.gd")
const STEP := 1.0 / 60.0
const CROC := &"warrior_crocodile_tail"

class FakeProgression extends SkillProgression:
	var level: int = 5
	var masteries := {&"muay_thai": 15}
	func class_level() -> int:
		return level
	func mastery_level(id: StringName) -> int:
		return masteries.get(id, 0)

var failures: int = 0
var defs := DefRegistry.new()
var events := Bus.new()
var levels: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func make_resources() -> ActorResources:
	var r := ActorResources.new()
	check(r.setup(&"p", Stats.calculate(Model.new().snapshot()), defs.combat_rules, events), "resources")
	return r

func run(executor: SkillExecutor, ticks: int) -> void:
	for _i in ticks: executor.tick(STEP)

func _initialize() -> void:
	check(defs.load_defs(), "load")
	_test_executor()
	_test_schema()
	_test_mastery()
	events.free()
	print("Skill failures: ", failures)
	quit(1 if failures else 0)

func _test_executor() -> void:
	var res := make_resources()
	var prog := FakeProgression.new()
	var ex := SkillExecutor.new()
	check(ex.setup(defs, res, prog), "setup")
	check(not ex.setup(defs, res, prog), "setup twice")
	check(not SkillExecutor.new().setup(null, res, prog) and not SkillExecutor.new().setup(defs, null, prog)
		and not SkillExecutor.new().setup(defs, res, null), "null setup")
	check(ex.check(&"basic") == &"unknown_skill" and ex.check(&"nope") == &"unknown_skill", "non-active skills")
	check(SkillExecutor.new().check(CROC) == &"unknown_skill", "unconfigured")

	# Requirements (docs/03: class level 5, mastery 15), checked without side effects.
	prog.level = 4
	check(ex.check(CROC) == &"class_level" and ex.use(CROC).is_empty(), "class level 4")
	prog.level = 5
	prog.masteries[&"muay_thai"] = 14
	check(ex.check(CROC) == &"mastery" and ex.use(CROC).is_empty(), "mastery 14")
	prog.masteries[&"muay_thai"] = 15
	check(res.current(&"sta") == 80 and ex.cooldown_ticks(CROC) == 0, "refusals had no side effects")

	# Use: 15 STA, 0 MP, 4 s cooldown = 240 ticks, timing for the FSM.
	check(ex.can_use(CROC), "can use at 5/15")
	var timing := ex.use(CROC)
	check(timing == {"skill_id": CROC, "windup": 0.3, "active": 0.15, "recovery": 0.4}, "timing")
	check(res.current(&"sta") == 65 and res.current(&"mp") == 110, "cost spent")
	check(ex.cooldown_ticks(CROC) == 240, "cooldown 240 ticks")
	check(ex.check(CROC) == &"cooldown" and ex.use(CROC).is_empty() and res.current(&"sta") == 65, "on cooldown")

	# Cooldown boundaries per tick.
	run(ex, 239)
	check(ex.cooldown_ticks(CROC) == 1 and ex.check(CROC) == &"cooldown", "tick 239")
	run(ex, 1)
	check(ex.cooldown_ticks(CROC) == 0 and ex.can_use(CROC), "tick 240 ready")
	check(not ex.use(CROC).is_empty(), "second use")
	ex.tick(3.99)
	check(ex.cooldown_ticks(CROC) == 1, "3.99 s leaves 1 tick")
	ex.tick(STEP)
	check(ex.can_use(CROC), "ready after 4 s in big steps")
	for bad in [0.0, -1.0, NAN, INF]: ex.tick(bad)

	# Insufficient cost is atomic: nothing spent, no cooldown, empty timing.
	check(res.spend(&"sta", res.current(&"sta") - 14), "drain to 14")
	check(ex.check(CROC) == &"cost", "cost reason")
	check(ex.use(CROC).is_empty() and res.current(&"sta") == 14 and ex.cooldown_ticks(CROC) == 0, "atomic refusal")
	check(res.heal(0) and res.spend(&"sta", 0), "resources still usable")
	res.tick(0.0)
	var res2 := make_resources()
	var ex2 := SkillExecutor.new()
	check(ex2.setup(defs, res2, prog), "setup 2")
	check(res2.spend(&"sta", 65) and ex2.can_use(CROC), "exactly 15 STA is enough")
	check(not ex2.use(CROC).is_empty() and res2.current(&"sta") == 0, "spend to 0")
	run(ex2, 240)
	check(ex2.check(CROC) == &"cost", "no STA after cooldown")
	check(res2.take_damage(10000) and res2.dead and ex2.check(CROC) == &"cost", "dead cannot use")

func _test_schema() -> void:
	var base: Dictionary = defs.skills[String(CROC)].duplicate(true)
	check(SkillExecutor.valid_active(base), "crocodile valid")
	var bad := [
		["kind", "passive"], ["mastery", ""], ["mastery", 3], ["cost", {}], ["cost", {"sta":-1}],
		["cost", {"sta":1.5}], ["cost", {"hp":1}], ["cost", {"stamina":15}], ["cost", {"mana":0}], ["cooldown", -1], ["cooldown", "4"],
		["requires", {"class_level":5}], ["requires", {"class_level":5, "mastery":101}],
		["requires", {"class_level":-1, "mastery":1}], ["timing", {"windup":0.3, "active":0, "recovery":0.4}],
		["timing", {"windup":-0.1, "active":0.1, "recovery":0.4}], ["timing", null],
	]
	for item in bad:
		var row := base.duplicate(true)
		row[item[0]] = item[1]
		check(not SkillExecutor.valid_active(row), "reject %s=%s" % item)
	# Old docs/03 cost keys give a clear rename message, and the registry reports it.
	var legacy := base.duplicate(true)
	legacy.cost = {"stamina":15, "mana":0}
	check(SkillExecutor.active_error(legacy).contains("\"stamina\" was renamed to \"sta\""), "rename message")
	check(SkillExecutor.active_error(base) == "", "no error for valid row")
	var root := "user://wp26_defs"
	for dir in ["weapons", "skills", "combos", "rules"]:
		DirAccess.make_dir_recursive_absolute(root.path_join(dir))
		for file in DirAccess.get_files_at("res://data/defs".path_join(dir)):
			if not file.ends_with(".json"): continue
			var text := FileAccess.get_file_as_string("res://data/defs".path_join(dir).path_join(file))
			if file == "warrior_crocodile_tail.json": text = JSON.stringify(legacy)
			var out := FileAccess.open(root.path_join(dir).path_join(file), FileAccess.WRITE)
			out.store_string(text)
			out.close()
	var registry := DefRegistry.new()
	check(not registry.load_defs(root) and registry.load_error.contains("renamed"), "registry rejects old keys")
	check(defs.load_error == "", "live registry has no error")

func _test_mastery() -> void:
	var rules := defs.combat_rules
	var track := MasteryTrack.new()
	check(track.configure(&"muay_thai", rules), "configure")
	track.leveled_up.connect(func(id: StringName, lv: int) -> void: levels.append([id, lv]))
	check(track.level == 0 and track.xp_to_next() == 10, "xp_to_next(0) = 10")

	var skill: Dictionary = defs.skills[String(CROC)]
	var hit := CombatResult.new()
	hit.hit = true
	for i in 9: check(track.record_hit(hit, skill), "hit %d" % i)
	check(track.level == 0 and track.xp == 9 and levels.is_empty(), "9 xp")
	check(track.record_hit(hit, skill) and track.level == 1 and track.xp == 0, "level 1 at 10")
	check(levels == [[&"muay_thai", 1]] and track.xp_to_next() == 12, "signal + next 12")

	# No xp: miss, parried, other mastery, skill without mastery, null.
	var miss := CombatResult.new()
	miss.quality = &"miss"
	var parried := CombatResult.new()
	parried.hit = true
	parried.parried = true
	var missed_hint := CombatResult.new()
	missed_hint.hit = true
	missed_hint.quality = &"miss"
	check(not track.record_hit(miss, skill) and not track.record_hit(parried, skill)
		and not track.record_hit(missed_hint, skill), "miss/parry")
	check(not track.record_hit(hit, {"mastery":"sword"}) and not track.record_hit(hit, defs.skills["basic"])
		and not track.record_hit(null, skill), "other mastery")
	check(track.xp == 0, "no xp gained")

	# Multi-level gain emits each level.
	levels.clear()
	check(track.add_xp(12 + 14 + 3), "bulk xp")
	check(track.level == 3 and track.xp == 3 and levels == [[&"muay_thai", 2], [&"muay_thai", 3]], "levels 2,3")
	check(not track.add_xp(0) and not track.add_xp(-5) and track.xp == 3, "non-positive xp")

	# Cap at 100: rejected silently afterwards.
	var top := MasteryTrack.new()
	check(top.configure(&"muay_thai", rules, 99, 0) and top.xp_to_next() == 208, "level 99 needs 208")
	check(top.add_xp(500) and top.level == 100 and top.xp == 0 and top.xp_to_next() == 0, "cap 100")
	check(not top.add_xp(1) and not top.record_hit(hit, skill) and top.level == 100 and top.xp == 0, "cap rejects")

	# Invalid configuration.
	check(not MasteryTrack.new().configure(&"", rules), "empty id")
	check(not MasteryTrack.new().configure(&"m", rules, 101), "level > cap")
	check(not MasteryTrack.new().configure(&"m", rules, -1), "negative level")
	check(not MasteryTrack.new().configure(&"m", rules, 0, 10), "xp >= next")
	check(not MasteryTrack.new().configure(&"m", rules, 100, 1), "xp at cap")
	check(not MasteryTrack.new().add_xp(1), "unconfigured")
	for item in [["mastery_cap", 0], ["mastery_cap", 101], ["mastery_xp_base", 0], ["mastery_xp_per_level", -1],
			["mastery_xp_base", 1.5], ["mastery_cap", null]]:
		var r := rules.duplicate(true)
		if item[1] == null: r.erase(item[0])
		else: r[item[0]] = item[1]
		check(not MasteryTrack.valid_rules(r), "reject rule %s=%s" % item)
