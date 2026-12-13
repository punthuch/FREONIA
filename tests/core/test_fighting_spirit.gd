extends SceneTree

var failures := 0
var changes: Array[int] = []

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func strike(a: StringName, d: StringName, quality: StringName = &"normal", parry := false, broken := false) -> CombatEvent:
	var e := CombatEvent.new()
	e.context = CombatContext.new()
	e.context.attacker_id = a
	e.context.defender_id = d
	e.result = CombatResult.new()
	e.result.hit = true
	e.result.quality = quality
	e.result.parried = parry
	e.result.broke_poise = broken
	return e

func changed(actor: StringName, res: StringName, value: int, cap: int) -> void:
	check(actor == &"a" and res == &"fspirit" and cap == 100, "payload")
	changes.append(value)

func _initialize() -> void:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/fighting_spirit_rules.json"))
	var s := FightingSpirit.new()
	s.resource_changed.connect(changed)
	check(not s.setup(&"", rules) and not s.setup(&"a", {}), "bad setup")
	for bad in [0, -1, 1.2, INF, "60", null]:
		check(not s.setup(&"a", rules.merged({"hz":bad}, true)), "invalid rate")
	check(s.setup(&"a", rules) and not s.setup(&"a", rules) and s.current == 0, "setup")
	s.on_combat_event(null)
	s.on_combat_event(CombatEvent.new())
	s.on_combat_event(strike(&"b", &"c"))
	s.on_combo_triggered(&"b", &"x")
	s.on_combat_event(strike(&"a", &"b", &"normal", true))
	var miss := strike(&"a", &"b")
	miss.result.hit = false
	s.on_combat_event(miss)
	check(changes.is_empty(), "ignored events")
	var hit := strike(&"a", &"b")
	s.on_combat_event(hit)
	for q in [&"critical", &"weak_point", &"perfect"]:
		s.on_combat_event(strike(&"a", &"b", q))
	s.on_combat_event(hit)
	s.on_combat_event(strike(&"b", &"a", &"normal", true))
	s.on_combo_triggered(&"a", &"x")
	s.on_combat_event(strike(&"a", &"b", &"critical", false, true))
	check(changes == [3,8,13,18,28,36,47], "gains and dedup")
	for i in 10:
		s.on_combo_triggered(&"a", &"x")
	check(s.current == 100 and changes.count(100) == 1, "cap")
	var count := changes.size()
	for amount in [0, -1, 101, 1.0, "1", true, null]:
		check(not s.spend(amount) and s.current == 100 and changes.size() == count, "atomic failure")
	s.advance(299.0 / 60)
	check(s.current == 100, "299")
	s.advance(1.0 / 60)
	check(s.current == 100, "300")
	s.advance(5.0 / 60)
	check(s.current == 100 and s.spend(1) and changes.back() == 99, "305")
	s.advance(1.0 / 60)
	check(s.current == 98 and changes.back() == 98, "306")
	s.advance(0.08)
	s.on_combat_event(strike(&"b", &"a"))
	for delta in [NAN, INF, -1.0, 0.003, 4.977, 0.11]:
		s.advance(delta)
	check(s.current == 98, "reset on damage")
	s.on_combat_event(strike(&"b", &"c"))
	s.advance(0.01)
	check(s.current == 97, "irregular steps")
	s.on_actor_died(&"b")
	check(s.spend(97) and s.current == 0, "exact")
	s.on_combo_triggered(&"a", &"x")
	s.on_actor_died(&"a")
	s.on_combo_triggered(&"a", &"x")
	s.on_combat_event(strike(&"a", &"b"))
	s.advance(20)
	check(not s.spend(1) and s.current == 8, "dead")
	s.revive()
	check(s.current == 0 and changes.back() == 0, "revive")
	s.on_combo_triggered(&"a", &"x")
	s.advance(100)
	check(s.current == 0 and changes.back() == 0, "floor")
	print("FightingSpirit failures: ", failures)
	quit(int(failures > 0))
