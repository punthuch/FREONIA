## WP-4.R: elemental reactions — data, aura, unordered pairs, owner, per-target cooldown, expiry.
extends SceneTree

const STEP := 1.0 / 60.0

var failures := 0
var rows: Array = []
var rules: Dictionary = {}
var elements: Array = []
var fired: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func run(d: ReactionDetector, seconds: float) -> void:
	for _i in roundi(seconds * 60.0): d.tick(STEP)

func on_fired(r: Dictionary) -> void: fired.append(r)

func make() -> ReactionDetector:
	var d := ReactionDetector.new()
	check(d.setup(rows, rules, elements), "setup")
	d.reaction_triggered.connect(on_fired)
	return d

func event(attacker: StringName, target: StringName, parts: Array, damage: int = 100, hit := true, parried := false) -> CombatEvent:
	var e := CombatEvent.new()
	e.context = CombatContext.new()
	e.context.attacker_id = attacker
	e.context.defender_id = target
	e.result = CombatResult.new()
	e.result.hit = hit
	e.result.parried = parried
	e.result.damage = damage
	var comps: Array[Dictionary] = []
	for el in parts: comps.append({"type": &"impact", "element": StringName(el), "amount": damage})
	e.result.components = comps
	return e

func _initialize() -> void:
	for f in DirAccess.get_files_at("res://data/defs/reactions"):
		if f.ends_with(".json"): rows.append(JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/reactions/" + f)))
	rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/rules/reaction_rules.json"))
	var defs := DefRegistry.new()
	check(defs.load_defs(), "defs")
	elements = defs.combat_rules.elements.list
	_test_data()
	_test_detector()
	print("Reaction failures: ", failures)
	quit(1 if failures else 0)

func _test_data() -> void:
	check(rows.size() == 7, "7 reactions (docs/03)")
	var pairs := {}
	for r in rows:
		check(ReactionDetector.valid_row(r, elements), "valid " + str(r.get("id")))
		pairs[ReactionDetector.pair_key(r.elements[0], r.elements[1])] = r.id
	for p in [["fire", "wind"], ["water", "wind"], ["earth", "water"], ["earth", "fire"], ["water", "fire"], ["earth", "wind"], ["divine", "occult"]]:
		check(pairs.has(ReactionDetector.pair_key(p[0], p[1])), "pair %s" % [p])
	var csv := FileAccess.get_file_as_string("res://data/content/localization/strings.csv")
	for r in rows: check(csv.contains("\n" + r.label_key + ","), "Thai name for " + r.label_key)
	check(csv.contains("REACTION_FLAME_GALE,เพลิงวายุ"), "เพลิงวายุ")
	var base: Dictionary = rows[0]
	for bad in [{"schema": "x"}, {"id": "flame"}, {"label_key": "lower"}, {"elements": ["fire"]}, {"elements": ["fire", "fire"]},
			{"elements": ["fire", "neutral"]}, {"elements": ["fire", "lava"]}, {"bonus_pct": -1}, {"status": {"id": "frozen", "sec": 1}},
			{"status": {"id": "burn", "sec": 0}}, {"cleanse": ["nothing"]}, {"cleanse": []}]:
		check(not ReactionDetector.valid_row(base.merged(bad, true), elements), "reject " + str(bad))
	var dup := ReactionDetector.new()
	var twin: Dictionary = rows[0].duplicate(true)
	twin.id = "reaction_twin"
	check(not dup.setup(rows + [twin], rules, elements), "duplicate pair rejected")
	check(not ReactionDetector.new().setup(rows, {"schema": "reaction_rules@1", "icd_sec": 2, "aura_sec": 0}, elements), "aura 0 rejected")
	check(not ReactionDetector.new().setup(rows, {"schema": "reaction_rules@1", "icd_sec": -1, "aura_sec": 6}, elements), "icd < 0 rejected")
	check(rules.icd_sec == 2 and rules.aura_sec == 6, "draft icd 2 s, aura 6 s")

func _test_detector() -> void:
	var d := make()
	# Fire aura from A, wind hit from B → เพลิงวายุ, owned by B (the trigger), bonus 30% of B's hit.
	check(d.on_combat_event(event(&"a", &"dummy", ["fire"])).is_empty() and d.aura(&"dummy") == &"fire", "fire aura")
	var r := d.on_combat_event(event(&"b", &"dummy", ["wind"], 50))
	check(r.id == &"reaction_flame_gale" and r.owner == &"b" and r.target == &"dummy", "flame gale owned by trigger")
	check(r.aura == &"fire" and r.trigger == &"wind" and r.bonus_damage == 15 and r.status.id == "burn" and r.status.sec == 4, "payload " + str(r))
	check(fired.size() == 1 and d.aura(&"dummy") == &"" and is_equal_approx(d.cooldown_left(&"dummy"), 2.0), "aura consumed, icd 2 s")
	# Order does not matter: wind then fire is the same reaction (after the cooldown).
	run(d, 2.0)
	d.apply_element(&"dummy", &"a", &"wind")
	check(d.apply_element(&"dummy", &"b", &"fire", 10).get("id") == &"reaction_flame_gale", "unordered pair")
	# During the cooldown a matching pair does not react; the new element becomes the aura.
	d.apply_element(&"dummy", &"a", &"water")
	check(fired.size() == 2 and d.aura(&"dummy") == &"water", "icd blocks, aura replaced")
	run(d, 1.0)
	check(d.apply_element(&"dummy", &"a", &"fire").is_empty() and d.aura(&"dummy") == &"fire", "still on cooldown at 1 s")
	run(d, 1.0)
	check(d.apply_element(&"dummy", &"b", &"earth").get("id") == &"reaction_magma", "cooldown over → เพลิงปฐพี")
	# Cooldown is per target.
	d.apply_element(&"other", &"a", &"divine")
	var purify := d.apply_element(&"other", &"b", &"occult", 0)
	check(purify.get("id") == &"reaction_purify" and purify.cleanse == ["curse"] and purify.bonus_damage == 0, "other target reacts, cleanses curse")
	# Same element refreshes, neutral never applies, unrelated pair just replaces.
	run(d, 2.0)
	d.apply_element(&"t", &"a", &"water")
	run(d, 5.0)
	d.apply_element(&"t", &"a", &"water")
	run(d, 5.0)
	check(d.aura(&"t") == &"water", "same element refreshed the aura")
	d.apply_element(&"t", &"a", &"neutral")
	check(d.aura(&"t") == &"water", "neutral ignored")
	check(d.apply_element(&"t", &"a", &"divine").is_empty() and d.aura(&"t") == &"divine", "no reaction for water+divine")
	run(d, 6.0)
	check(d.aura(&"t") == &"", "aura expires after 6 s")
	# Misses and parries apply nothing; a two-component hit triggers at most once.
	check(d.on_combat_event(event(&"a", &"m", ["fire"], 10, false)).is_empty() and d.aura(&"m") == &"", "miss")
	check(d.on_combat_event(event(&"a", &"m", ["fire"], 10, true, true)).is_empty() and d.aura(&"m") == &"", "parried")
	d.apply_element(&"m", &"a", &"water")
	var count := fired.size()
	var two := d.on_combat_event(event(&"b", &"m", ["fire", "wind"], 40))
	check(two.id == &"reaction_steam_veil" and fired.size() == count + 1, "first component reacts once")
	check(d.aura(&"m") == &"wind", "second component leaves its aura (cooldown)")
	d.forget(&"m")
	check(d.aura(&"m") == &"" and d.cooldown_left(&"m") == 0.0, "forget")
	d.tick(-1.0)
	d.tick(NAN)
	check(not d.setup(rows, rules, elements), "setup once")
