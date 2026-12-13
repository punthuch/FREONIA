## WP-3.10 core: wai khru ritual (hold, cancel on hit/release), buff +damage/+poise, duration, cooldown.
extends SceneTree

const STEP := 1.0 / 60.0
const RULES := {"poise_break_sec": 1.5, "poise_reset_sec": 3.0}

var failures: int = 0
var defs := DefRegistry.new()
var seen: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func run(w: WaiKhru, seconds: float) -> void:
	for _i in roundi(seconds * 60.0): w.tick(STEP)

func landed(damage: int = 0) -> CombatResult:
	var r := CombatResult.new()
	r.hit = true
	r.damage = damage
	if damage > 0: r.components = [{"element": &"neutral", "amount": damage}]
	return r

func attack_ctx() -> CombatContext:
	var ctx := CombatContext.new()
	ctx.attacker_attrs = {"PWR":10, "SPD":10, "DEX":10, "INS":10}
	ctx.rng.seed = 7
	return ctx

func on_started() -> void: seen.append("start")
func on_cancelled(reason: StringName) -> void: seen.append("cancel:" + reason)
func on_buff() -> void: seen.append("buff")
func on_end() -> void: seen.append("end")

func make(def: Dictionary, poise: PoiseTracker = null) -> WaiKhru:
	var w := WaiKhru.new()
	check(w.setup(def, poise), "setup")
	w.ritual_started.connect(on_started)
	w.ritual_cancelled.connect(on_cancelled)
	w.buff_started.connect(on_buff)
	w.buff_ended.connect(on_end)
	return w

func _initialize() -> void:
	check(defs.load_defs(), "defs")
	defs.combat_rules.crit_base = 0.0
	var def: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/effects/wai_khru.json"))
	check(WaiKhru.valid_def(def), "data valid")
	check(def.ritual_sec == 3 and def.duration_sec == 60 and def.cooldown_sec == 120, "draft timings 3/60/120")
	check(is_equal_approx(def.damage_pct, 0.05) and def.poise_bonus == 10, "draft +5% damage, +10 poise")
	for bad in [{"schema": "effect@1"}, {"ritual_sec": 0}, {"duration_sec": -1}, {"cooldown_sec": -1},
			{"damage_pct": 1.5}, {"damage_pct": "0.05"}, {"poise_bonus": 2.5}, {"poise_bonus": -1}, {"label_key": ""}, {"id": ""}]:
		check(not WaiKhru.valid_def(def.merged(bad, true)), "reject " + str(bad))
	var missing: Dictionary = def.duplicate()
	missing.erase("cooldown_sec")
	check(not WaiKhru.valid_def(missing), "reject missing key")
	var once := WaiKhru.new()
	check(once.setup(def) and not once.setup(def), "setup once")
	check(not WaiKhru.new().start(), "no start before setup")

	var poise := PoiseTracker.new()
	check(poise.configure(&"player", {"PWR": 10, "END": 10}, RULES), "poise")
	var base := poise.maximum
	var w := make(def, poise)

	# Full ritual: no buff until 3 s pass.
	check(w.start() and w.in_ritual() and not w.start(), "start once")
	run(w, 1.5)
	check(is_equal_approx(w.ritual_progress(), 0.5) and not w.buff_active(), "half way, no buff yet")
	run(w, 1.5)
	check(not w.in_ritual() and w.buff_active(), "buff after 3 s")
	check(poise.maximum == base + 10 and poise.current == base + 10, "+10 poise")
	check(is_equal_approx(w.damage_multiplier(), 1.05), "x1.05 damage")
	var ctx := attack_ctx()
	var plain := CombatResolver.resolve(ctx, defs)
	ctx = attack_ctx()
	check(w.apply_to(ctx) and is_equal_approx(ctx.attacker_damage_mult, 1.05), "context multiplier 1.05")
	var buffed := CombatResolver.resolve(ctx, defs)
	check(plain.damage == 20 and buffed.damage == 21, "20 → 21 through the resolver")
	var shielded := attack_ctx()
	shielded.defender_barrier = 5
	check(w.apply_to(shielded) and CombatResolver.resolve(shielded, defs).damage == 16, "bonus before barrier: 21 - 5")
	var stacked := attack_ctx()
	stacked.attacker_damage_mult = 2.0
	check(w.apply_to(stacked) and is_equal_approx(stacked.attacker_damage_mult, 2.1), "multiplies, never overwrites")
	check(not w.apply_to(null), "null ctx")
	check(not w.notify_hit(landed()) and w.buff_active(), "hits after the ritual keep the buff")
	check(not w.start(), "cooldown blocks a new ritual")

	# Buff ends after 60 s (counted from completion); poise returns to base.
	run(w, 59.0)
	check(w.buff_active(), "still active at 59 s")
	run(w, 1.0)
	check(not w.buff_active() and poise.maximum == base and poise.current == base, "ends at 60 s, poise back")
	var after := attack_ctx()
	check(not w.apply_to(after) and after.attacker_damage_mult == 1.0 and is_equal_approx(w.damage_multiplier(), 1.0), "no bonus after")
	check(not w.start(), "cooldown still running at 60 s")
	run(w, 60.0)
	check(w.cooldown_left() == 0.0 and w.start(), "cooldown over at 120 s")
	check(seen == ["start", "buff", "end", "start"], "signals " + str(seen))

	# A hit during the ritual cancels it: no buff, no cooldown.
	run(w, 2.0)
	var blocked := CombatResult.new()
	check(not w.notify_hit(blocked) and w.in_ritual(), "a miss does not cancel")
	check(w.notify_hit(landed(5)) and not w.in_ritual(), "a landed hit cancels")
	run(w, 5.0)
	check(not w.buff_active() and poise.maximum == base and w.cooldown_left() == 0.0, "cancelled: no buff, no cooldown")
	check(seen.back() == "cancel:hit", "cancel reason hit")

	# Releasing the hold cancels too.
	check(w.start(), "restart")
	run(w, 2.9)
	w.release()
	run(w, 1.0)
	check(not w.buff_active() and seen.back() == "cancel:released", "release cancels")

	# Poise bonus never refills a broken pool beyond the bonus, and lowering it clamps.
	check(w.start(), "again")
	run(w, 3.0)
	poise.current = 3
	w.reset()
	check(not w.buff_active() and poise.maximum == base and poise.current == 3, "reset ends buff, keeps damage taken")
	check(w.cooldown_left() == 0.0 and w.start(), "reset clears cooldown")
	run(w, 3.0)
	check(poise.current == 13, "bonus adds to the current pool")
	check(not poise.set_bonus(-1) and poise.bonus == 10, "negative bonus rejected")
	w.tick(INF)
	w.tick(-1.0)
	w.tick(NAN)
	check(w.buff_active() and poise.bonus == 10, "invalid deltas ignored")

	# Works without a poise tracker.
	var solo := make(def)
	check(solo.start(), "solo start")
	run(solo, 3.0)
	check(solo.buff_active(), "solo buff")

	print("WaiKhru failures: ", failures)
	quit(1 if failures else 0)
