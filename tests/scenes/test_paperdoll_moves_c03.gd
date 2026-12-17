## C-03 (option ก): key-pose attacks on the paper doll. Data: every mapped action exists, every move has
## anticipation / strike / follow and a smear limb that the rig has. Poses: windup ends on the
## anticipation, active ends on the strike, recovery ends at rest. In the arena a jab sets the doll's
## move from the action id and the smear draws while striking.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")
const MOVES := "res://data/defs/visual/paperdoll_moves.json"

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MOVES))
	if data.get("schema") != "paperdoll_moves@1": _fail("schema")
	for action in data.actions:
		if not FileAccess.file_exists("res://data/defs/actions/%s.json" % action): _fail("no action " + action)
		if not data.moves.has(data.actions[action]): _fail("action %s maps to unknown move" % action)
	var rig: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/paperdoll/warrior/rig/e.json"))
	var bone_names := []
	for b in rig.bones: bone_names.append(b if b is String else b.name)
	for m in data.moves:
		var row: Dictionary = data.moves[m]
		for k in ["anticipation", "strike", "follow"]:
			if not row.keys.has(k): _fail("%s lacks %s" % [m, k])
			for bone in row.keys.get(k, {}):
				if bone != "hips_x" and bone != "hips_y" and not bone in bone_names: _fail("%s uses unknown bone %s" % [m, bone])
		if not row.get("end", "") in bone_names: _fail("%s smear limb unknown" % m)

	var doll := PaperDoll2D.new()
	root.add_child(doll)
	await process_frame
	for m in data.moves:
		var a: Dictionary = data.moves[m].keys.anticipation
		var s: Dictionary = data.moves[m].keys.strike
		var w: Dictionary = doll.keyed_values(StringName(m), &"windup", 1.0)
		var st: Dictionary = doll.keyed_values(StringName(m), &"active", 1.0)
		var r: Dictionary = doll.keyed_values(StringName(m), &"recovery", 1.0)
		for k in a:
			if absf(float(w[k]) - float(a[k])) > 0.01: _fail("%s windup end != anticipation (%s)" % [m, k])
		for k in s:
			if absf(float(st[k]) - float(s[k])) > 0.01: _fail("%s active end != strike (%s)" % [m, k])
		for k in r:
			if absf(float(r[k])) > 0.01: _fail("%s recovery does not end at rest (%s)" % [m, k])
	if doll.move_for_action(&"muay_kick_teep") != &"teep" or doll.move_for_action(&"spear_thrust") != &"":
		_fail("action -> move map")
	doll.set_piece(&"cape", &"warrior_100")
	doll.set_view(&"e", false)
	doll._process(0.1)
	var hem := doll.sprite(&"e", &"cape", "cape_2")
	var shoulder := doll.sprite(&"e", &"cape", "cape_root")
	var anchor := shoulder.get_parent() as Bone2D
	if anchor.rotation >= anchor.rest.get_rotation(): _fail("idle cape hangs inward")
	var still: Vector4 = hem.material.get_shader_parameter("cloth_wave")
	doll.speed = data.cloth.speed_ref
	doll._process(0.1)
	var run_wave: Vector4 = hem.material.get_shader_parameter("cloth_wave")
	if still.x == run_wave.x or run_wave.z <= still.z or run_wave.w <= 0: _fail("cape drag")
	if shoulder.material.get_shader_parameter("cloth_wave") != run_wave: _fail("cloth seams")
	doll.speed = 0.0
	doll.clip = &"active"
	doll.pose = 0.5
	doll._process(0.1)
	var snap: Vector4 = hem.material.get_shader_parameter("cloth_wave")
	if snap.w <= run_wave.w: _fail("strike impulse")
	doll.clip = &"idle"
	doll._process(1.0)
	var rest: Vector4 = hem.material.get_shader_parameter("cloth_wave")
	if rest.w >= snap.w or rest.z <= 0: _fail("settle into breeze")
	doll.set_piece(&"cape", &"warrior_50")
	doll.speed = data.cloth.speed_ref
	doll._process(0.1)
	var tip := doll.sprite(&"e", &"cape", "cape_2").get_parent() as Bone2D
	if is_equal_approx(tip.rotation, tip.rest.get_rotation()): _fail("legacy cape sway")
	doll._moves.erase("cloth")
	doll.set_piece(&"cape", &"warrior_100")
	doll._process(0.1)
	if is_equal_approx(tip.rotation, tip.rest.get_rotation()): _fail("missing cloth data retains sway")
	doll.queue_free()

	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	current_scene = arena
	await physics_frame
	await physics_frame
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		arena.get_node(enemy_name).set("test_disable_ai", true)
	var player: Node = arena.get_node("Player")
	var pd: Node = player.find_child("Doll", true, false)
	if pd == null:
		_fail("player has no paper doll")
	else:
		player.call("request_attack", &"atk_b")
		var drew := false
		for _i in 40:
			await process_frame
			drew = drew or pd.call("smear_points") > 1
		if pd.get("move") != &"teep": _fail("teep did not set the doll move (%s)" % pd.get("move"))
		if not drew: _fail("no smear while striking")
	pd = null
	arena.queue_free()
	await process_frame
	quit(1 if _failed else 0)


func _fail(msg: String) -> void:
	_failed = true
	push_error("test_paperdoll_moves_c03: " + msg)
