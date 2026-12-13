extends SceneTree
const Rounding = preload("res://core/math/rounding.gd")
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
	e.END = 12
	e.PWR = 11
	e.SPD = 13
	var next := D.calculate(e)
	ok = ok and next.max_hp == 206 and next.max_stamina == 86 and next.armor == 6 and next.poise == 53
	for value in [0.49, 0.5, 1.5, 2.5, 3.51]:
		var rounded := floori(value + 0.5)
		ok = ok and Rounding.round_away(value) == rounded and Rounding.round_away(-value) == -rounded
	print("Derived tests passed" if ok else "Derived tests FAILED")
	quit(0 if ok else 1)
