## WP-2.9 (decision half): perception, committed telegraph, attack choice, stagger, death,
## and a 5-minute seeded soak with the real ActionStateMachine (no stuck states).
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const STEP := 1.0 / 60.0
const SOAK_TICKS := 5 * 60 * 60

var failures := 0
var rules := {}
var events := Bus.new()
var telegraphs: Array = []
var last_resources: ActorResources

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func row(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/enemies/%s.json" % id))

func brain(id: String, seed_value: int = 3) -> EnemyBrain:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var b := EnemyBrain.new()
	check(b.setup(row(id), rules, rng), "setup " + id)
	b.telegraph_started.connect(func(action: StringName, ticks: int) -> void: telegraphs.append([action, ticks]))
	return b

func fsm_for(actions: Array) -> ActionStateMachine:
	var res := ActorResources.new()
	check(res.setup(&"e", {"max_hp":100,"max_mp":10,"max_stamina":80}, rules, events), "resources")
	last_resources = res
	var rows := []
	for id in actions:
		rows.append(JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/actions/%s.json" % id)))
	var fsm := ActionStateMachine.new()
	check(fsm.setup(&"e", res, events, rules, rows), "fsm")
	return fsm

func _initialize() -> void:
	rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/combat_rules.json"))
	_test_schema()
	_test_soldier()
	_test_dummy()
	_test_soak()
	events.free()
	print("Enemy AI failures: ", failures)
	quit(1 if failures else 0)

func _test_schema() -> void:
	for id in ["soldier_spear", "training_dummy"]: check(EnemyBrain.valid_def(row(id)), "valid " + id)
	var base := row("soldier_spear")
	var bad := [["schema", "enemy@2"], ["id", ""], ["actions", "spear_thrust"], ["actions", [""]], ["actions", [3]],
		["ai", null], ["ai", {"aggro_range":0, "attack_range":0, "telegraph":0}],
		["ai", {"aggro_range":8, "attack_range":9, "telegraph":0.4}], ["ai", {"aggro_range":8, "attack_range":2}],
		["ai", {"aggro_range":8, "attack_range":2, "telegraph":-1}],
		["ai", {"aggro_range":8, "attack_range":2, "telegraph":0.4, "mobile":"no"}],
		["ai", {"aggro_range":8, "attack_range":2, "telegraph":0.4, "attacks_enabled":1}]]
	for item in bad:
		var r := base.duplicate(true)
		r[item[0]] = item[1]
		check(not EnemyBrain.valid_def(r), "reject %s" % [item])
	var b := EnemyBrain.new()
	check(not b.setup(base, rules, null), "null rng")
	check(not b.setup(base, {}, RandomNumberGenerator.new()), "missing hz")
	check(b.setup(base, rules, RandomNumberGenerator.new()) and not b.setup(base, rules, RandomNumberGenerator.new()), "setup once")
	check(EnemyBrain.new().update(STEP, true, true, 1, true).state == &"idle", "unconfigured stays idle")

func _test_soldier() -> void:
	telegraphs.clear()
	var b := brain("soldier_spear")
	# Perception: aggro 8, attack range 2.5.
	var d := b.update(STEP, true, true, 8.01, true)
	check(d.state == &"idle" and not d.chase and not d.face, "outside aggro")
	d = b.update(STEP, true, true, 8.0, true)
	check(d.state == &"chase" and d.chase and d.face, "aggro at 8")
	d = b.update(STEP, true, false, 3.0, true)
	check(d.state == &"idle", "dead target ignored")
	d = b.update(STEP, true, true, 2.6, false)
	check(d.state == &"chase", "chase to range")

	# Telegraph 0.4 s = 24 ticks, committed even if the target steps out of attack range.
	d = b.update(STEP, true, true, 2.5, false)
	check(d.state == &"watch" and not d.chase and telegraphs.is_empty(), "busy FSM in range: watch, no telegraph")
	d = b.update(STEP, true, true, 2.5, true)
	check(d.state == &"telegraph" and d.face and not d.chase and telegraphs.size() == 1 and telegraphs[0][1] == 24, "telegraph starts")
	var chosen: StringName = telegraphs[0][0]
	check(chosen in [&"spear_thrust", &"spear_sweep"], "choice from actions")
	for i in 23:
		d = b.update(STEP, true, true, 4.0 if i > 10 else 2.0, true)
		check(d.start_action == &"" and d.state == &"telegraph", "telegraph tick %d" % i)
	check(b.telegraph_ticks_left() == 1, "1 tick left")
	d = b.update(STEP, true, true, 4.0, true)
	check(d.state == &"attack" and d.start_action == chosen, "attack on tick 24")
	d = b.update(STEP, true, true, 2.0, false)
	check(d.state == &"attack" and d.start_action == &"", "waits for FSM")
	d = b.update(STEP, true, true, 2.0, true)
	check(d.state == &"telegraph" and telegraphs.size() == 2, "next telegraph after FSM idle")

	# Losing the target, stagger and death cancel a telegraph.
	d = b.update(STEP, true, true, 9.0, true)
	check(d.state == &"idle" and b.telegraph_ticks_left() == 0, "aggro lost cancels")
	b.update(STEP, true, true, 2.0, true)
	d = b.update(STEP, true, true, 2.0, true, true)
	check(d.state == &"stagger" and not d.face, "stagger cancels")
	d = b.update(STEP, true, true, 2.0, true)
	check(d.state == &"telegraph", "recovers after stagger")
	d = b.update(STEP, false, true, 2.0, true)
	check(d.state == &"dead" and not d.face, "dead")
	for bad in [NAN, INF, -1.0]:
		check(brain("soldier_spear").update(STEP, true, true, bad, true).state == &"idle", "bad distance %s" % bad)

	# Attack choice is seeded: same seed, same sequence; both actions appear over time.
	var picks := {}
	var seq_a := _choices(11, 40)
	check(seq_a == _choices(11, 40), "deterministic choice")
	for p in seq_a: picks[p] = true
	check(picks.has(&"spear_thrust") and picks.has(&"spear_sweep"), "both actions chosen")

func _choices(seed_value: int, count: int) -> Array:
	telegraphs.clear()
	var b := brain("soldier_spear", seed_value)
	while telegraphs.size() < count:
		b.update(STEP, true, true, 1.0, true)
	return telegraphs.map(func(t: Array) -> StringName: return t[0])

func _test_dummy() -> void:
	telegraphs.clear()
	var b := brain("training_dummy")
	var d := b.update(STEP, true, true, 2.0, true)
	check(d.state == &"watch" and d.face and not d.chase, "immobile dummy watches")
	d = b.update(STEP, true, true, 1.5, true)
	check(d.state == &"telegraph" and telegraphs == [[&"muay_punch_jab", 60]], "slow 1 s telegraph")
	for i in 59: b.update(STEP, true, true, 1.0, true)
	d = b.update(STEP, true, true, 1.0, true)
	check(d.start_action == &"muay_punch_jab", "dummy jab")

	# attacks_enabled=false: same dummy perceives and faces, never telegraphs or attacks.
	telegraphs.clear()
	var passive_row := row("training_dummy")
	passive_row.ai.attacks_enabled = false
	var passive := EnemyBrain.new()
	check(passive.setup(passive_row, rules, RandomNumberGenerator.new()), "passive setup")
	passive.telegraph_started.connect(func(a: StringName, n: int) -> void: telegraphs.append([a, n]))
	for i in 600:
		d = passive.update(STEP, true, true, 1.0, true)
		check(d.state == &"watch" and d.face and not d.chase and d.start_action == &"", "passive tick %d" % i)
	check(telegraphs.is_empty(), "passive never telegraphs")

# 5 minutes at 60 Hz against a wandering, sometimes dying target. The real FSM runs the attacks.
# "Stuck" = alive, target alive within attack range, FSM idle, not staggered, yet no telegraph
# or attack for longer than one telegraph.
func _test_soak() -> void:
	for id in ["soldier_spear", "training_dummy"]:
		telegraphs.clear()
		var def := row(id)
		var b := brain(id, 77)
		var fsm := fsm_for(def.actions)
		var res := last_resources
		var world := RandomNumberGenerator.new()
		world.seed = 5
		var distance: float = def.ai.attack_range
		var target_alive := true
		var stagger_left := 0
		var waiting := 0
		var worst_wait := 0
		var attacks := 0
		var refused := 0
		var limit := roundi(def.ai.telegraph * 60) + 1
		for t in SOAK_TICKS:
			# Target repositions every second anywhere from point-blank to beyond aggro range.
			if t % 60 == 0: distance = world.randf_range(0.0, def.ai.aggro_range * 1.25)
			if world.randf() < 0.0005: target_alive = not target_alive
			if stagger_left == 0 and world.randf() < 0.0005: stagger_left = 90
			var staggered := stagger_left > 0
			stagger_left = maxi(0, stagger_left - 1)
			var idle := fsm.phase() == &"idle"
			var d := b.update(STEP, true, target_alive, distance, idle, staggered)
			check(d.state in EnemyBrain.STATES, "state valid")
			if d.start_action != &"":
				attacks += 1
				if not fsm.start(d.start_action): refused += 1
			fsm.tick(STEP)
			res.tick(STEP)
			var could: bool = target_alive and not staggered and idle and distance <= def.ai.attack_range
			waiting = waiting + 1 if could and d.state not in [&"telegraph", &"attack"] else 0
			worst_wait = maxi(worst_wait, waiting)
		print("%s soak: %d ticks, attacks %d, refused %d, longest idle-in-range wait %d ticks" % [id, SOAK_TICKS, attacks, refused, worst_wait])
		check(attacks > 50 and refused == 0 and worst_wait <= limit, "soak " + id)
