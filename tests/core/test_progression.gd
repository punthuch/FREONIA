## WP-3.1: EXP curve from data, level-ups feed CharacterAttributes.set_level, cap, atomic load.
extends SceneTree

const Model = preload("res://core/attributes/character_attributes.gd")

var failures := 0
var levels: Array[int] = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func _initialize() -> void:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/exp_rules.json"))
	var curve: Dictionary = rules.character

	# Curve: round(base * level ^ exponent), read from data.
	var t := LevelTrack.new()
	check(t.configure(curve), "configure")
	for lv in [1, 2, 3, 50, 99]:
		t.level = lv
		check(t.exp_to_next() == roundi(curve.base * pow(lv, curve.exponent)), "curve at %d" % lv)
	t.level = 1
	check(t.exp_to_next() == 100, "draft 100 at level 1")

	# Character progression drives attributes.
	var attrs := Model.new()
	var p := CharacterProgression.new()
	check(p.setup(attrs, rules), "setup")
	check(not p.setup(attrs, rules), "setup once")
	p.leveled_up.connect(func(lv: int) -> void: levels.append(lv))
	check(p.add_exp(99) == 0 and p.level() == 1 and attrs.level() == 1 and attrs.remaining() == 0, "99 exp")
	check(p.add_exp(1) == 1 and p.level() == 2 and attrs.level() == 2 and attrs.remaining() == 5, "level 2 grants 5 points")
	check(levels == [2], "signal")
	var need := p.track.exp_to_next() + LevelTrack._need(curve.base, curve.exponent, 3) + 7
	check(p.add_exp(need) == 2 and p.level() == 4 and attrs.level() == 4 and p.track.points == 7, "multi-level")
	check(levels == [2, 3, 4] and attrs.remaining() == 15, "each level signalled; 3x5 points")
	check(p.add_exp(0) == 0 and p.add_exp(-10) == 0 and p.track.points == 7, "non-positive")

	# Cap at 100 (docs/02): rejected silently afterwards.
	var top := LevelTrack.new()
	check(top.configure(curve, 99, 0), "level 99")
	check(top.add_exp(10000000) == 1 and top.level == 100 and top.points == 0 and top.exp_to_next() == 0, "cap 100")
	check(top.add_exp(1) == 0 and top.level == 100, "cap rejects")
	var cls := LevelTrack.new()
	check(cls.configure(rules["class"]) and cls.max_level == 50 and cls.exp_to_next() == 80, "class curve 1..50")

	# Save / atomic load.
	var saved := p.save_data()
	check(saved == {"level": 4, "exp": 7}, "save shape")
	var attrs2 := Model.new()
	check(attrs2.set_level(4), "attrs at 4")
	var q := CharacterProgression.new()
	check(q.setup(attrs2, rules), "setup 2")
	check(q.load_data(JSON.parse_string(JSON.stringify(saved))) and q.save_data() == saved, "round trip")
	for bad in [{"level": 5, "exp": 0}, {"level": 4, "exp": -1}, {"level": 4, "exp": 99999}, {"level": 4},
			{"level": "4", "exp": 0}, {"level": 4, "exp": 1.5}]:
		check(not q.load_data(bad) and q.save_data() == saved, "reject %s" % bad)

	# Validation.
	for c in [{}, {"max_level": 1, "base": 1, "exponent": 1}, {"max_level": 10, "base": 0, "exponent": 1},
			{"max_level": 10, "base": 1, "exponent": -1}, {"max_level": 10.5, "base": 1, "exponent": 1}, null]:
		check(not LevelTrack.valid_curve(c), "bad curve %s" % [c])
	check(not LevelTrack.new().configure(curve, 0) and not LevelTrack.new().configure(curve, 101), "bad start level")
	check(not LevelTrack.new().configure(curve, 1, 100) and not LevelTrack.new().configure(curve, 100, 1), "bad start exp")
	check(not CharacterProgression.new().setup(null, rules) and not CharacterProgression.new().setup(Model.new(), {}), "bad setup")
	var wrong := rules.duplicate(true)
	wrong.character.max_level = 50
	check(not CharacterProgression.new().setup(Model.new(), wrong), "character cap must match attributes")
	check(CharacterProgression.new().add_exp(100) == 0, "unconfigured")

	print("Progression failures: ", failures)
	quit(1 if failures else 0)
