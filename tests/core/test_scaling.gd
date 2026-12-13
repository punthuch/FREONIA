extends SceneTree

var failures: int = 0

func check(ok: bool) -> void:
	if not ok:
		failures += 1
		print("FAIL ", get_stack())

func _initialize() -> void:
	var registry := DefRegistry.new()
	check(registry.load_defs())
	var attrs := {"PWR":10,"SPD":20,"END":30,"FOC":40,"MND":50,"KNO":60,"DEX":70,"INS":80}
	var expected := {"muay":41.0,"sword_single":48.0,"sword_dual":51.0,"sword_two_handed":30.0,
		"spear":51.0,"bow":64.0,"firearm":66.0,"cannon":61.0,"arcane":61.0,"healing":62.0}
	for id in expected:
		for mastery in [0, 1, 100]:
			var value: Variant = registry.attack(id, attrs, mastery)
			check(value != null and is_equal_approx(value, expected[id] * (1.0 + mastery / 200.0)))
	for invalid in [-1, 101, 1.0, NAN, INF, "1", null, true]:
		check(registry.attack("muay", attrs, invalid) == null)
	for invalid in [-1, INF, NAN, null, "10"]:
		check(registry.attack("muay", attrs.merged({"PWR":invalid}, true), 0) == null)
	check(registry.attack("muay", {}, 0) == null)
	check(registry.attack("bad", attrs, 0) == null)
	var row := {"schema":"weapon@1","id":"x","name_en":"x","name_th":"ทดสอบ",
		"weapon_power":10,"weights":{"PWR":1},"damage_type":"impact"}
	var rules := {"schema":"rules@1","mastery_divisor":200}
	for invalid in [0, -1, null, INF, NAN, true]:
		check(not registry.configure({"schema":"rules@1","mastery_divisor":invalid}, [row]))
	for invalid in [{"BAD":1},{"PWR":1.1,"SPD":-0.1},{"PWR":0.998},{"PWR":1.002},{"PWR":NAN},{}]:
		check(not registry.configure(rules, [row.merged({"weights":invalid}, true)]))
	check(not registry.configure(rules, [row, row]))
	check(not registry.configure(rules, [row.merged({"schema":"bad"}, true)]))
	check(not registry.configure({}, [row]))
	check(not registry.load_defs("res://nonexistent"))
	check(registry.attack("muay", attrs, 0) == 41.0)
	for boundary in [0.999, 1.001]:
		check(registry.configure(rules, [row.merged({"weights":{"PWR":boundary}}, true)]))
	print("Scaling failures: ", failures)
	quit(1 if failures else 0)
