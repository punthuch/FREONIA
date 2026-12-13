extends SceneTree

const Derived = preload("res://core/attributes/derived_stats.gd")

class SimRegistry extends DefRegistry:
	func set_sim_power(value: float) -> void:
		_weapons["muay"].power = value

func _initialize() -> void:
	var defs := SimRegistry.new()
	var fixed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/sim/fixtures/fixed_target.json"))
	var mirror: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/sim/fixtures/mirror.json"))
	if not defs.load_defs() or not fixed is Dictionary or not mirror is Dictionary:
		quit(1)
		return
	if fixed.schema != "fixed_target@1" or fixed.cases.size() != 15 or mirror.cases.size() != 15:
		quit(1)
		return
	defs.combat_rules.crit_base = mirror.crit_base
	var targets := {}
	var attackers := {}
	for row in mirror.cases:
		attackers["%d/%s" % [row.level, row.build]] = row
		if row.build == "สมดุล":
			var attrs := {}
			for key in row.attrs: attrs[key] = int(row.attrs[key])
			var stats := Derived.calculate(attrs)
			targets[int(row.level)] = [stats.max_hp, stats.armor + int(row.equipment)]
	var worst := 0
	var failures := 0
	print("| Level | Build | HP | Armor | Python | Godot | Delta | Hits | TTK seconds |")
	print("|---|---|---|---|---|---|---|---|---|")
	for row in fixed.cases:
		var key := "%d/%s" % [row.level, row.build]
		if not attackers.has(key) or not targets.has(int(row.level)):
			failures += 1
			continue
		var attacker: Dictionary = attackers[key]
		attackers.erase(key)
		var target: Array = targets[int(row.level)]
		var ctx := CombatContext.new()
		ctx.rng.seed = 1
		for id in attacker.attrs: ctx.attacker_attrs[id] = int(attacker.attrs[id])
		ctx.mastery = int(attacker.mastery)
		ctx.defender_armor = target[1]
		defs.set_sim_power(attacker.weapon_power)
		var result := CombatResolver.resolve(ctx, defs)
		if result == null or result.damage <= 0:
			failures += 1
			continue
		var hits := ceili(float(target[0]) / result.damage)
		var delta := absi(result.damage - int(row.damage))
		worst = maxi(delta, worst)
		if delta > 1 or row.hp != target[0] or row.armor != target[1] or row.attrs != attacker.attrs:
			failures += 1
		if row.hits != ceili(row.hp / row.damage): failures += 1
		print("| %d | %s | %d | %d | %d | %d | %d | %d | %.2f |" % [
			row.level, row.build, target[0], target[1], row.damage, result.damage, delta, hits, hits * mirror.interval])
	if not attackers.is_empty() or mirror.crit_base != 0 or mirror.interval != 0.45: failures += 1
	print("Fixed target cases: %d, max delta: %d, failures: %d" % [fixed.cases.size(), worst, failures])
	quit(1 if failures else 0)
