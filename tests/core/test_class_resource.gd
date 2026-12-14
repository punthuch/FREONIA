## WP-4.1: class resources for Hunter, Sorcerer, Sage and Artisan.
extends SceneTree

const DIR := "res://data/defs/class_resources/"
const STEP := 1.0 / 60.0

var failures := 0
var changes: Array = []

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func load_row(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + file))

func strike(a: StringName, d: StringName, quality: StringName = &"normal", element: StringName = &"neutral") -> CombatEvent:
	var e := CombatEvent.new()
	e.context = CombatContext.new()
	e.context.attacker_id = a
	e.context.defender_id = d
	e.result = CombatResult.new()
	e.result.hit = true
	e.result.damage = 10
	e.result.quality = quality
	e.result.components = [{"element": element, "amount": 10}]
	return e

func make(file: String, actor: StringName = &"a") -> ClassResource:
	var r := ClassResource.new()
	check(r.setup(actor, load_row(file)), "setup " + file)
	return r

func run(r: ClassResource, seconds: float) -> void:
	for _i in roundi(seconds * 60.0): r.advance(STEP)

func on_changed(actor: StringName, res: StringName, value: int, cap: int) -> void:
	changes.append([actor, res, value, cap])

func test_data() -> void:
	var files := DirAccess.get_files_at(DIR)
	check(files.size() == 5, "five class resources (C-01 adds warrior_spirit)")
	var csv := FileAccess.get_file_as_string("res://data/content/localization/strings.csv")
	var classes := {}
	var res_ids := {}
	for f in files:
		var row := load_row(f)
		check(ClassResource.new().setup(&"x", row), "valid " + f)
		check(csv.contains("\n" + String(row.label_key) + ","), "label key " + f)
		classes[row.class_id] = true
		res_ids[row.res] = true
		check(row.res not in ["hp", "mp", "sta", "fspirit"], "res id not reused " + f)
	check(classes.size() == 5 and res_ids.size() == 5, "one per class, unique ids")
	for c in ["class_hunter", "class_sorcerer", "class_sage", "class_artisan"]:
		check(classes.has(c), "has " + c)

func test_invalid() -> void:
	var good := load_row("hunter_instinct.json")
	var r := ClassResource.new()
	check(not r.setup(&"", good), "empty actor")
	check(not r.setup(&"a", {}), "empty rules")
	check(not r.setup(&"a", good.merged({"schema": "class_resource@2"}, true)), "schema")
	for bad in [0, -1, 1.5, INF, NAN, "100", null]:
		check(not ClassResource.new().setup(&"a", good.merged({"maximum": bad}, true)), "maximum %s" % [bad])
		check(not ClassResource.new().setup(&"a", good.merged({"hz": bad}, true)), "hz %s" % [bad])
	check(not ClassResource.new().setup(&"a", good.merged({"initial": 101}, true)), "initial > max")
	check(not ClassResource.new().setup(&"a", good.merged({"gain": {"hitt": 1}}, true)), "unknown gain key")
	check(not ClassResource.new().setup(&"a", good.merged({"gain": {"hit": -1}}, true)), "negative gain")
	check(not ClassResource.new().setup(&"a", good.merged({"gain": []}, true)), "gain not dict")
	check(not ClassResource.new().setup(&"a", good.merged({"res": ""}, true)), "empty res")
	check(not ClassResource.new().setup(&"a", good.merged({"regen": {"per_sec": 1}}, true)), "decay and regen together")
	check(not ClassResource.new().setup(&"a", good.merged({"regen": {"per_sec": 0, "still_only": 1}}, true)), "still_only bool")
	check(r.setup(&"a", good) and not r.setup(&"a", good), "setup only once")
	check(r.current == 0 and r.maximum == 100 and r.res_id == &"instinct" and r.class_id == &"class_hunter", "fields")
	var unset := ClassResource.new()
	unset.on_combat_event(strike(&"a", &"b"))
	unset.advance(1.0)
	check(unset.current == 0 and not unset.spend(1), "unset is inert")

func test_hunter() -> void:
	var r := make("hunter_instinct.json")
	changes.clear()
	r.resource_changed.connect(on_changed)
	r.on_combat_event(null)
	r.on_combat_event(CombatEvent.new())
	r.on_combat_event(strike(&"b", &"c"))
	var miss := strike(&"a", &"b")
	miss.result.hit = false
	r.on_combat_event(miss)
	var parried := strike(&"a", &"b")
	parried.result.parried = true
	r.on_combat_event(parried)
	check(r.current == 0 and changes.is_empty(), "ignored events")
	var hit := strike(&"a", &"b")
	r.on_combat_event(hit)
	r.on_combat_event(hit)
	check(r.current == 2, "hit +2 once per event instance")
	check(changes == [[&"a", &"instinct", 2, 100]], "signal payload")
	for q in [&"critical", &"weak_point", &"perfect"]:
		r.on_combat_event(strike(&"a", &"b", q))
	check(r.current == 20, "precise hits +6")
	var brk := strike(&"a", &"b")
	brk.result.broke_poise = true
	r.on_combat_event(brk)
	check(r.current == 26, "break adds +4")
	# Decay: 6 s quiet, then 8 per second.
	run(r, 6.0)
	check(r.current == 26, "no decay before delay")
	run(r, 1.0)
	check(r.current == 18, "8 per second after delay")
	r.on_combat_event(strike(&"a", &"b"))
	run(r, 5.0)
	check(r.current == 20, "activity restarts the delay")
	r.advance(1e9)
	check(r.current == 0, "huge delta drains to 0 without overflow")
	for bad in [0.0, -1.0, INF, NAN]:
		r.advance(bad)
	check(r.current == 0, "bad delta ignored")
	for _i in 60: r.on_combat_event(strike(&"a", &"b", &"critical"))
	check(r.current == 100, "capped at maximum")
	check(not r.spend(0) and not r.spend(-1) and not r.spend(1.0) and not r.spend(101) and r.current == 100, "spend rejects")
	check(r.spend(40) and r.current == 60, "spend")
	r.on_actor_died(&"b")
	check(r.spend(1), "other actor's death ignored")
	r.on_actor_died(&"a")
	r.on_combat_event(strike(&"a", &"b"))
	run(r, 20.0)
	check(r.current == 59 and not r.spend(1), "dead: frozen")
	r.revive()
	check(r.current == 0, "revive resets to initial")
	r.on_combat_event(strike(&"a", &"b"))
	check(r.current == 2, "alive again")

func test_sorcerer() -> void:
	var r := make("sorcerer_mystic.json")
	r.on_combat_event(strike(&"a", &"b"))
	check(r.current == 1, "neutral hit +1")
	r.on_combat_event(strike(&"a", &"b", &"normal", &"fire"))
	check(r.current == 6, "element hit +1 +4")
	var mixed := strike(&"a", &"b")
	mixed.result.components = [{"element": &"neutral", "amount": 5}, {"element": &"water", "amount": 5}, {"element": &"fire", "amount": 5}]
	r.on_combat_event(mixed)
	check(r.current == 11, "element bonus once per hit")
	r.on_reaction({"id": &"steam_veil", "owner": &"b"})
	check(r.current == 11, "other owner's reaction ignored")
	r.on_reaction({"id": &"steam_veil", "owner": &"a"})
	check(r.current == 26, "reaction +15")
	# Wire to the real ReactionDetector: water aura then fire trigger by "a".
	var rd := ReactionDetector.new()
	var reactions: Array = []
	for f in DirAccess.get_files_at("res://data/defs/reactions/"):
		reactions.append(JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/reactions/" + f)))
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/reaction_rules.json"))
	var combat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/combat_rules.json"))
	check(rd.setup(reactions, rules, combat.elements.list), "detector setup")
	rd.reaction_triggered.connect(r.on_reaction)
	rd.apply_element(&"b", &"a", &"water", 10)
	rd.apply_element(&"b", &"a", &"fire", 10)
	check(r.current == 41, "detector reaction feeds mystic charge")
	run(r, 8.0)
	check(r.current == 41, "slow fade waits 8 s")
	run(r, 2.0)
	check(r.current == 31, "fades 5 per second")

func test_sage() -> void:
	var r := make("sage_essence.json")
	r.on_combat_event(strike(&"a", &"b"))
	check(r.current == 0, "sage hits give nothing")
	var p := strike(&"b", &"a")
	p.result.parried = true
	r.on_combat_event(p)
	check(r.current == 5, "parry +5")
	r.set_moving(true)
	run(r, 3.0)
	check(r.current == 5, "no meditation while moving")
	r.set_moving(false)
	run(r, 1.0)
	check(r.current == 5, "1 s settle delay")
	run(r, 1.0)
	check(r.current == 15, "10 per second while still")
	run(r, 0.5)
	r.on_combat_event(strike(&"b", &"a"))
	check(r.current == 20, "struck: no gain, meditation broken")
	run(r, 1.0)
	check(r.current == 20, "delay again after being hit")
	run(r, 0.5)
	check(r.current == 25, "resumes")
	run(r, 60.0)
	check(r.current == 100, "regen capped")
	# Irregular frame times give the same result as fixed steps.
	var a := make("sage_essence.json")
	var b := make("sage_essence.json")
	for _i in 300: a.advance(STEP)
	var t := 0.0
	var dts := [0.007, 0.033, 0.016, 0.05, 0.001]
	var k := 0
	while t + 1e-9 < 5.0:
		var dt: float = minf(dts[k % dts.size()], 5.0 - t)
		b.advance(dt)
		t += dt
		k += 1
	check(a.current == b.current and a.current == 40, "irregular delta matches fixed steps (%d vs %d)" % [a.current, b.current])

func test_artisan() -> void:
	var r := make("artisan_mechanical.json")
	r.set_moving(true)
	run(r, 2.0)
	check(r.current == 6, "winds up 3 per second even while moving")
	var brk := strike(&"a", &"b")
	brk.result.broke_poise = true
	r.on_combat_event(brk)
	check(r.current == 12, "hit +1, break +5")
	r.on_combat_event(strike(&"b", &"a"))
	check(r.current == 12, "struck gives nothing")
	run(r, 1.0 / 3.0)
	check(r.current == 13, "fractional seconds carry")
	r.advance(1e9)
	check(r.current == 100, "huge delta saturates")
	run(r, 1.0)
	check(r.current == 100, "stays at max")
	check(r.spend(100) and r.current == 0, "spend all")
	run(r, 1.0)
	check(r.current == 3, "no banked regen while full")

func _initialize() -> void:
	test_data()
	test_invalid()
	test_hunter()
	test_sorcerer()
	test_sage()
	test_artisan()
	print("ClassResource failures: ", failures)
	quit(1 if failures else 0)
