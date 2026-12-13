extends SceneTree

const Model = preload("res://core/attributes/character_attributes.gd")
const Rules = preload("res://core/attributes/attribute_rules.gd")
const Derived = preload("res://core/attributes/derived_stats.gd")
var failures: int = 0
var changes: int = 0
var current: String

func check(value: bool) -> void:
	if not value:
		failures += 1
		print("FAIL ", current, " ", get_stack())

func _initialize() -> void:
	var cases := [budget_boundaries, cost_boundaries, derived_base, unknown_ids,
		invalid_bonuses, exact_cap, insufficient_points, modifier_replace_remove,
		negative_floor, retrain, json_roundtrip, invalid_save_atomicity, changed_signal]
	for test in cases:
		current = test.get_method()
		test.call()
	print("Attribute cases: %d, failures: %d" % [cases.size(), failures])
	quit(1 if failures else 0)

func budget_boundaries() -> void:
	var points := {1:0, 2:5, 20:95, 21:101, 40:215, 41:222, 60:355, 61:363, 80:515, 81:524, 100:695}
	for level in points:
		check(Rules.budget(level) == points[level])

func cost_boundaries() -> void:
	for n in [10, 30, 50, 70, 90]:
		check(Rules.cost(n + 1) - Rules.cost(n) == 1 + (n - 10) / 20)
	check(Rules.cost(100) == 250)

func derived_base() -> void:
	check(Derived.calculate(Model.new().snapshot()) == {"max_hp":190, "max_mp":110,
		"max_stamina":80, "armor":5, "arcane_resistance":30, "accuracy_rating":30, "poise":50})

func unknown_ids() -> void:
	var a := Model.new()
	check(a.set_level(2))
	check(not a.allocate("BAD"))
	check(not a.grant_bonus("BAD", 1, "training"))
	check(not a.set_modifier("x", {"BAD":1}))
	check(a.effective("BAD") == 0 and a.permanent("BAD") == 0)

func invalid_bonuses() -> void:
	var a := Model.new()
	for amount in [-1, 0, 91, 9223372036854775807]:
		check(not a.grant_bonus("PWR", amount, "master"))
	check(not a.grant_bonus("PWR", 1, "bad"))
	check(a.permanent("PWR") == 10)

func exact_cap() -> void:
	var a := Model.new()
	check(a.set_level(2) and a.grant_bonus("SPD", 89, "training"))
	check(a.allocate("SPD") and a.spent() == 1)
	check(not a.allocate("SPD") and not a.grant_bonus("SPD", 1, "master"))
	check(a.permanent("SPD") == 100)

func insufficient_points() -> void:
	var a := Model.new()
	check(not a.allocate("PWR"))
	check(a.set_level(2))
	for i in range(5): check(a.allocate("PWR"))
	check(not a.allocate("PWR") and a.remaining() == 0)

func modifier_replace_remove() -> void:
	var a := Model.new()
	check(a.set_modifier("a", {"END":7}) and a.set_modifier("b", {"END":2}))
	check(a.set_modifier("a", {"END":1}) and a.effective("END") == 13)
	a.remove_modifier("a")
	check(a.effective("END") == 12)

func negative_floor() -> void:
	var a := Model.new()
	check(a.set_modifier("a", {"END":-99}) and a.effective("END") == 0)

func retrain() -> void:
	var a := Model.new()
	check(a.set_level(2) and a.allocate("FOC"))
	check(a.grant_bonus("FOC", 2, "training") and a.grant_bonus("FOC", 1, "master"))
	a.retrain()
	check(a.remaining() == 5 and a.permanent("FOC") == 13)

func json_roundtrip() -> void:
	var a := Model.new()
	check(a.set_level(2) and a.allocate("INS") and a.grant_bonus("DEX", 3, "master"))
	var b := Model.new()
	check(b.load_json(JSON.stringify(a.save_data())) and b.save_data() == a.save_data())

func invalid_save_atomicity() -> void:
	var a := Model.new()
	check(a.set_level(2) and a.allocate("INS") and a.set_modifier("x", {"INS":4}))
	var original := a.save_data()
	var snapshot := a.snapshot()
	a.changed.connect(_changed)
	for value in ["1", 1.0, null, true, [], {}, 2, NAN, INF]:
		var bad := original.duplicate(true)
		bad.version = value
		check(not a.load_data(bad))
	for patch in [{"level":2.0}, {"level":1}, {"allocated":{"BAD":1}},
			{"master":{"INS":90}}, {"training":{"SPD":-1}}, {"master":{"DEX":1.0}}]:
		check(not a.load_data(original.merged(patch, true)))
	for number in ["1.5", "1e100", "-2", "NaN", "Infinity"]:
		check(not a.load_json('{"level":2,"version":1,"training":{},"master":{},"allocated":{"INS":%s}}' % number))
	check(not a.load_json("[]") and not a.load_json("{"))
	check(a.save_data() == original and a.snapshot() == snapshot and changes == 0)

func _changed() -> void:
	changes += 1

func changed_signal() -> void:
	changes = 0
	var a := Model.new()
	a.changed.connect(_changed)
	a.retrain()
	a.remove_modifier("x")
	check(a.set_level(1) and a.load_data(a.save_data()) and changes == 0)
	check(not a.allocate("PWR") and changes == 0)
	check(a.set_level(2) and changes == 1)
	check(a.allocate("PWR") and changes == 2)
	check(a.grant_bonus("END", 2, "master") and changes == 3)
	check(a.set_modifier("x", {"PWR":1}) and changes == 4)
	check(a.set_modifier("x", {"PWR":1}) and changes == 4)
	check(a.load_data(a.save_data()) and changes == 5 and a.effective("PWR") == 11)
	a.retrain()
	check(changes == 6)
