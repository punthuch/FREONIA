extends SceneTree

const Derived = preload("res://core/attributes/derived_stats.gd")

class SimRegistry extends DefRegistry:
	func set_sim_power(value: float) -> void:
		_weapons["muay"].power = value

func _initialize() -> void:
	var defs := SimRegistry.new()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/sim/fixtures/mirror.json"))
	if not defs.load_defs() or not data is Dictionary or data.get("schema") != "simfixture@1" or data.cases.size() != 15:
		quit(1)
		return
	# The Python mirror has no crit roll; the fixture pins crit_base (see its crit_note).
	defs.combat_rules.crit_base = data.get("crit_base", 0.0)
	var seen := {}
	var worst := 0
	var failures := 0
	print("Python source: ", data.source_commit)
	print("| Level | Build | HP | Armor | Python | Godot | Delta | Hits | TTK seconds |")
	print("|---|---|---|---|---|---|---|---|---|")
	for row in data.cases:
		var key := "%d/%s" % [row.level, row.build]
		if seen.has(key): failures += 1
		seen[key] = true
		defs.set_sim_power(row.weapon_power)
		var ctx := CombatContext.new()
		for id in row.attrs:
			ctx.attacker_attrs[id] = int(row.attrs[id])
		ctx.mastery = int(row.mastery)
		var stats := Derived.calculate(ctx.attacker_attrs)
		ctx.defender_armor = stats.armor + int(row.equipment)
		var result := CombatResolver.resolve(ctx, defs)
		if result == null or result.damage <= 0:
			failures += 1
			continue
		var delta := absi(result.damage - int(row.damage))
		worst = maxi(worst, delta)
		if delta > 1 or stats.max_hp != row.hp or ctx.defender_armor != row.armor:
			failures += 1
		var hits := ceili(float(stats.max_hp) / result.damage)
		print("| %d | %s | %d | %d | %d | %d | %d | %d | %.2f |" % [
			row.level, row.build, stats.max_hp, ctx.defender_armor, row.damage,
			result.damage, delta, hits, hits * data.interval])
	print("Mirror cases: %d, max delta: %d, failures: %d" % [seen.size(), worst, failures])
	quit(1 if failures else 0)
