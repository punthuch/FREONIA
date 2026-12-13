extends SceneTree
const A = preload("res://core/attributes/character_attributes.gd")
const R = preload("res://core/attributes/attribute_rules.gd")
var failures: int = 0

func check(ok: bool) -> void:
	if not ok:
		failures += 1
		print("FAIL at ", get_stack()[1] if get_stack().size() > 1 else "attribute check")

func _initialize() -> void:
	var a = A.new()
	check(R.budget(100) == 695)
	check(R.cost(100) == 250)
	check(not a.allocate("PWR"))
	check(a.set_level(100))
	for i in range(90): check(a.allocate("PWR"))
	check(not a.allocate("PWR"))
	check(a.remaining() == 445)
	check(a.grant_bonus("SPD", 5, "training"))
	check(a.set_modifier("equipment:sword", {"PWR": 10}))
	check(a.effective("PWR") == 110)
	check(a.set_modifier("equipment:sword", {"PWR": 3}))
	check(a.effective("PWR") == 103)
	var b = A.new()
	check(b.load_data(JSON.parse_string(JSON.stringify(a.save_data()))))
	check(b.effective("PWR") == 100)
	b.retrain()
	check(b.remaining() == 695 and b.permanent("SPD") == 15)
	check(not b.load_data({"version":1,"level":1,"allocated":{"PWR":90},"training":{},"master":{}}))
	check(b.level() == 100)
	print("Attribute tests passed" if failures == 0 else "Attribute failures: %d" % failures)
	quit(1 if failures else 0)
