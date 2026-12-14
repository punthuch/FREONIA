## WP-V.4 (data half): ทุ่งรวงทอง field enemies for M1 (docs/17 §9 beat 7). Each enemy row must pass
## EnemyBrain, its actions the real ActionStateMachine, and its weapon DefRegistry. Node side: WP-V.4 scene.
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const IDS := ["chained_jungle_fowl", "field_edge_spirit"]

var failures := 0
var events := Bus.new()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _initialize() -> void:
	var rules: Dictionary = read("res://data/defs/rules/combat_rules.json")
	var defs := DefRegistry.new()
	check(defs.load_defs(), "DefRegistry loads with new weapons: " + defs.load_error)
	var speeds := {}
	for id in IDS:
		var row: Variant = read("res://data/defs/enemies/%s.json" % id)
		check(row is Dictionary and row.get("id") == id, id + " parses")
		if not row is Dictionary: continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		check(EnemyBrain.new().setup(row, rules, rng), id + " EnemyBrain setup")
		var rows := []
		for aid in row.actions:
			var a: Variant = read("res://data/defs/actions/%s.json" % aid)
			check(a is Dictionary and a.get("weapon") == row.weapon, "%s action %s uses %s" % [id, aid, row.weapon])
			rows.append(a)
		var res := ActorResources.new()
		check(res.setup(StringName(id), {"max_hp": 100, "max_mp": 10, "max_stamina": 80}, rules, events), "resources")
		check(ActionStateMachine.new().setup(StringName(id), res, events, rules, rows), id + " actions accepted")
		var eff := {}
		for k in ["PWR", "SPD", "END", "FOC", "MND", "KNO", "DEX", "INS"]: eff[k] = 10
		for k in row.attributes: eff[k] = row.attributes[k]
		check(defs.attack(row.weapon, eff, 0) != null, id + " attack computes")
		for t in row.get("resist", {}):
			check(t in DefRegistry.DAMAGE_TYPES, "%s resist type %s" % [id, t])
		speeds[id] = read("res://data/defs/actions/%s.json" % row.actions[0]).windup
	# Design intent: the fowl is the fast enemy, the spirit the slow heavy one.
	check(speeds.get("chained_jungle_fowl", 9) < speeds.get("field_edge_spirit", 0), "fowl attacks faster than spirit")
	events.free()
	print("Field enemies M1 failures: ", failures)
	quit(1 if failures else 0)
