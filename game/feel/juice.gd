## WP-V.11: game feel (docs/17 §10), all numbers from data/defs/feel/juice.json.
## - hit-stop length by hit quality (HitStopController.trigger) and a matching freeze of paper-doll clips;
## - perfect parry: slow motion (Engine.time_scale) for a short real-time beat, plus the ching sound;
## - camera shake by quality, on hurt, poise break, chain break and boss freed; scaled by the player's
##   "reduce screen shake" setting (GameSettings.shake_scale);
## - squash and stretch of the struck actor's visual;
## - red lacquer sparks on hits, purple iron shards when a chain breaks.
## Sounds are optional until V.14: missing files are skipped. Never touches combat numbers.
class_name Juice
extends Node

const PATH := "res://data/defs/feel/juice.json"

var data: Dictionary = {}
var camera: Camera3D
var hit_stop: Node
var fired: Array = []          # [kind, detail] for tests and the judge overlay
var _shake := 0.0
var _shake_left := 0.0
var _slow_token := 0
var _audio: AudioStreamPlayer
var _frozen: Array = []        # {ref: WeakRef(AnimationPlayer), was, until msec}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	data = row if row is Dictionary else {}
	_audio = AudioStreamPlayer.new()
	_audio.name = "Sfx"
	_audio.bus = &"SFX"
	add_child(_audio)
	var bus := get_node_or_null("/root/CombatBus")
	if bus == null:
		return
	bus.combat_event.connect(_on_combat_event)
	bus.poise_broken.connect(func(_id: StringName) -> void: shake(_num("shake", "poise_break")))
	if bus.has_signal("chain_broken"):
		bus.chain_broken.connect(_on_chain_broken)
	if bus.has_signal("boss_freed"):
		bus.boss_freed.connect(func(_b: StringName) -> void: shake(_num("shake", "boss_freed")))


func _num(group: String, key: String, fallback := 0.0) -> float:
	var g: Variant = data.get(group, {})
	return float(g.get(key, fallback)) if g is Dictionary else fallback


func _on_combat_event(event: CombatEvent) -> void:
	if event == null or event.result == null or event.context == null:
		return
	var r := event.result
	var target := _host(event.context.defender_id)
	if r.parried:
		parry_slow_motion()
		if target != null:
			sparks(target.global_position + Vector3(0, 1.1, 0), true)
		return
	if not r.hit:
		return
	var q := String(r.quality)
	var stop := _num("hit_stop_sec", q, _num("hit_stop_sec", "normal", 0.05))
	if hit_stop != null and hit_stop.has_method("trigger"):
		hit_stop.call("trigger", stop)
	_freeze_visuals([target, _host(event.context.attacker_id)], stop)
	shake(_num("shake", "player_hurt") if event.context.defender_id == &"player" else _num("shake", q, _num("shake", "normal")))
	if target != null:
		sparks(target.global_position + Vector3(0, 1.0, 0))
		squash(target)
	play_sfx(String(data.get("sfx", {}).get("hit", "")))
	fired.append([&"hit", StringName(q)])


func _on_chain_broken(boss_id: StringName, chain_id: StringName) -> void:
	var host := _host(StringName("%s:%s" % [boss_id, chain_id]))
	var at := host.global_position if host != null else Vector3.ZERO
	shards(at)
	shake(_num("shake", "chain_break"))
	play_sfx(String(data.get("sfx", {}).get("chain_break", "")))
	fired.append([&"chain_break", chain_id])


## The 3D node that carries the CombatActor with this id.
func _host(actor_id: StringName) -> Node3D:
	var scene := get_tree().current_scene if get_tree() != null else null
	var root_node: Node = scene if scene != null else get_parent()
	if root_node == null:
		return null
	for ca in root_node.find_children("CombatActor", "", true, false):
		if StringName(ca.get("actor_id")) == actor_id and ca.get_parent() is Node3D:
			return ca.get_parent() as Node3D
	return null


func shake(strength: float) -> void:
	var s := get_node_or_null("/root/Settings")
	var scale := float(s.call("shake_scale")) if s != null and s.has_method("shake_scale") else 1.0
	strength *= scale
	if strength <= 0.0:
		return
	_shake = maxf(_shake, strength)
	_shake_left = maxf(_shake_left, _num("shake", "decay_sec", 0.25))
	fired.append([&"shake", strength])


func parry_slow_motion() -> void:
	var ts := _num("parry", "time_scale", 0.3)
	var sec := _num("parry", "real_sec", 0.25)
	_slow_token += 1
	var token := _slow_token
	Engine.time_scale = ts
	play_sfx(String(data.get("parry", {}).get("sfx", "")))
	fired.append([&"parry", ts])
	get_tree().create_timer(sec, true, false, true).timeout.connect(func() -> void:
		if token == _slow_token:
			Engine.time_scale = 1.0)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	for f in _frozen:
		var p: Object = f.ref.get_ref()
		if p != null:
			(p as AnimationPlayer).speed_scale = float(f.was)
	_frozen.clear()


func squash(target: Node3D) -> void:
	var vis := target.get_node_or_null("MeshInstance3D/Visual") as Node3D
	if vis == null:
		return
	var base: Vector3 = vis.get_meta("juice_base_scale", vis.scale)
	vis.set_meta("juice_base_scale", base)
	var sec := _num("squash", "sec", 0.12)
	var t := vis.create_tween()
	t.tween_property(vis, "scale", Vector3(base.x * _num("squash", "x", 1.12), base.y * _num("squash", "y", 0.88), base.z), sec * 0.4)
	t.tween_property(vis, "scale", base, sec * 0.6)


func _freeze_visuals(hosts: Array, sec: float) -> void:
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	for h in hosts:
		if h == null:
			continue
		var vis: Node = h.get_node_or_null("MeshInstance3D/Visual")
		var model: Node = vis.get("model") if vis != null else null
		var player := model.get_node_or_null("AnimationPlayer") as AnimationPlayer if model != null else null
		if player == null:
			continue
		for f in _frozen:
			if f.ref.get_ref() == player:
				f.until = maxi(f.until, until)
				player = null
				break
		if player == null or player.speed_scale == 0.0:
			continue
		_frozen.append({"ref": weakref(player), "was": player.speed_scale, "until": until})
		player.speed_scale = 0.0


func _thaw() -> void:
	var now := Time.get_ticks_msec()
	for i in range(_frozen.size() - 1, -1, -1):
		var f: Dictionary = _frozen[i]
		var p: Object = f.ref.get_ref()
		if p == null:
			_frozen.remove_at(i)
		elif now >= int(f.until):
			(p as AnimationPlayer).speed_scale = float(f.was)
			_frozen.remove_at(i)


func sparks(at: Vector3, parry := false) -> CPUParticles3D:
	var sp: Dictionary = data.get("sparks", {})
	var color := Color(String(sp.get("accent" if parry else "color", "#c8102e")))
	var speed: Array = sp.get("speed", [2.0, 4.5])
	return _burst(at, color, int(sp.get("count", 14)), float(sp.get("life", 0.35)), speed, 0.05, &"sparks")


func shards(at: Vector3) -> CPUParticles3D:
	var sh: Dictionary = data.get("chain_shards", {})
	var speed: Array = sh.get("speed", [3.0, 7.0])
	return _burst(at, Color(String(sh.get("color", "#6b4c8a"))), int(sh.get("count", 22)), float(sh.get("life", 0.9)), speed, 0.09, &"shards")


func _burst(at: Vector3, color: Color, count: int, life: float, speed: Array, size: float, kind: StringName) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Juice_" + String(kind)
	p.add_to_group(&"juice_fx")
	p.one_shot = true
	p.amount = maxi(1, count)
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = float(speed[0])
	p.initial_velocity_max = float(speed[1])
	p.gravity = Vector3(0, -9, 0)
	var mesh: PrimitiveMesh = BoxMesh.new() if kind == &"shards" else SphereMesh.new()
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = Vector3(size, size * 0.5, size * 2.0)
	else:
		(mesh as SphereMesh).radius = size
		(mesh as SphereMesh).height = size * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.material = mat
	p.mesh = mesh
	var host: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	host.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(life + 0.5, false).timeout.connect(p.queue_free)
	fired.append([kind, count])
	return p


func play_sfx(path: String) -> void:
	if path == "" or not ResourceLoader.exists(path):
		return
	_audio.stream = load(path)
	if AudioServer.get_driver_name() != "Dummy":
		_audio.play()


func _process(delta: float) -> void:
	_thaw()
	if camera == null or not is_instance_valid(camera):
		return
	if _shake_left > 0.0:
		_shake_left -= delta
		var k := _shake * clampf(_shake_left / maxf(0.01, _num("shake", "decay_sec", 0.25)), 0.0, 1.0)
		camera.h_offset = randf_range(-k, k)
		camera.v_offset = randf_range(-k, k)
	elif _shake > 0.0:
		_shake = 0.0
		camera.h_offset = 0.0
		camera.v_offset = 0.0
