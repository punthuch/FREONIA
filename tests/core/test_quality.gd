## WP-2.7: strike quality selection (highest eligible, no stacking), crit RNG, break floor.
extends SceneTree

const CRIT_SEED := 28    # first randf() = 0.0386 < 0.05
const NORMAL_SEED := 1   # first randf() = 0.3296

var failures: int = 0
var defs := DefRegistry.new()
var ctx := CombatContext.new()

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func resolve(seed_value: int) -> CombatResult:
	ctx.rng.seed = seed_value
	return CombatResolver.resolve(ctx, defs)

func reset() -> void:
	ctx = CombatContext.new()
	ctx.attacker_attrs = {"PWR":10, "SPD":10, "DEX":10, "INS":10}

func _initialize() -> void:
	check(defs.load_defs(), "load")
	check(is_equal_approx(defs.combat_rules.crit_base, 0.05), "crit_base from rules")
	reset()

	# Crit by seed: same hint, the fixed seed decides.
	var r := resolve(NORMAL_SEED)
	check(r.quality == &"normal" and r.damage == 20, "no crit")
	r = resolve(CRIT_SEED)
	check(r.quality == &"critical" and r.damage == 30, "seeded crit")

	# Highest eligible wins: glancing + crit -> critical; weak_point/perfect + crit stay.
	var with_crit := {"glancing":[&"critical", 30], "normal":[&"critical", 30], "critical":[&"critical", 30],
		"weak_point":[&"weak_point", 35], "perfect":[&"perfect", 40]}
	for hint in with_crit:
		ctx.quality_hint = hint
		r = resolve(CRIT_SEED)
		check(r.quality == with_crit[hint][0] and r.damage == with_crit[hint][1], "crit " + hint)
	ctx.quality_hint = &"glancing"
	r = resolve(NORMAL_SEED)
	check(r.quality == &"glancing" and r.damage == 10, "glancing without crit")

	# Assisted perfect is demoted to normal, then may still crit; assist multiplier applies once.
	ctx.quality_hint = &"perfect"
	ctx.assisted = true
	r = resolve(NORMAL_SEED)
	check(r.quality == &"normal" and r.damage == 18, "assisted perfect")
	r = resolve(CRIT_SEED)
	check(r.quality == &"critical" and r.damage == 27, "assisted perfect + crit")
	ctx.assisted = false

	# Break floor: raise to critical, never multiply on top of quality or crit.
	ctx.defender_in_break = true
	var in_break := {"glancing":[&"critical", 30], "normal":[&"critical", 30], "critical":[&"critical", 30],
		"weak_point":[&"weak_point", 35], "perfect":[&"perfect", 40]}
	for hint in in_break:
		ctx.quality_hint = hint
		for seed_value in [NORMAL_SEED, CRIT_SEED]:
			r = resolve(seed_value)
			check(r.quality == in_break[hint][0] and r.damage == in_break[hint][1], "break %s %d" % [hint, seed_value])
	ctx.quality_hint = &"perfect"
	ctx.assisted = true
	r = resolve(NORMAL_SEED)
	check(r.quality == &"critical" and r.damage == 27, "assisted perfect in break")
	ctx.assisted = false
	ctx.quality_hint = &"normal"
	ctx.defense_state = &"guard"
	r = resolve(NORMAL_SEED)
	check(r.quality == &"critical" and r.damage == 18, "break + guard")
	ctx.defense_state = &"none"
	ctx.defender_in_break = false

	# RNG is drawn exactly once per landed, unparried hit; miss and parry never touch it.
	for hint in ["glancing", "normal", "perfect"]:
		ctx.quality_hint = hint
		ctx.rng.seed = 99
		var reference := RandomNumberGenerator.new()
		reference.seed = 99
		reference.randf()
		CombatResolver.resolve(ctx, defs)
		check(ctx.rng.state == reference.state, "one draw " + hint)
	ctx.quality_hint = &"miss"
	ctx.rng.seed = CRIT_SEED
	var before := ctx.rng.state
	r = CombatResolver.resolve(ctx, defs)
	check(not r.hit and r.quality == &"miss" and ctx.rng.state == before, "miss untouched")
	ctx.defender_in_break = true
	r = resolve(CRIT_SEED)
	check(r.quality == &"miss" and r.damage == 0, "break does not turn miss into hit")
	ctx.defender_in_break = false
	ctx.quality_hint = &"normal"
	ctx.defense_state = &"parry_window"
	ctx.rng.seed = CRIT_SEED
	before = ctx.rng.state
	r = CombatResolver.resolve(ctx, defs)
	check(r.parried and r.damage == 0 and r.quality == &"normal" and ctx.rng.state == before, "parry untouched")
	# Unparryable skill in a parry window is a normal hit, so it does roll.
	ctx.skill_id = &"warrior_crocodile_tail"
	r = resolve(CRIT_SEED)
	check(not r.parried and r.quality == &"critical" and r.damage == 54, "unparryable rolls")
	ctx.skill_id = &"basic"
	ctx.defense_state = &"none"

	# crit_base comes from rules: 0 never crits, 1 always crits.
	defs.combat_rules.crit_base = 0.0
	check(resolve(CRIT_SEED).quality == &"normal", "crit_base 0")
	defs.combat_rules.crit_base = 1.0
	check(resolve(NORMAL_SEED).quality == &"critical", "crit_base 1")
	defs.combat_rules.crit_base = 0.05

	# Null rng is invalid input.
	ctx.rng = null
	check(CombatResolver.resolve(ctx, defs) == null, "null rng")

	_check_rule_validation()
	print("Quality failures: ", failures)
	quit(1 if failures else 0)

# Registry rejects malformed WP-2.7 rule values.
func _check_rule_validation() -> void:
	var root := "user://wp27_defs"
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/combat_rules.json"))
	var cases := [["crit_base", -0.01], ["crit_base", 1.01], ["crit_base", "x"], ["crit_base", null],
		["poise_break_sec", 0], ["poise_break_sec", null], ["poise_reset_sec", -1], ["poise_reset_sec", null]]
	for dir in ["weapons", "skills", "combos", "rules"]:
		DirAccess.make_dir_recursive_absolute(root.path_join(dir))
		if dir == "rules": continue
		for file in DirAccess.get_files_at("res://data/defs".path_join(dir)):
			if file.ends_with(".json"):
				var text := FileAccess.get_file_as_string("res://data/defs".path_join(dir).path_join(file))
				FileAccess.open(root.path_join(dir).path_join(file), FileAccess.WRITE).store_string(text)
	_write_rules(root, base)
	check(DefRegistry.new().load_defs(root), "copied defs load")
	for item in cases:
		var rules := base.duplicate(true)
		if item[1] == null: rules.erase(item[0])
		else: rules[item[0]] = item[1]
		_write_rules(root, rules)
		check(not DefRegistry.new().load_defs(root), "reject %s=%s" % item)

func _write_rules(root: String, rules: Dictionary) -> void:
	var file := FileAccess.open(root.path_join("rules/combat_rules.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(rules))
	file.close()
