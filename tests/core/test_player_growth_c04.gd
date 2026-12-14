## C-04 core: PlayerGrowth. EXP table and prefix match, level-up points (level 20 = 95), allocation
## all-or-nothing, retrain, mastery from hits (skill mastery, or weapon mastery for basic attacks),
## atomic save/load (a bad block changes nothing), and a var_to_str round trip keeping ints.
extends SceneTree

const Attrs = preload("res://core/attributes/character_attributes.gd")
const Rules = preload("res://core/attributes/attribute_rules.gd")

var _failed := false


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _new_growth() -> PlayerGrowth:
	var g := PlayerGrowth.new()
	var ok := g.setup(Attrs.new(), _read("res://data/defs/rules/exp_rules.json"),
			_read("res://data/defs/rules/exp_rewards.json"), _read("res://data/defs/rules/combat_rules.json"))
	if not ok: _fail("setup refused the shipped data")
	return g


func _initialize() -> void:
	var rules := _read("res://data/defs/rules/exp_rules.json")
	var rewards := _read("res://data/defs/rules/exp_rewards.json")
	var combat := _read("res://data/defs/rules/combat_rules.json")

	# Setup validation.
	var bad := PlayerGrowth.new()
	if bad.setup(Attrs.new(), rules, {"schema": "nope", "enemies": {}}, combat): _fail("wrong schema accepted")
	if bad.setup(Attrs.new(), rules, {"schema": "exp_rewards@1", "enemies": {"x": -5}}, combat): _fail("negative EXP accepted")
	if bad.setup(Attrs.new(), rules, {"schema": "exp_rewards@1", "enemies": {"x": 1.5}}, combat): _fail("fractional EXP accepted")
	if bad.setup(null, rules, rewards, combat): _fail("null attributes accepted")

	# EXP table: every M1 enemy has a reward; instance ids match by prefix, longest key wins.
	var g := _new_growth()
	for id in ["training_dummy", "soldier_spear", "wild_cock", "field_ghost", "boss_chain_buffalo"]:
		if not rewards.enemies.has(id): _fail("no EXP row for " + id)
	if g.exp_for(&"wild_cock") != int(rewards.enemies.wild_cock): _fail("exact id")
	if g.exp_for(&"wild_cock_3") != int(rewards.enemies.wild_cock): _fail("instance id prefix")
	if g.exp_for(&"wild_cockatoo") != 0: _fail("prefix must stop at an underscore")
	if g.exp_for(&"stranger") != 0: _fail("unknown enemy gives EXP")
	if g.defeated(&"training_dummy") != 0 or g.exp_points() != 0: _fail("dummy should give nothing")

	# Levels: exp_to_next(1) = base; leveling grants points; level 20 has 95 points.
	if g.level() != 1 or g.exp_to_next() != int(rules.character.base): _fail("level 1 curve")
	var levels := [0]
	g.leveled_up.connect(func(_lv: int) -> void: levels[0] += 1)
	if g.add_exp(g.exp_to_next()) != 1 or g.level() != 2 or levels[0] != 1: _fail("level up at exact EXP")
	if g.attrs.remaining() != 5: _fail("level 2 should give 5 points, got %d" % g.attrs.remaining())
	if g.add_exp(0) != 0 or g.add_exp(-10) != 0: _fail("non-positive EXP counted")
	while g.level() < 20:
		g.add_exp(g.exp_to_next() - g.exp_points())
	if g.attrs.remaining() != 95 or Rules.budget(20) != 95: _fail("level 20 should have 95 points")

	# Allocation: all or nothing.
	var before: Dictionary = g.attrs.save_data()
	if g.allocate_many({"PWR": 5, "NOPE": 1}): _fail("unknown attribute accepted")
	if g.attrs.save_data() != before: _fail("failed plan changed attributes")
	if g.allocate_many({"PWR": 200}): _fail("over-budget plan accepted")
	if g.attrs.save_data() != before: _fail("over-budget plan changed attributes")
	if g.allocate_many({"PWR": -1}): _fail("negative plan accepted")
	if not g.allocate_many({"PWR": 10, "END": 5}): _fail("valid plan refused")
	if g.attrs.permanent("PWR") != 20 or g.attrs.permanent("END") != 15 or g.attrs.remaining() != 80: _fail("plan spent wrong")
	g.retrain()
	if g.attrs.permanent("PWR") != 10 or g.attrs.remaining() != 95: _fail("retrain did not refund")

	# Mastery: basic hits train the weapon's mastery; skills train their own; misses train nothing.
	var hit := CombatResult.new()
	hit.hit = true
	if not g.record_hit(hit, {}, &"muay"): _fail("basic muay hit did not train muay_thai")
	if g.masteries[&"muay_thai"].xp != 1: _fail("mastery xp not counted")
	if g.record_hit(hit, {}, &"sword_single"): _fail("weapon without mastery trained something")
	if not g.record_hit(hit, {"mastery": "muay_thai"}, &""): _fail("skill hit did not train")
	var miss := CombatResult.new()
	miss.hit = true
	miss.quality = &"miss"
	if g.record_hit(miss, {}, &"muay"): _fail("a miss trained mastery")
	var t: MasteryTrack = g.masteries[&"muay_thai"]
	for _i in t.xp_to_next():
		g.record_hit(hit, {}, &"muay")
	if g.mastery_level(&"muay_thai") != 1: _fail("mastery did not level")

	# Save / load: atomic, and survives var_to_str (ints stay ints).
	g.allocate_many({"SPD": 3})
	var saved := g.save_data()
	var text := var_to_str(saved)
	var h := _new_growth()
	if not h.load_data(str_to_var(text)): _fail("var_to_str round trip refused")
	if h.level() != 20 or h.attrs.permanent("SPD") != 13 or h.mastery_level(&"muay_thai") != 1 or h.exp_points() != g.exp_points():
		_fail("loaded state differs")
	var keep := h.save_data()
	var broken := saved.duplicate(true)
	broken.attributes.allocated = {"PWR": 500}
	if h.load_data(broken): _fail("over-cap attributes accepted")
	var broken2 := saved.duplicate(true)
	broken2.mastery = {"muay_thai": {"level": 999, "xp": 0}}
	if h.load_data(broken2): _fail("bad mastery accepted")
	if h.load_data({"attributes": {}}): _fail("missing blocks accepted")
	if h.save_data() != keep: _fail("refused load changed state")

	quit(1 if _failed else 0)


func _fail(msg: String) -> void:
	_failed = true
	push_error("test_player_growth_c04: " + msg)
