extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const Jab := &"muay_punch_jab"
const Kick := &"muay_kick_teep"
const Roll := &"dodge_roll"
var events := Bus.new()
var history: Array[StringName] = []
var rules := {}
var actions: Array = []
var failures := 0
var resources: ActorResources

func check(ok: bool) -> void:
	if not ok:
		failures += 1
		print("FAIL ", get_stack())

func machine() -> ActionStateMachine:
	resources = ActorResources.new()
	check(resources.setup(&"a", {"max_hp":190,"max_mp":110,"max_stamina":80}, rules, events))
	var fsm := ActionStateMachine.new()
	check(fsm.setup(&"a", resources, events, rules, actions))
	history.clear()
	return fsm

func _initialize() -> void:
	events.action_phase_changed.connect(func(_actor, _id, p): history.append(p))
	rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/combat_rules.json"))
	for id in [Jab, Kick, Roll]:
		actions.append(JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/actions/%s.json" % id)))
	var f := machine()
	check(not f.start(&"missing") and not f.can_cancel_into(Roll))
	check(f.phase_tick() == 0 and f.phase_length_ticks() == 0 and f.action_id() == &"")
	check(f.start(Jab) and resources.current(&"sta") == 76)
	for i in range(24):
		var expected := &"windup" if i < 6 else (&"active" if i < 11 else &"recovery")
		check(f.phase() == expected)
		# WP-2.8 contract: tick within phase from data (jab 6/5/13), 0 on entry.
		var start := 0 if i < 6 else (6 if i < 11 else 11)
		var length := 6 if i < 6 else (5 if i < 11 else 13)
		check(f.phase_tick() == i - start and f.phase_length_ticks() == length and f.action_id() == Jab)
		check(f.can_cancel_into(Roll) == (expected != &"active"))
		check(f.can_cancel_into(Kick) == (expected == &"recovery"))
		if i == 6: check(not f.start(Roll))
		f.tick(1.0 / 60)
	check(history == [&"windup", &"active", &"recovery", &"idle"])
	check(f.phase_tick() == 0 and f.phase_length_ticks() == 0 and f.action_id() == &"")
	check(resources.current(&"sta") == 76)
	# Large delta lands mid-phase; dodge cancel enters a fresh phase at tick 0.
	check(f.start(Jab))
	f.tick(8.0 / 60)
	check(f.phase() == &"active" and f.phase_tick() == 2 and f.phase_length_ticks() == 5)
	f.tick(5.0 / 60)
	check(f.phase() == &"recovery" and f.phase_tick() == 2 and f.start(Roll))
	check(f.action_id() == Roll and f.phase() == &"windup" and f.phase_tick() == 0)
	f = machine()
	f = machine()
	check(f.start(Kick))
	f.tick(23.0 / 60)
	check(not f.start(Kick))
	f.tick(13.0 / 60)
	check(f.phase() == &"idle")
	check(f.start(Kick))
	f.tick(24.0 / 60)
	check(not f.start(Kick) and resources.current(&"sta") == 64)
	f.tick(12.0 / 60)
	check(f.phase() == &"windup" and resources.current(&"sta") == 56)
	check(f.start(Roll))
	f.tick(16.0 / 60)
	check(not f.start(Jab) and not f.start(Kick))
	f.tick(8.0 / 60)
	check(f.phase() == &"windup" and resources.current(&"sta") == 33)
	f.tick(17.0 / 60)
	check(f.start(Jab) and f.phase() == &"windup")
	f = machine()
	check(resources.spend(&"sta", 65) and f.start(Roll))
	f.tick(16.0 / 60)
	check(not f.start(Kick))
	f.tick(8.0 / 60)
	check(f.phase() == &"idle" and not f.start(Jab) and history.size() == 4)
	f = machine()
	check(f.start(Kick))
	for i in range(37): f.tick(0.016)
	f.tick(0.008)
	var irregular := history.duplicate()
	f = machine()
	check(f.start(Kick))
	f.tick(0.6)
	check(history == irregular and f.phase() == &"idle")
	var invalid := ActionStateMachine.new()
	check(not invalid.setup(&"a", resources, events, rules, [actions[0], actions[0]]))
	check(not invalid.setup(&"a", resources, events, rules, [actions[0].merged({"cost":{"sta":1.5}}, true)]))
	events.free()
	print("Action failures: ", failures)
	quit(1 if failures else 0)
