## C-01 core: FixedSkillProgression, the M1 skill set data, and SkillExecutor with the warrior's
## slot skills (cost, cooldown, refusals, determinism).
extends SceneTree

var _failed := false

func _initialize() -> void:
	# FixedSkillProgression validation.
	var p := FixedSkillProgression.new()
	if p.setup({"class_level": -1, "mastery": {}}): _fail("negative class level accepted")
	if p.setup({"class_level": 2, "mastery": {"muay_thai": 101}}): _fail("mastery > 100 accepted")
	if p.setup("nope"): _fail("non-dictionary accepted")
	if not p.setup({"class_level": 5, "mastery": {"muay_thai": 15}}): _fail("valid progression refused")
	if p.class_level() != 5 or p.mastery_level(&"muay_thai") != 15 or p.mastery_level(&"bow") != 0:
		_fail("progression values wrong")

	# Data: the set's slot skills are executable active skills, the burst skill exists.
	var defs := DefRegistry.new()
	if not defs.load_defs(): _fail("load_defs failed: %s" % defs.load_error)
	var set_row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/loadout/warrior_m1_skills.json"))
	var res_row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/class_resources/warrior_spirit.json"))
	for key in set_row.slots:
		var id: String = set_row.slots[key]
		if not defs.skills.has(id) or defs.skills[id].get("kind") != "active":
			_fail("slot %s skill %s is not an active skill" % [key, id])
		if not FileAccess.file_exists("res://data/defs/actions/%s.json" % id):
			_fail("slot skill %s has no action@2 row" % id)
	if not defs.skills.has(res_row.burst.skill): _fail("burst skill missing")
	var spirit := ClassResource.new()
	if not spirit.setup(&"player", res_row): _fail("warrior_spirit rejected by ClassResource")
	if spirit.maximum != int(res_row.burst.cost): _fail("burst cost should equal a full gauge")
	spirit.restore(250)
	if spirit.current != spirit.maximum: _fail("restore did not clamp to max")
	if not spirit.spend(int(res_row.burst.cost)) or spirit.current != 0: _fail("burst spend did not empty the gauge")

	# SkillExecutor with the M1 progression: cost, cooldown, refusal reasons, determinism.
	var runs: Array = []
	for _r in 2:
		var bus := Node.new()
		bus.set_script(load("res://core/contracts/combat_bus.gd"))
		var res := ActorResources.new()
		if not res.setup(&"player", {"max_hp": 190, "max_mp": 110, "max_stamina": 80}, defs.combat_rules, bus):
			_fail("ActorResources.setup failed")
		var ex := SkillExecutor.new()
		if not ex.setup(defs, res, p): _fail("SkillExecutor.setup failed")
		var log: Array = []
		log.append(ex.check(&"warrior_swap_teeth"))
		var used := ex.use(&"warrior_swap_teeth")
		if used.is_empty(): _fail("swap teeth refused")
		log.append(res.current(&"sta"))
		log.append(ex.check(&"warrior_swap_teeth"))   # cooldown
		for _i in 60: ex.tick(1.0 / 60.0)
		log.append(ex.check(&"warrior_swap_teeth"))   # still 1 s left
		for _i in 61: ex.tick(1.0 / 60.0)
		log.append(ex.check(&"warrior_swap_teeth"))   # ready
		res.spend(&"sta", res.current(&"sta"))
		log.append(ex.check(&"warrior_break_trunk"))  # no STA
		runs.append(log)
		bus.free()
	if runs[0] != runs[1]: _fail("not deterministic: %s vs %s" % runs)
	if runs[0] != [&"ok", 70, &"cooldown", &"cooldown", &"ok", &"cost"]:
		_fail("unexpected executor log %s" % [runs[0]])
	var low := FixedSkillProgression.new()
	low.setup({"class_level": 1, "mastery": {}})
	var bus2 := Node.new()
	bus2.set_script(load("res://core/contracts/combat_bus.gd"))
	var res2 := ActorResources.new()
	res2.setup(&"player", {"max_hp": 190, "max_mp": 110, "max_stamina": 80}, defs.combat_rules, bus2)
	var ex2 := SkillExecutor.new()
	ex2.setup(defs, res2, low)
	if ex2.check(&"warrior_crocodile_tail") != &"class_level": _fail("crocodile tail allowed below class level 5")
	bus2.free()

	if _failed:
		print("C-01 skill set tests FAILED")
		quit(1)
	else:
		print("C-01 skill set tests passed")
		quit(0)

func _fail(msg: String) -> void:
	_failed = true
	push_error(msg)
	print("FAIL: " + msg)
