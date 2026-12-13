## WP-4.E: element matrix (docs/03 draft), type resistance clamp, per-component resolution.
extends SceneTree

var failures := 0
var defs := DefRegistry.new()

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func ctx_for(skill: StringName, element: StringName = &"neutral", resist: Dictionary = {}) -> CombatContext:
	var c := CombatContext.new()
	c.attacker_attrs = {"PWR":10, "SPD":10, "DEX":10, "INS":10}
	c.skill_id = skill
	c.defender_element = element
	c.defender_resist = resist
	c.rng.seed = 3
	return c

func _initialize() -> void:
	check(defs.load_defs(), "defs")
	defs.combat_rules.crit_base = 0.0
	var block: Dictionary = defs.combat_rules.elements
	check(ElementMatrix.valid_rules(block), "data valid")
	_test_matrix(block)
	_test_rules(block)
	_test_resolver(block)
	print("Element failures: ", failures)
	quit(1 if failures else 0)

func _test_matrix(block: Dictionary) -> void:
	# Rows = attacker, columns = defender. A = 1.25, R = 0.8, S = 0.85, 1 = other.
	var order := ["neutral", "earth", "water", "fire", "wind", "divine", "occult"]
	var table := [
		[1, 1, 1, 1, 1, 1, 1],
		[1, 0.85, 1.25, 1, 0.8, 1, 1],
		[1, 0.8, 0.85, 1.25, 1, 1, 1],
		[1, 1, 0.8, 0.85, 1.25, 1, 1],
		[1, 1.25, 1, 0.8, 0.85, 1, 1],
		[1, 1, 1, 1, 1, 0.85, 1.25],
		[1, 1, 1, 1, 1, 1.25, 0.85]]
	for a in order.size():
		for d in order.size():
			var got := ElementMatrix.factor(StringName(order[a]), StringName(order[d]), block)
			check(is_equal_approx(got, table[a][d]), "%s→%s = %s (want %s)" % [order[a], order[d], got, table[a][d]])
	check(is_equal_approx(ElementMatrix.resist_factor({"slash": 2.0}, &"slash", block), 0.1), "r clamps to 0.9")
	check(is_equal_approx(ElementMatrix.resist_factor({"slash": -3}, &"slash", block), 1.5), "r clamps to -0.5")
	check(is_equal_approx(ElementMatrix.resist_factor({"slash": 0.3}, &"pierce", block), 1.0), "other type untouched")
	check(ElementMatrix.resist_factor({"slash": "x"}, &"slash", block) == null and ElementMatrix.resist_factor({"slash": NAN}, &"slash", block) == null, "bad r")

func _test_rules(block: Dictionary) -> void:
	for bad in [{"list": ["earth"]}, {"cycle": ["earth"]}, {"cycle": ["earth", "neutral"]}, {"cycle": ["earth", "lava"]},
			{"mutual": [["divine", "divine"]]}, {"mutual": [["divine", "earth"]]}, {"advantage": -1}, {"same": "x"},
			{"resist_min": 0.1}, {"resist_max": 1.0}, {"resist_min": 0.5, "resist_max": 0.4}]:
		check(not ElementMatrix.valid_rules(block.merged(bad, true)), "reject rules " + str(bad))
	var ok := {"element": "fire", "components": [{"type": "slash", "element": "fire", "ratio": 0.6}, {"type": "pierce", "element": "wind", "ratio": 0.4}]}
	check(DefRegistry.valid_skill_elements(ok, block), "valid components")
	for bad in [{"element": "lava"}, {"components": []}, {"components": [{"type": "slash", "element": "fire", "ratio": 0.5}]},
			{"components": [{"type": "fire", "element": "fire", "ratio": 1}]}, {"components": [{"type": "slash", "element": "lava", "ratio": 1}]},
			{"components": [{"type": "slash", "element": "fire", "ratio": 0}, {"type": "slash", "element": "fire", "ratio": 1}]}]:
		check(not DefRegistry.valid_skill_elements(bad, block), "reject skill " + str(bad))
	# A skill file with a bad element fails loading with a readable reason.
	var root := "user://wp4e_defs"
	for dir in ["weapons", "skills", "combos", "rules"]:
		DirAccess.make_dir_recursive_absolute(root.path_join(dir))
		for f in DirAccess.get_files_at("res://data/defs".path_join(dir)):
			if f.ends_with(".json"):
				var text := FileAccess.get_file_as_string("res://data/defs".path_join(dir).path_join(f))
				if f == "basic.json": text = text.replace("\"multiplier\"", "\"element\":\"lava\",\"multiplier\"")
				var out := FileAccess.open(root.path_join(dir).path_join(f), FileAccess.WRITE)
				out.store_string(text)
				out.close()
	var broken := DefRegistry.new()
	check(not broken.load_defs(root) and broken.load_error.begins_with("basic:"), "bad element rejected: " + broken.load_error)

func _test_resolver(_block: Dictionary) -> void:
	# Basic muay hit = 20 (test_damage), impact/neutral.
	check(CombatResolver.resolve(ctx_for(&"basic", &"fire"), defs).damage == 20, "neutral attack vs fire = 1")
	defs.skills[&"t_fire"] = {"id": "t_fire", "multiplier": 1.0, "flat": 0, "parryable": true, "poise_damage": 0, "element": "fire"}
	var vs_wind := CombatResolver.resolve(ctx_for(&"t_fire", &"wind"), defs)
	check(vs_wind.damage == 25 and vs_wind.components[0].element == &"fire" and vs_wind.components[0].type == &"impact", "fire→wind 1.25: 25")
	check(CombatResolver.resolve(ctx_for(&"t_fire", &"water"), defs).damage == 16, "fire vs water 0.8: 16")
	check(CombatResolver.resolve(ctx_for(&"t_fire", &"fire"), defs).damage == 17, "fire vs fire 0.85: 17")
	check(CombatResolver.resolve(ctx_for(&"t_fire", &"wind", {"impact": 0.5}), defs).damage == 13, "25 × (1-0.5) = 12.5 → 13")
	check(CombatResolver.resolve(ctx_for(&"t_fire", &"neutral", {"impact": 5}), defs).damage == 2, "r 5 → 0.9: 2")
	check(CombatResolver.resolve(ctx_for(&"t_fire", &"neutral", {"impact": -2}), defs).damage == 30, "r -2 → -0.5: 30")
	check(CombatResolver.resolve(ctx_for(&"t_fire", &"lava"), defs) == null, "unknown defender element")
	check(CombatResolver.resolve(ctx_for(&"t_fire", &"wind", {"impact": "high"}), defs) == null, "bad resist")
	# Two components, each with its own element and resistance, rounded separately, barrier in order.
	defs.skills[&"t_mix"] = {"id": "t_mix", "multiplier": 1.0, "flat": 0, "parryable": true, "poise_damage": 0,
		"components": [{"type": "slash", "element": "fire", "ratio": 0.6}, {"type": "pierce", "element": "wind", "ratio": 0.4}]}
	var mix := CombatResolver.resolve(ctx_for(&"t_mix", &"wind", {"pierce": 0.25}), defs)
	# slash/fire: 20 × .6 × 1.25 = 15; pierce/wind: 20 × .4 × .85 × .75 = 5.1 → 5
	check(mix.damage == 20 and mix.components.size() == 2, "mix total 20: %s" % [mix.components])
	check(mix.components[0] == {"type": &"slash", "element": &"fire", "amount": 15}, "slash part")
	check(mix.components[1] == {"type": &"pierce", "element": &"wind", "amount": 5}, "pierce part")
	var shielded := ctx_for(&"t_mix", &"wind", {"pierce": 0.25})
	shielded.defender_barrier = 17
	var s := CombatResolver.resolve(shielded, defs)
	check(s.components[0].amount == 0 and s.components[1].amount == 3 and s.barrier_absorbed == 17 and s.damage == 3, "barrier eats components in order")
	# The wai khru multiplier still applies before elements and barrier.
	var buffed := ctx_for(&"t_fire", &"wind")
	buffed.attacker_damage_mult = 1.05
	check(CombatResolver.resolve(buffed, defs).damage == 26, "20 × 1.05 × 1.25 = 26.25 → 26")
	defs.skills.erase(&"t_fire")
	defs.skills.erase(&"t_mix")
