## WP-2.7: PoiseTracker break at exactly 0, break window, refill, parry/miss, signal.
extends SceneTree

const STEP := 1.0 / 60.0

var failures: int = 0
var broken_ids: Array[StringName] = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func hit(poise_damage: int, landed: bool = true, parried: bool = false) -> CombatResult:
	var r := CombatResult.new()
	r.hit = landed
	r.parried = parried
	r.poise_damage = poise_damage
	return r

func run(tracker: PoiseTracker, ticks: int) -> void:
	for _i in ticks: tracker.tick(STEP)

func make(rules: Dictionary) -> PoiseTracker:
	var t := PoiseTracker.new()
	check(t.configure(&"dummy", {"PWR":10, "SPD":10, "END":10, "FOC":10, "MND":10, "KNO":10, "DEX":10, "INS":10}, rules), "configure")
	t.broken.connect(func(id: StringName) -> void: broken_ids.append(id))
	return t

func _initialize() -> void:
	var defs := DefRegistry.new()
	check(defs.load_defs(), "load")
	var rules := defs.combat_rules
	var t := make(rules)
	check(t.maximum == 50 and t.current == 50 and not t.in_break(), "max from derived poise (30+END+PWR)")

	# Break at exactly 0, not before.
	for i in 4:
		var r := hit(10)
		check(not t.apply(r) and not r.broke_poise, "no break %d" % i)
	check(t.current == 10 and broken_ids.is_empty(), "10 left")
	var breaker := hit(10)
	check(t.apply(breaker) and breaker.broke_poise and t.current == 0 and t.in_break(), "break at 0")
	check(broken_ids == [&"dummy"], "signal once with id")

	# Hits during a break: no poise loss, no re-break, no extension.
	run(t, 60)
	var during := hit(40)
	check(not t.apply(during) and not during.broke_poise and t.current == 0, "no re-break")
	check(broken_ids.size() == 1, "no second signal")
	run(t, 29)
	check(t.in_break() and t.current == 0, "still in break at tick 89")
	run(t, 1)
	check(not t.in_break() and t.current == 50, "break ends at 1.5 s and refills at once")

	# Reset after 3 s without being hit; a new hit restarts the timer.
	t.apply(hit(10))
	run(t, 120)
	t.apply(hit(10))
	check(t.current == 30, "two hits")
	run(t, 179)
	check(t.current == 30, "not refilled at 179 ticks")
	run(t, 1)
	check(t.current == 50, "refilled at 3 s")

	# Parry, miss and zero-poise hits never reduce poise.
	var parry := hit(10, true, true)
	check(not t.apply(parry) and not parry.broke_poise and t.current == 50, "parry")
	check(not t.apply(hit(10, false)) and t.current == 50, "miss")
	check(not t.apply(hit(0)) and t.current == 50, "zero poise damage")
	check(not t.apply(null), "null result")

	# Overkill clamps to 0 and breaks.
	t.apply(hit(30))
	var over := hit(30)
	check(t.apply(over) and over.broke_poise and t.current == 0, "overkill breaks")
	check(broken_ids.size() == 2, "second break signal")

	# Resolver result: a parried hit has 0 poise damage end to end.
	var ctx := CombatContext.new()
	ctx.attacker_attrs = {"PWR":10, "SPD":10, "DEX":10, "INS":10}
	ctx.defense_state = &"parry_window"
	ctx.rng.seed = 1
	var fresh := make(rules)
	var parried := CombatResolver.resolve(ctx, defs)
	check(parried.parried and not fresh.apply(parried) and fresh.current == fresh.maximum, "resolver parry")
	ctx.defense_state = &"none"
	var landed := CombatResolver.resolve(ctx, defs)
	check(not fresh.apply(landed) and fresh.current == fresh.maximum - 10, "resolver hit")

	# Durations come from rules.
	var fast := rules.duplicate(true)
	fast.poise_break_sec = 0.5
	fast.poise_reset_sec = 1.0
	var quick := make(fast)
	quick.apply(hit(50))
	run(quick, 29)
	check(quick.in_break(), "short break tick 29")
	run(quick, 1)
	check(not quick.in_break() and quick.current == 50, "short break ends at 0.5 s")
	quick.apply(hit(5))
	run(quick, 60)
	check(quick.current == 50, "short reset at 1 s")

	# Invalid configuration and ticks.
	var bad := PoiseTracker.new()
	check(not bad.configure(&"x", {"PWR":10}, rules), "missing END")
	check(not bad.configure(&"x", {"PWR":10, "END":10}, {}), "missing rules")
	check(not bad.configure(&"x", {"PWR":10, "END":10}, {"poise_break_sec":0, "poise_reset_sec":3}), "zero break")
	check(not bad.apply(hit(10)) and bad.maximum == 0, "unconfigured tracker ignores hits")
	run(t, 90)
	t.apply(hit(10))
	t.tick(-1.0)
	t.tick(NAN)
	t.tick(INF)
	check(t.current == 40, "invalid deltas ignored")

	print("Poise failures: ", failures)
	quit(1 if failures else 0)
