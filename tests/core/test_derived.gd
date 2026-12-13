extends SceneTree
const A = preload("res://core/attributes/character_attributes.gd")
const D = preload("res://core/attributes/derived_stats.gd")
func _initialize() -> void:
	var d := D.calculate(A.new().snapshot())
	var expected := {"max_hp": 190, "max_mp": 110, "max_stamina": 80, "armor": 5, "arcane_resistance": 30, "accuracy_rating": 30, "poise": 50}
	var ok := true
	for k in expected:
		if d[k] != expected[k]:
			ok = false
			print("FAIL %s: got %s expected %s" % [k, d[k], expected[k]])
	var e := {"PWR": 10, "SPD": 10, "END": 11, "FOC": 10, "MND": 10, "KNO": 10, "DEX": 10, "INS": 10}
	ok = ok and D.calculate(e).armor == 5 and D.calculate(e).max_hp == 197
	print("Derived tests passed" if ok else "Derived tests FAILED")
	quit(0 if ok else 1)
