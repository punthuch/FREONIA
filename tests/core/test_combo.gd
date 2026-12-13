extends SceneTree

var failures := 0
var defs := DefRegistry.new()

func check(ok: bool) -> void:
	if not ok:
		failures += 1
		print("FAIL ", get_stack())

func sequence(keys: String, times: Array) -> StringName:
	var combo := ComboResolver.new(defs)
	var result: StringName
	for i in keys.length():
		result = combo.push("atk_" + keys[i], times[i])
		if i < keys.length() - 1: check(result == &"")
	return result

func _initialize() -> void:
	check(defs.load_defs())
	var expected := {"aad":"monkey_sky","bcd":"elephant_quake","aba":"tiger_pounce","dcb":"naga_tail"}
	for key in expected:
		var id := sequence(key, [0,0.6,1.2])
		check(id == "muay_" + expected[key])
		check(defs.combos[id].result_skill == "warrior_" + expected[key])
	check(sequence("aaad", [0,0.1,0.2,0.3]) == &"muay_monkey_sky")
	check(sequence("aad", [0,0.601,1]) == &"")
	check(sequence("aad", [1,0.9,1.1]) == &"")
	check(sequence("aaxd", [0,0.1,0.2,0.3]) == &"")
	check(sequence("aad", [0,NAN,0.4]) == &"")
	check(sequence("abd", [0,0.1,0.2]) == &"")
	var combo := ComboResolver.new(defs)
	for key in [&"atk_a",&"atk_b",&"atk_a"]: combo.push(key, 1)
	combo.push(&"atk_a", 1.2)
	check(combo.push(&"atk_d", 1.4) == &"")
	var row: Dictionary = defs.combos.muay_monkey_sky
	check(DefRegistry.parse_combos([row, row], defs.skills).is_empty())
	check(DefRegistry.parse_combos([row, row.merged({"id":"different"}, true)], defs.skills).is_empty())
	check(DefRegistry.parse_combos([row], {}).is_empty())
	print("Combo failures: ", failures)
	quit(1 if failures else 0)
