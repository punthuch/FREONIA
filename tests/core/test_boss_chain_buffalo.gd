## WP-V.2: first boss content ควายป่าคลั่งโซ่ (docs/17 D-1/D-2). Validates the data file against enemy@1 + boss,
## its actions against the real ActionStateMachine, its weapon in DefRegistry, the proposed hp_scale/chains/on_defeat
## block (docs/13, implemented by WP-V.3), phase order, and that every label key exists in TH and EN.
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const PATH := "res://data/defs/enemies/boss_chain_buffalo.json"

var failures := 0
var events := Bus.new()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func strings() -> Dictionary:
	var keys := {}
	var file := FileAccess.open("res://data/content/localization/strings.csv", FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() >= 3 and not line[0].is_empty():
			keys[line[0]] = [line[1], line[2]]
	return keys

func _initialize() -> void:
	var row: Variant = read(PATH)
	check(row is Dictionary, "boss file parses")
	if not row is Dictionary:
		quit(1)
		return
	check(row.id == "boss_chain_buffalo", "id matches file name")
	check(BossDirector.boss_error(row) == "", "boss_error: " + BossDirector.boss_error(row))
	_test_actions(row)
	_test_weapon(row)
	_test_phases(row)
	_test_chains(row)
	_test_labels(row)
	events.free()
	print("Boss chain buffalo failures: ", failures)
	quit(1 if failures else 0)

func _test_actions(row: Dictionary) -> void:
	var ids := {}
	for id in row.actions: ids[id] = true
	for p in row.boss.phases:
		for id in p.actions: check(ids.has(id), "phase action %s is in actions" % id)
	var rows := []
	for id in ids:
		var path := "res://data/defs/actions/%s.json" % id
		check(FileAccess.file_exists(path), "action file " + id)
		var a: Variant = read(path)
		rows.append(a)
		check(a is Dictionary and a.get("weapon") == row.weapon, "%s uses the boss weapon" % id)
		check(a is Dictionary and a.get("hitbox") is Dictionary, "%s has a hitbox" % id)
	var rules: Dictionary = read("res://data/defs/rules/combat_rules.json")
	var res := ActorResources.new()
	check(res.setup(&"boss", {"max_hp": 100, "max_mp": 10, "max_stamina": 80}, rules, events), "resources")
	check(ActionStateMachine.new().setup(&"boss", res, events, rules, rows), "ActionStateMachine accepts all boss actions")
	var brain := EnemyBrain.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	check(brain.setup(row, rules, rng), "EnemyBrain accepts the boss row")

func _test_weapon(row: Dictionary) -> void:
	var defs := DefRegistry.new()
	check(defs.load_defs(), "DefRegistry loads with beast_horn: " + defs.load_error)
	var effective := {}
	for k in ["PWR", "SPD", "END", "FOC", "MND", "KNO", "DEX", "INS"]: effective[k] = 10
	for k in row.attributes: effective[k] = row.attributes[k]
	check(defs.attack(row.weapon, effective, 0) != null, "beast_horn attack computes")

func _test_phases(row: Dictionary) -> void:
	var d := BossDirector.new()
	check(d.setup(row, 60), "director setup")
	var seen: Array = [d.phase_id()]
	d.phase_changed.connect(func(_b: StringName, phase: StringName, _i: int) -> void: seen.append(phase))
	var max_hp := 1000
	for hp in [900, 600, 450, 300, 100]:
		d.on_health(hp, max_hp)
	check(seen == [&"p1_bound", &"p2_rampage", &"p3_last_chain"], "phase order " + str(seen))
	check(d.transitioning(), "phase change holds the boss")

func _test_chains(row: Dictionary) -> void:
	var b: Dictionary = row.boss
	check(WeaponDef.numeric(b.get("hp_scale")) and b.hp_scale >= 1 and b.hp_scale <= 50, "hp_scale in [1, 50]")
	check(b.get("on_defeat") == "freed", "boss is freed, not killed (D-2)")
	var phases := {}
	for p in b.phases: phases[p.id] = true
	var chain_ids := {}
	var per_phase := {}
	var total := 0.0
	check(b.get("chains") is Array and b.chains.size() == b.phases.size(), "one chain per phase")
	for c in b.get("chains", []):
		check(c is Dictionary and c.get("id") is String and not c.id.is_empty(), "chain id")
		check(not chain_ids.has(c.id), "unique chain " + str(c.id))
		chain_ids[c.id] = true
		check(phases.has(c.get("phase")), "chain %s names a real phase" % c.id)
		check(not per_phase.has(c.phase), "phase %s has one chain" % c.phase)
		per_phase[c.phase] = true
		check(WeaponDef.numeric(c.get("hp_pct")) and c.hp_pct > 0 and c.hp_pct <= 0.5, "chain %s hp_pct in (0, 0.5]" % c.id)
		total += c.hp_pct
	check(total < 1.0, "chains together hold less than the boss's HP")

func _test_labels(row: Dictionary) -> void:
	var keys := strings()
	var wanted: Array = [row.label_key, row.boss.freed_key]
	for c in row.boss.chains: wanted.append(c.label_key)
	for k in wanted:
		check(keys.has(k), "label %s exists" % k)
		if keys.has(k):
			check(not keys[k][0].is_empty() and not keys[k][1].is_empty(), "label %s has TH and EN" % k)
	check(keys.get(row.label_key, [""])[0] == "ควายป่าคลั่งโซ่", "Thai name as approved (D-1)")
