## WP-2.13: auto-attack cycles family A at FSM idle, counts toward combos, stops on death/range/command.
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const Jab := &"muay_punch_jab"
const STEP := 1.0 / 60.0

var events := Bus.new()
var defs := DefRegistry.new()
var rules := {}
var actions: Array = []
var failures := 0
var resources: ActorResources
var starts: Array[StringName] = []
var reasons: Array[StringName] = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func build() -> Array:
	resources = ActorResources.new()
	check(resources.setup(&"p", {"max_hp":190,"max_mp":110,"max_stamina":80}, rules, events), "resources")
	var fsm := ActionStateMachine.new()
	check(fsm.setup(&"p", resources, events, rules, actions), "fsm")
	var combo := ComboResolver.new(defs)
	var auto := AutoAttack.new()
	check(auto.setup(fsm, combo, Jab), "auto setup")
	auto.stopped.connect(func(r: StringName) -> void: reasons.append(r))
	starts.clear()
	reasons.clear()
	return [fsm, auto]

## Runs ticks; tick i happens at time t0 + i*STEP. Returns any combo ids produced.
func run(fsm: ActionStateMachine, auto: AutoAttack, from: int, to: int, alive := true, near := true) -> Array:
	var combos := []
	for i in range(from, to):
		var id := auto.update(i * STEP, alive, near)
		if id != &"": combos.append(id)
		fsm.tick(STEP)
	return combos

func _initialize() -> void:
	check(defs.load_defs(), "defs")
	rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/combat_rules.json"))
	for id in [Jab, &"muay_kick_teep", &"dodge_roll"]:
		actions.append(JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/actions/%s.json" % id)))
	events.action_phase_changed.connect(func(_a, id: StringName, p: StringName) -> void:
		if p == &"windup": starts.append(id))

	# Setup guards.
	var parts := build()
	var fsm: ActionStateMachine = parts[0]
	var auto: AutoAttack = parts[1]
	check(not auto.setup(fsm, ComboResolver.new(defs), Jab), "setup twice")
	check(not AutoAttack.new().setup(null, ComboResolver.new(defs), Jab), "null fsm")
	check(not AutoAttack.new().setup(fsm, null, Jab), "null combo")
	check(not AutoAttack.new().setup(fsm, ComboResolver.new(defs), &""), "empty action")
	check(not AutoAttack.new().setup(RefCounted.new(), ComboResolver.new(defs), Jab), "fsm without API")
	check(not AutoAttack.new().engage(&"x"), "engage before setup")
	check(not auto.engage(&""), "empty target")
	check(run(fsm, auto, 0, 30).is_empty() and starts.is_empty(), "idle until engaged")

	# Cycle: one jab per idle FSM (24 ticks each = 0.4 s), only at idle, never cancelling recovery.
	parts = build()
	fsm = parts[0]
	auto = parts[1]
	check(auto.engage(&"dummy") and auto.active(), "engage")
	check(run(fsm, auto, 0, 72).is_empty(), "A,A,A makes no combo")
	check(starts == [Jab, Jab, Jab], "three jabs in 72 ticks")
	check(resources.current(&"sta") == 80 - 12, "4 STA each")

	# A,A (auto) + D (manual) = muay_monkey_sky.
	parts = build()
	fsm = parts[0]
	auto = parts[1]
	auto.engage(&"dummy")
	check(run(fsm, auto, 0, 30).is_empty() and starts == [Jab, Jab], "two auto jabs at t=0 and t=0.4")
	check(auto.command_family(&"atk_d", 30 * STEP) == &"muay_monkey_sky", "A,A + D = monkey sky")
	check(not auto.active() and reasons == [&"player_command"], "manual press stops auto")
	check(run(fsm, auto, 30, 90).is_empty() and starts.size() == 2, "no more auto after command")

	# A (auto) + B, A (manual) = tiger pounce through the same chain.
	parts = build()
	fsm = parts[0]
	auto = parts[1]
	auto.engage(&"dummy")
	run(fsm, auto, 0, 10)
	check(auto.command_family(&"atk_b", 10 * STEP) == &"", "A,B")
	check(auto.command_family(&"atk_a", 20 * STEP) == &"muay_tiger_pounce", "A,B,A = tiger pounce")

	# Gap > 0.6 s between auto A,A and manual D breaks the combo.
	parts = build()
	fsm = parts[0]
	auto = parts[1]
	auto.engage(&"dummy")
	run(fsm, auto, 0, 30)
	auto.cancel()
	check(auto.command_family(&"atk_d", 24 * STEP + 0.61) == &"", "late D")

	# Stops: target death, out of range, other command. Each emits once.
	parts = build()
	fsm = parts[0]
	auto = parts[1]
	auto.engage(&"dummy")
	run(fsm, auto, 0, 5)
	check(run(fsm, auto, 5, 60, false).is_empty() and not auto.active(), "dead stops")
	check(reasons == [&"target_dead"] and starts == [Jab], "one jab, reason target_dead")
	auto.engage(&"dummy")
	run(fsm, auto, 60, 61, true, false)
	check(not auto.active() and reasons == [&"target_dead", &"out_of_range"], "out of range")
	run(fsm, auto, 61, 120, true, false)
	check(starts == [Jab], "no attack while out of range")
	auto.engage(&"dummy")
	auto.cancel()
	auto.cancel()
	check(reasons.back() == &"player_command" and reasons.size() == 3, "cancel once")
	check(auto.update(NAN, true, true) == &"", "NaN time ignored")

	# No STA: auto waits (stays engaged), resumes when STA returns.
	parts = build()
	fsm = parts[0]
	auto = parts[1]
	check(resources.spend(&"sta", 78), "drain")
	auto.engage(&"dummy")
	run(fsm, auto, 0, 10)
	check(starts.is_empty() and auto.active(), "waits without STA")
	for i in 20: resources.tick(0.1)
	run(fsm, auto, 10, 11)
	check(starts == [Jab], "resumes with STA")

	events.free()
	print("Auto-attack failures: ", failures)
	quit(1 if failures else 0)
