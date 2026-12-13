extends SceneTree

var failures: int = 0
var defs := DefRegistry.new()
var ctx := CombatContext.new()

func check(ok: bool) -> void:
	if not ok:
		failures += 1
		print("FAIL ", get_stack())

func resolve() -> CombatResult:
	return CombatResolver.resolve(ctx, defs)

func _initialize() -> void:
	check(defs.load_defs())
	# WP-2.7: crits now roll ctx.rng; pin crit_base to 0 so these WP-1.3 tables stay exact.
	# Crit selection itself is covered by test_quality.gd with fixed seeds.
	defs.combat_rules.crit_base = 0.0
	ctx.rng.seed = 7
	ctx.attacker_attrs = {"PWR":10, "SPD":10, "DEX":10, "INS":10}
	var expected := {"glancing":10, "normal":20, "critical":30, "weak_point":35, "perfect":40}
	for hint in expected:
		ctx.quality_hint = hint
		var r := resolve()
		check(r.hit and r.damage == expected[hint] and r.quality == hint)
		check(r.poise_damage == 10 and not r.broke_poise)
		check(r.components == [{"type":&"impact","element":&"neutral","amount":r.damage}])
	ctx.assisted = true
	check(resolve().damage == 18 and resolve().quality == &"normal")
	ctx.quality_hint = &"critical"
	check(resolve().damage == 27)
	ctx.assisted = false
	ctx.quality_hint = &"normal"
	ctx.defense_state = &"guard"
	check(resolve().damage == 12)
	ctx.defense_state = &"shield"
	check(resolve().damage == 7)
	ctx.defender_armor = 200
	check(resolve().damage == 4)
	ctx.defense_state = &"parry_window"
	var parry := resolve()
	check(parry.hit and parry.parried and parry.damage == 0 and parry.poise_damage == 0)
	ctx.skill_id = &"warrior_crocodile_tail"
	check(not resolve().parried and resolve().damage == 18 and resolve().poise_damage == 20)
	ctx.quality_hint = &"miss"
	var miss := resolve()
	check(not miss.hit and not miss.parried and miss.components.is_empty() and miss.damage == 0 and miss.poise_damage == 0)
	ctx.quality_hint = &"normal"
	# WP-2.7: a landed, unparried hit draws ctx.rng exactly once (replaces the WP-1.3 "never touch rng" check).
	for seed_value in [1, 345]:
		ctx.rng.seed = seed_value
		var reference := RandomNumberGenerator.new()
		reference.seed = seed_value
		reference.randf()
		check(resolve().damage == 18 and ctx.rng.state == reference.state)
	check(CombatResolver.resolve(null, defs) == null and CombatResolver.resolve(ctx, null) == null)
	var invalid := {"defender_armor":-1,"weapon_id":&"bad","skill_id":&"bad","mastery":101,
		"attacker_attrs":{},"quality_hint":&"bad","defense_state":&"bad"}
	for field in invalid:
		var old: Variant = ctx.get(field)
		ctx.set(field, invalid[field])
		check(resolve() == null)
		ctx.set(field, old)
	ctx.mastery = -1
	check(resolve() == null)
	# Q-11 contract: attacker_damage_mult multiplies before rounding and before barrier.
	ctx.mastery = 0
	ctx.skill_id = &"basic"
	ctx.defense_state = &"none"
	ctx.defender_armor = 0
	ctx.defender_barrier = 0
	ctx.quality_hint = &"normal"
	check(resolve().damage == 20)
	ctx.attacker_damage_mult = 1.05
	check(resolve().damage == 21)
	ctx.attacker_damage_mult = 1.025
	check(resolve().damage == 21)   # 20.5 rounds away from zero
	ctx.attacker_damage_mult = 0.0
	var zero := resolve()
	check(zero.hit and zero.damage == 0)
	ctx.attacker_damage_mult = 1.5
	ctx.defender_barrier = 5
	var shielded := resolve()
	check(shielded.damage == 25 and shielded.barrier_absorbed == 5)   # (20 x 1.5) - 5, not (20 - 5) x 1.5
	ctx.defender_barrier = 0
	for bad in [NAN, INF, -INF, -0.01]:
		ctx.attacker_damage_mult = bad
		check(resolve() == null)
	ctx.attacker_damage_mult = 1.0
	check(CombatContext.new().attacker_damage_mult == 1.0)
	print("Damage failures: ", failures)
	quit(1 if failures else 0)
