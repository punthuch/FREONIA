extends SceneTree

var failures: int = 0

func check(ok: bool) -> void:
	if not ok:
		failures += 1
		print("FAIL ", get_stack())

func _initialize() -> void:
	var defs := DefRegistry.new()
	check(defs.load_defs())
	# WP-2.7: crits roll ctx.rng; pin crit_base to 0 so the defense table stays exact.
	defs.combat_rules.crit_base = 0.0
	var ctx := CombatContext.new()
	ctx.rng.seed = 7
	ctx.attacker_attrs = {"PWR":10,"SPD":10,"DEX":10,"INS":10}
	var modes := {"none":20,"guard":12,"shield":7,"parry_window":0}
	for mode in modes:
		ctx.defense_state = mode
		for pool in [0, 3, 7, 12, 20, 25]:
			ctx.defender_barrier = pool
			var result := CombatResolver.resolve(ctx, defs)
			check(result.damage == maxi(0, modes[mode] - pool))
			check(result.barrier_absorbed == mini(pool, modes[mode]))
			check(result.poise_damage == (0 if mode == "parry_window" else 10))
			check(result.parried == (mode == "parry_window") and ctx.defender_barrier == pool)
			ctx.quality_hint = &"miss"
			var miss := CombatResolver.resolve(ctx, defs)
			check(not miss.hit and not miss.parried and miss.barrier_absorbed == 0)
			ctx.quality_hint = &"normal"
	ctx.defense_state = &"guard+shield"
	check(CombatResolver.resolve(ctx, defs) == null)
	ctx.defense_state = &"none"
	ctx.defender_barrier = -1
	check(CombatResolver.resolve(ctx, defs) == null)
	var parts: Array[Dictionary] = [{"type":"first","amount":2.5},{"type":"second","amount":3.5},{"type":"third","amount":-2}]
	var out := CombatResult.new()
	check(CombatResolver._apply_components(out, parts, 4))
	check(out.damage == 3 and out.barrier_absorbed == 4)
	check(out.components[0].amount == 0 and out.components[1].amount == 3 and out.components[2].amount == 0)
	check(parts[0].amount == 2.5)
	check(CombatResolver._apply_components(out, parts, 9) and out.damage == 0 and out.barrier_absorbed == 7)
	check(not CombatResolver._apply_components(out, parts, -1))
	parts[1].amount = INF
	check(not CombatResolver._apply_components(out, parts, 0) and out.barrier_absorbed == 7)
	print("Defense failures: ", failures)
	quit(1 if failures else 0)
