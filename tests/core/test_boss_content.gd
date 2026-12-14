## WP-4.3: the draft first boss ควายป่าคลั่งโซ่ (docs/06 Q-18) loads into the real
## EnemyBrain, BossDirector, WorldBossSpawner and ActionStateMachine.
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const BOSS := "res://data/defs/enemies/boss_chained_buffalo.json"
const STEP := 1.0 / 60.0

var failures := 0
var rules := {}
var events := Bus.new()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func csv_keys() -> Dictionary:
	var keys := {}
	var f := FileAccess.open("res://data/content/localization/strings.csv", FileAccess.READ)
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() >= 3 and not line[0].is_empty(): keys[line[0]] = line[1]
	return keys

func all_actions(row: Dictionary) -> Array:
	var ids := []
	for a in row.actions:
		if not ids.has(a): ids.append(a)
	for p in row.boss.phases:
		for a in p.actions:
			if not ids.has(a): ids.append(a)
	return ids

func test_data(row: Dictionary) -> void:
	check(EnemyBrain.valid_def(row), "valid enemy@1")
	var err := BossDirector.boss_error(row)
	check(err == "", "valid boss block: " + err)
	check(WorldBossSpawner.world_error(row) == "", "valid world block")
	check(row.actions == row.boss.phases[0].actions, "base actions match phase 1")
	check(FileAccess.file_exists("res://data/defs/weapons/%s.json" % row.weapon), "weapon exists")
	var keys := csv_keys()
	check(not String(keys.get(row.label_key, "")).is_empty(), "boss name in strings.csv")
	check(not String(keys.get(row.boss.world.announce_key, "")).is_empty(), "announcement in strings.csv")
	var rows := []
	for id in all_actions(row):
		var path := "res://data/defs/actions/%s.json" % id
		check(FileAccess.file_exists(path), "action file " + id)
		var a: Variant = read(path)
		if a is Dictionary:
			check(a.id == id and a.get("hitbox") != null, "%s is an attack" % id)
			rows.append(a)
	var res := ActorResources.new()
	check(res.setup(&"boss", {"max_hp": 100, "max_mp": 10, "max_stamina": 80}, rules, events), "resources")
	var fsm := ActionStateMachine.new()
	check(fsm.setup(&"boss", res, events, rules, rows), "every boss action loads into the action FSM")

func test_fight(row: Dictionary) -> void:
	var d := BossDirector.new()
	check(d.setup(row, int(rules.action_hz)), "director setup")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var brain := EnemyBrain.new()
	check(brain.setup(row, rules, rng), "brain setup")
	var max_hp := 1000
	check(not d.on_health(700, max_hp) and d.phase_id() == &"p1", "70% stays in p1")
	check(d.on_health(600, max_hp) and d.phase_id() == &"p2", "60% enters p2")
	check(brain.set_actions(d.actions(), d.telegraph()), "brain takes p2 actions")
	check(d.actions().has("buffalo_stomp"), "p2 adds the stomp")
	check(d.on_health(250, max_hp) and d.phase_id() == &"p3", "25% enters p3")
	check(d.actions().has("buffalo_chain_lash") and not d.actions().has("buffalo_horn_gore"), "p3 action set")
	check(is_equal_approx(d.damage_multiplier(), 1.3), "p3 damage")
	# Every action the brain picks in p3 comes from the p3 list.
	check(brain.set_actions(d.actions(), d.telegraph()), "brain takes p3 actions")
	var picked := {}
	for _i in 4000:
		var out := brain.update(STEP, true, true, 2.0, true)
		if out.start_action != &"": picked[String(out.start_action)] = true
	check(not picked.is_empty(), "boss attacks in p3")
	for a in picked: check(d.actions().has(a), "p3 pick %s is a p3 action" % a)
	var w := WorldBossSpawner.new()
	check(w.setup(row, int(rules.action_hz), rng), "spawner setup")
	w.advance(STEP)
	check(w.alive, "first spawn")
	w.on_killed()
	check(w.seconds_left() >= 1800 and w.seconds_left() <= 2700, "respawn 30 to 45 minutes")

func _initialize() -> void:
	rules = read("res://data/defs/rules/combat_rules.json")
	var row: Variant = read(BOSS)
	check(row is Dictionary, "boss file parses")
	if row is Dictionary:
		test_data(row)
		test_fight(row)
	events.free()
	print("Boss content failures: ", failures)
	quit(1 if failures else 0)
