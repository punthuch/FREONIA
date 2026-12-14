## WP-4.B: boss phases, enrage, phase-driven EnemyBrain actions, world boss schedule.
extends SceneTree

const HZ := 60
const STEP := 1.0 / 60.0

var failures := 0
var events: Array = []

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func boss_row() -> Dictionary:
	return {"schema": "enemy@1", "id": "boss_test", "label_key": "ENEMY_BOSS_TEST", "level": 10,
		"attributes": {"PWR": 20}, "weapon": "spear", "actions": ["a1"],
		"ai": {"aggro_range": 12, "attack_range": 3, "telegraph": 0.6},
		"boss": {
			"phases": [
				{"id": "p1", "hp_at_or_below": 1.0, "actions": ["a1", "a2"], "telegraph": 0.6},
				{"id": "p2", "hp_at_or_below": 0.6, "actions": ["a2", "a3"], "telegraph": 0.5, "damage_pct": 0.1},
				{"id": "p3", "hp_at_or_below": 0.3, "actions": ["a4"], "telegraph": 0.4, "damage_pct": 0.25}],
			"transition_sec": 2,
			"enrage": {"after_sec": 10, "damage_pct": 0.5, "telegraph_scale": 0.5},
			"world": {"respawn_min_sec": 60, "respawn_max_sec": 120, "announce_key": "BOSS_SPAWN_ANNOUNCE"}}}

func with(path: Array, value: Variant) -> Dictionary:
	var row := boss_row()
	var t: Variant = row
	for i in path.size() - 1: t = t[path[i]]
	if value == null: t.erase(path[-1])
	else: t[path[-1]] = value
	return row

func record(a: Variant = null, b: Variant = null, c: Variant = null) -> void:
	events.append([a, b, c].filter(func(x): return x != null))

func run(d: BossDirector, seconds: float, engaged := true) -> void:
	for _i in roundi(seconds * 60.0): d.advance(STEP, engaged)

func test_invalid() -> void:
	check(BossDirector.boss_error(boss_row()) == "", "fixture valid")
	var bad := {
		"no boss": with(["boss"], null),
		"empty phases": with(["boss", "phases"], []),
		"first not 1": with(["boss", "phases", 0, "hp_at_or_below"], 0.9),
		"not descending": with(["boss", "phases", 2, "hp_at_or_below"], 0.6),
		"threshold 0": with(["boss", "phases", 2, "hp_at_or_below"], 0),
		"dup phase": with(["boss", "phases", 1, "id"], "p1"),
		"no actions": with(["boss", "phases", 1, "actions"], []),
		"bad action": with(["boss", "phases", 1, "actions"], [""]),
		"neg telegraph": with(["boss", "phases", 1, "telegraph"], -0.1),
		"damage NaN": with(["boss", "phases", 1, "damage_pct"], NAN),
		"damage high": with(["boss", "phases", 1, "damage_pct"], 6),
		"transition": with(["boss", "transition_sec"], -1),
		"enrage after": with(["boss", "enrage", "after_sec"], 0),
		"enrage scale": with(["boss", "enrage", "telegraph_scale"], 1.5),
		"not enemy": with(["ai"], null),
	}
	for label in bad:
		check(BossDirector.boss_error(bad[label]) != "", "rejects " + label)
		check(not BossDirector.new().setup(bad[label], HZ), "setup rejects " + label)
	check(BossDirector.boss_error(with(["boss", "phases", 1, "actions"], [""])).begins_with("boss_test: p2"), "readable")
	check(BossDirector.boss_error(with(["boss", "enrage"], null)) == "", "enrage optional")
	var d := BossDirector.new()
	check(not d.setup(boss_row(), 0), "hz > 0")
	check(d.phase_id() == &"" and d.actions().is_empty() and d.damage_multiplier() == 1.0 and not d.on_health(1, 10), "unset inert")

func test_phases() -> void:
	var d := BossDirector.new()
	check(d.setup(boss_row(), HZ) and not d.setup(boss_row(), HZ), "setup once")
	events.clear()
	d.phase_changed.connect(record)
	d.transition_ended.connect(record)
	d.enraged.connect(record)
	check(d.phase_id() == &"p1" and d.actions() == ["a1", "a2"] and is_equal_approx(d.telegraph(), 0.6), "phase 1")
	check(not d.on_health(61, 100) and d.phase_index == 0, "61% stays")
	check(d.on_health(60, 100) and d.phase_id() == &"p2" and d.transitioning(), "60% enters phase 2")
	check(events == [[&"boss_test", &"p2", 1]], "phase signal")
	check(not d.on_health(100, 100) and d.phase_id() == &"p2", "healing never goes back")
	var ctx := CombatContext.new()
	ctx.attacker_id = &"boss_test"
	d.apply_to(ctx)
	check(is_equal_approx(ctx.attacker_damage_mult, 1.1), "phase damage via attacker_damage_mult")
	var other := CombatContext.new()
	other.attacker_id = &"player"
	d.apply_to(other)
	d.apply_to(null)
	check(other.attacker_damage_mult == 1.0, "only the boss's own hits")
	run(d, 1.0)
	check(d.transitioning() and d.enrage_ticks_left() == 600, "enrage timer paused in transition")
	run(d, 1.0)
	check(not d.transitioning() and events[-1] == [&"boss_test", &"p2"], "transition ends after 2 s")
	check(d.on_health(10, 100) and d.phase_id() == &"p3" and events.filter(func(e): return e.size() == 3).size() == 2, "skips to deepest phase once")
	check(not d.on_health(0, 100) and not d.on_health(5, 0), "death / bad max ignored")
	run(d, 2.0)
	run(d, 5.0, false)
	check(not d.enrage_active and d.enrage_ticks_left() == 600, "not engaged: timer holds")
	run(d, 9.0)
	check(not d.enrage_active, "9 s engaged")
	run(d, 1.0)
	check(d.enrage_active and events[-1] == [&"boss_test"], "enrage at 10 s engaged")
	check(is_equal_approx(d.damage_multiplier(), 1.25 * 1.5) and is_equal_approx(d.telegraph(), 0.2), "enrage stacks with phase")
	d.reset()
	check(d.phase_id() == &"p1" and not d.enrage_active and not d.transitioning() and d.enrage_ticks_left() == 600, "reset")
	for bad in [0.0, -1.0, NAN, INF]: d.advance(bad, true)
	check(d.enrage_ticks_left() == 600, "bad delta ignored")
	d.advance(1e9, true)
	check(d.enrage_active, "huge delta capped but still enrages")
	var z := BossDirector.new()
	check(z.setup(with(["boss", "transition_sec"], 0), HZ), "zero transition")
	events.clear()
	z.phase_changed.connect(record)
	z.transition_ended.connect(record)
	z.on_health(50, 100)
	check(not z.transitioning() and events.size() == 2, "zero transition ends at once")

func test_brain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var brain := EnemyBrain.new()
	check(not brain.set_actions(["x"], 0.5), "set_actions before setup")
	check(brain.setup(boss_row(), {"action_hz": HZ}, rng), "brain setup")
	var d := BossDirector.new()
	d.setup(boss_row(), HZ)
	check(brain.set_actions(d.actions(), d.telegraph()), "phase 1 actions")
	for bad in [[], [""], [1]]:
		check(not brain.set_actions(bad, 0.5), "rejects actions %s" % [bad])
	check(not brain.set_actions(["a"], -1.0) and not brain.set_actions(["a"], NAN), "rejects telegraph")
	var tele: Array = []
	brain.telegraph_started.connect(func(a, t): tele.append([a, t]))
	var fired: Array = []
	for _i in 400:
		var out := brain.update(STEP, true, true, 2.0, true)
		if out.start_action != &"": fired.append(out.start_action)
	check(not fired.is_empty() and fired.all(func(a): return a in [&"a1", &"a2"]), "phase 1 picks its actions")
	check(tele.all(func(x): return x[1] == 36), "phase 1 telegraph 0.6 s")
	d.on_health(20, 100)
	check(brain.set_actions(d.actions(), d.telegraph()), "phase 3 actions")
	tele.clear()
	fired.clear()
	for _i in 400:
		var out := brain.update(STEP, true, true, 2.0, true)
		if out.start_action != &"": fired.append(out.start_action)
	# The first one may be a telegraph started before the change; every later one is phase 3.
	check(fired.size() > 2 and fired.slice(1).all(func(a): return a == &"a4"), "phase 3 action")
	check(not tele.is_empty() and tele.all(func(x): return x[0] == &"a4" and x[1] == 24), "phase 3 telegraph 0.4 s")

func test_world() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var w := WorldBossSpawner.new()
	check(WorldBossSpawner.world_error(boss_row()) == "", "world valid")
	for bad in [with(["boss", "world"], null), with(["boss", "world", "respawn_min_sec"], 0),
			with(["boss", "world", "respawn_max_sec"], 30), with(["boss", "world", "respawn_min_sec"], 1.5),
			with(["boss", "world", "announce_key"], "")]:
		check(WorldBossSpawner.world_error(bad) != "", "world rejects")
	check(not w.setup(boss_row(), HZ, null) and not w.setup(boss_row(), HZ, rng, -1), "setup rejects")
	check(w.setup(boss_row(), HZ, rng, 5) and not w.setup(boss_row(), HZ, rng), "setup once")
	events.clear()
	w.spawned.connect(record)
	check(w.seconds_left() == 5 and not w.alive, "first spawn delay")
	for _i in 299: w.advance(STEP)
	check(not w.alive and w.seconds_left() == 1, "not yet")
	w.advance(STEP)
	check(w.alive and events == [[&"boss_test", "BOSS_SPAWN_ANNOUNCE"]], "spawned with announcement")
	w.advance(100.0)
	check(events.size() == 1, "no double spawn while alive")
	w.on_killed()
	var wait := w.seconds_left()
	check(not w.alive and wait >= 60 and wait <= 120, "respawn in [60, 120]: %d" % wait)
	w.on_killed()
	check(w.seconds_left() == wait, "second kill ignored")
	w.advance(float(wait) - 0.5)
	check(not w.alive, "just before")
	w.advance(0.5)
	check(w.alive and events.size() == 2, "respawned")
	# Same seed, same schedule.
	var times: Array = []
	for run_i in 2:
		var r := RandomNumberGenerator.new()
		r.seed = 99
		var s := WorldBossSpawner.new()
		s.setup(boss_row(), HZ, r)
		var seq: Array = []
		for _k in 5:
			s.advance(STEP)
			s.on_killed()
			seq.append(s.seconds_left())
			s.advance(1e9)
		times.append(seq)
	check(times[0] == times[1], "deterministic for a seed")

func _initialize() -> void:
	test_invalid()
	test_phases()
	test_brain()
	test_world()
	print("Boss failures: ", failures)
	quit(1 if failures else 0)
