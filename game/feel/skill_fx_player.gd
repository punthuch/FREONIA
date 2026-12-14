## C-02: spectacular attack, skill, combo and burst presentation, all from data
## (data/defs/skill_fx/<id>.json, skill_fx@1; sounds in data/defs/feel/sfx.json; Thai exclamations in
## data/defs/feel/exclaim.json). Our own placeholder effects: no assets from other games.
## Triggers: CombatBus.skill_started (skills, burst), action_phase_changed (basic attack families),
## combat_event (hit cues, positional hit sounds, exclamations), combo_triggered (combo finishers).
## Follows the action timing; never changes damage, timing or hitboxes.
## Comfort settings (GameSettings): reduce_flash, slow_motion, cut_in, reduce_screen_shake (via Juice).
class_name SkillFxPlayer
extends Node

const FX_DIR := "res://data/defs/skill_fx"
const SFX_PATH := "res://data/defs/feel/sfx.json"
const EXCLAIM_PATH := "res://data/defs/feel/exclaim.json"
const CUE_TYPES := ["camera_zoom", "camera_shake", "time_scale", "screen_flash", "trail", "burst", "ring",
	"name_banner", "cut_in", "sfx"]
const TRIGGERS := ["windup", "active", "recovery", "hit", "combo"]

@export var actor_id: StringName = &"player"
var camera: Camera3D
var juice: Node
var fx := {}                 # id -> skill_fx@1 row
var sfx := {}
var exclaim := {}
var fired: Array = []        # [cue type, fx id] for tests and the judge overlay
var _rng := RandomNumberGenerator.new()
var _overlay: CanvasLayer
var _base_fov := -1.0
var _zoom_tween: Tween
var _slow_token := 0
var _skill_ids := {}         # ids announced by skill_started (skip their action_phase_changed)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for file in DirAccess.get_files_at(FX_DIR) if DirAccess.dir_exists_absolute(FX_DIR) else []:
		if not file.ends_with(".json"):
			continue
		var row: Variant = _read(FX_DIR.path_join(file))
		if row is Dictionary and valid_fx(row) == "":
			fx[StringName(row.id)] = row
		else:
			push_error("SkillFxPlayer: invalid %s: %s" % [file, valid_fx(row) if row is Dictionary else "not JSON"])
	var s: Variant = _read(SFX_PATH)
	sfx = s if s is Dictionary else {}
	var e: Variant = _read(EXCLAIM_PATH)
	exclaim = e if e is Dictionary else {}
	_rng.seed = int(exclaim.get("seed", 1414))
	_overlay = CanvasLayer.new()
	_overlay.name = "SkillFxOverlay"
	_overlay.layer = 20
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay)
	var bus := get_node_or_null("/root/CombatBus")
	if bus == null:
		return
	bus.skill_started.connect(_on_skill_started)
	bus.action_phase_changed.connect(_on_action_phase)
	bus.combat_event.connect(_on_combat_event)
	bus.combo_triggered.connect(_on_combo)
	bus.poise_broken.connect(_on_poise_broken)


## "" when the row is a valid skill_fx@1, else a reason.
static func valid_fx(row: Dictionary) -> String:
	if row.get("schema") != "skill_fx@1" or not row.get("id") is String or String(row.id).is_empty():
		return "schema/id"
	if not row.get("tier") in ["light", "medium", "heavy", "ultimate"]:
		return "tier"
	if not row.get("on") is Dictionary:
		return "on"
	for trigger in row.on:
		if not trigger in TRIGGERS or not row.on[trigger] is Array:
			return "trigger " + str(trigger)
		for cue in row.on[trigger]:
			if not cue is Dictionary or not cue.get("type") in CUE_TYPES:
				return "cue type in " + str(trigger)
			for key in ["sec", "real_sec", "alpha", "radius", "width", "strength"]:
				if cue.has(key) and (not (cue[key] is float or cue[key] is int) or cue[key] < 0):
					return "%s.%s must be >= 0" % [cue.type, key]
			if cue.type == "time_scale" and (float(cue.get("scale", 1)) <= 0.0 or float(cue.get("real_sec", 0)) > 0.3):
				return "time_scale needs 0 < scale and real_sec <= 0.3"
	return ""


# --- triggers ---

func _on_skill_started(actor: StringName, skill: StringName, phase: StringName) -> void:
	if actor != actor_id:
		return
	_skill_ids[skill] = true
	play(skill, String(phase), _host(actor))


func _on_action_phase(actor: StringName, action: StringName, phase: StringName) -> void:
	if actor != actor_id or _skill_ids.has(action) or phase == &"idle":
		return
	play(action, String(phase), _host(actor))


func _on_combo(actor: StringName, combo_id: StringName) -> void:
	if actor == actor_id:
		play(combo_id, "combo", _host(actor))


func _on_combat_event(event: CombatEvent) -> void:
	if event == null or event.context == null or event.result == null:
		return
	var r := event.result
	var target := _host(event.context.defender_id)
	var at := target.global_position + Vector3(0, 1.0, 0) if target != null else Vector3.ZERO
	if event.context.defender_id == actor_id and r.hit and r.damage > 0:
		_exclaim(at, exclaim.get("hurt_words", []))
		return
	if event.context.attacker_id != actor_id or not r.hit or r.parried:
		return
	# Hit cues: the skill's own fx, else the attacker's current action (basic attacks).
	var id := event.context.skill_id
	if not fx.has(id) or not (fx[id].on as Dictionary).has("hit"):
		var attacker := _host(actor_id)
		var ca: Node = attacker.get_node_or_null("CombatActor") if attacker != null else null
		id = ca.call("get_current_action_id") if ca != null else &""
	play(id, "hit", target, at)
	var heavy: bool = String(r.quality) in sfx.get("heavy_qualities", [])
	play_sound(String(sfx.get("hit_by_weapon", {}).get(String(event.context.weapon_id), "hit_punch")), at, -2.0)
	if heavy:
		play_sound("impact_heavy", at, -4.0)
	if String(r.quality) in exclaim.get("on_qualities", []) or (r.broke_poise and bool(exclaim.get("on_break", true))):
		_exclaim(at, exclaim.get("words", []))


func _on_poise_broken(_id: StringName) -> void:
	pass


## Plays every cue of one trigger of one fx row. `at` defaults to the host's chest.
func play(id: StringName, trigger: String, host: Node3D, at: Variant = null) -> int:
	if not fx.has(id):
		return 0
	var cues: Array = (fx[id].on as Dictionary).get(trigger, [])
	var pos: Vector3 = at if at is Vector3 else (host.global_position + Vector3(0, 1.0, 0) if host != null else Vector3.ZERO)
	for cue in cues:
		_cue(cue, id, host, pos)
	return cues.size()


func _cue(cue: Dictionary, id: StringName, host: Node3D, pos: Vector3) -> void:
	var settings := get_node_or_null("/root/Settings")
	match String(cue.type):
		"camera_zoom":
			_zoom(float(cue.get("fov_delta", -4)), float(cue.get("in_sec", 0.08)), float(cue.get("hold_sec", 0.2)), float(cue.get("out_sec", 0.25)))
		"camera_shake":
			if juice != null and juice.has_method("shake"):
				juice.call("shake", float(cue.get("strength", 0.05)))
		"time_scale":
			if settings != null and not bool(settings.get("slow_motion")):
				return
			_slow(float(cue.get("scale", 0.5)), float(cue.get("real_sec", 0.1)))
		"screen_flash":
			var alpha := float(cue.get("alpha", 0.2))
			if settings != null and bool(settings.get("reduce_flash")):
				alpha *= 0.25
			_flash(Color(String(cue.get("color", "#ffffff"))), alpha, float(cue.get("sec", 0.12)))
		"trail":
			_trail(host, Color(String(cue.get("color", "#ffffff"))), float(cue.get("width", 0.2)), float(cue.get("radius", 1.0)), float(cue.get("arc_deg", 120)), float(cue.get("sec", 0.2)))
		"burst":
			var sp: Array = cue.get("speed", [2, 5])
			_particles(pos, Color(String(cue.get("color", "#ffcf5a"))), int(cue.get("count", 16)), float(cue.get("life", 0.4)), sp, float(cue.get("size", 0.06)))
		"ring":
			var ground := host.global_position if host != null else pos
			_ring(Vector3(ground.x, ground.y + 0.05, ground.z), Color(String(cue.get("color", "#ffcf5a"))), float(cue.get("radius", 2.0)), float(cue.get("sec", 0.4)))
		"name_banner":
			_banner(tr(String(cue.get("key", ""))), Color(String(cue.get("color", "#ffcf5a"))), float(cue.get("sec", 1.0)))
		"cut_in":
			if settings != null and not bool(settings.get("cut_in")):
				_banner(tr(String(cue.get("key", ""))), Color(String(cue.get("color", "#ffcf5a"))), 1.0)
				fired.append([&"cut_in_skipped", id])
				return
			_cut_in(tr(String(cue.get("key", ""))), Color(String(cue.get("color", "#ffcf5a"))), Color(String(cue.get("band_color", "#b8862b"))), float(cue.get("sec", 1.4)))
		"sfx":
			play_sound(String(cue.get("sound", "")), pos if bool(cue.get("positional", true)) else null, float(cue.get("volume_db", 0.0)))
	fired.append([StringName(cue.type), id])


# --- sound ---

## Positional when `at` is a Vector3 (AudioStreamPlayer3D), else flat. Missing sounds are skipped.
func play_sound(sound_id: String, at: Variant = null, volume_db := 0.0) -> Node:
	var path := String(sfx.get("sounds", {}).get(sound_id, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	var jitter := float(sfx.get("pitch_jitter", 0.0))
	var bus := String(sfx.get("bus", "SFX"))
	var player: Node
	if at is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = stream
		p3.bus = bus
		p3.volume_db = volume_db
		p3.max_distance = float(sfx.get("max_distance", 30.0))
		p3.pitch_scale = 1.0 + _rng.randf_range(-jitter, jitter)
		_scene_root().add_child(p3)
		p3.global_position = at
		if AudioServer.get_driver_name() != "Dummy": p3.play()
		player = p3
	else:
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.bus = bus
		p.volume_db = volume_db
		add_child(p)
		if AudioServer.get_driver_name() != "Dummy": p.play()
		player = p
	player.name = "Sfx_" + sound_id
	player.add_to_group(&"skill_fx_sound")
	player.connect("finished", player.queue_free)
	if AudioServer.get_driver_name() == "Dummy":
		# No audio device (headless tests, CI): keep the node for checks, never start a playback.
		get_tree().create_timer(0.5, true, false, true).timeout.connect(player.queue_free)
	fired.append([&"sound", StringName(sound_id)])
	return player


# --- visuals ---

func _zoom(delta: float, in_sec: float, hold: float, out_sec: float) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	if _base_fov < 0.0 or (_zoom_tween == null or not _zoom_tween.is_running()):
		_base_fov = camera.fov
	if _zoom_tween != null:
		_zoom_tween.kill()
	_zoom_tween = camera.create_tween()
	_zoom_tween.set_ignore_time_scale(true)
	_zoom_tween.tween_property(camera, "fov", maxf(5.0, _base_fov + delta), in_sec)
	_zoom_tween.tween_interval(hold)
	_zoom_tween.tween_property(camera, "fov", _base_fov, out_sec)


func _slow(scale: float, real_sec: float) -> void:
	_slow_token += 1
	var token := _slow_token
	Engine.time_scale = minf(Engine.time_scale, scale)
	get_tree().create_timer(real_sec, true, false, true).timeout.connect(func() -> void:
		if token == _slow_token:
			Engine.time_scale = 1.0)


func _flash(color: Color, alpha: float, sec: float) -> void:
	var rect := ColorRect.new()
	rect.name = "Flash"
	rect.color = Color(color, alpha)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(rect)
	var t := rect.create_tween()
	t.set_ignore_time_scale(true)
	t.tween_property(rect, "color:a", 0.0, maxf(0.01, sec))
	t.tween_callback(rect.queue_free)


## A flat glowing arc in front of the host (ribbon mesh), fading out.
func _trail(host: Node3D, color: Color, width: float, radius: float, arc_deg: float, sec: float) -> void:
	if host == null:
		return
	var mesh := ImmediateMesh.new()
	var steps := maxi(6, int(arc_deg / 10.0))
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var start := deg_to_rad(-arc_deg * 0.5)
	for i in steps + 1:
		var a := start + deg_to_rad(arc_deg) * float(i) / float(steps)
		var dir := Vector3(sin(a), 0, cos(a))
		var fade := float(i) / float(steps)
		mesh.surface_set_color(Color(color, fade))
		mesh.surface_add_vertex(dir * (radius - width * 0.5) + Vector3(0, 1.0, 0))
		mesh.surface_set_color(Color(color, fade))
		mesh.surface_add_vertex(dir * (radius + width * 0.5) + Vector3(0, 1.0 + width * 0.3, 0))
	mesh.surface_end()
	var node := MeshInstance3D.new()
	node.name = "Trail"
	node.mesh = mesh
	node.material_override = _glow_material(color)
	node.add_to_group(&"skill_fx_node")
	_scene_root().add_child(node)
	node.global_transform = Transform3D(host.global_transform.basis.orthonormalized(), host.global_position)
	_fade_out(node, sec)


func _ring(at: Vector3, color: Color, radius: float, sec: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	var node := MeshInstance3D.new()
	node.name = "Ring"
	node.mesh = torus
	node.material_override = _glow_material(color)
	node.add_to_group(&"skill_fx_node")
	_scene_root().add_child(node)
	node.global_position = at
	node.scale = Vector3(0.2, 0.05, 0.2)
	var t := node.create_tween()
	t.set_parallel(true)
	t.tween_property(node, "scale", Vector3(radius, 0.05, radius), sec).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(node.material_override, "albedo_color:a", 0.0, sec)
	t.chain().tween_callback(node.queue_free)


func _particles(at: Vector3, color: Color, count: int, life: float, speed: Array, size: float) -> void:
	var p := CPUParticles3D.new()
	p.name = "Burst"
	p.add_to_group(&"skill_fx_node")
	p.one_shot = true
	p.amount = maxi(1, count)
	p.lifetime = life
	p.explosiveness = 1.0
	p.spread = 180.0
	p.direction = Vector3.UP
	p.initial_velocity_min = float(speed[0])
	p.initial_velocity_max = float(speed[1])
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.material = _glow_material(color)
	p.mesh = mesh
	_scene_root().add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(life + 0.5, false).timeout.connect(p.queue_free)


## Public: a gold banner across the top (e.g. level up).
func banner(text: String, color: Color, sec: float) -> void:
	_banner(text, color, sec)
	fired.append([&"name_banner", &"banner"])


func _banner(text: String, color: Color, sec: float) -> void:
	var label := Label.new()
	label.name = "NameBanner"
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", 56)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#3a1a00"))
	label.add_theme_constant_override("outline_size", 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.anchor_left = 0.0
	label.anchor_right = 1.0
	label.anchor_top = 0.14
	label.anchor_bottom = 0.14
	label.offset_bottom = 80.0
	label.modulate.a = 0.0
	_overlay.add_child(label)
	var t := label.create_tween()
	t.set_ignore_time_scale(true)
	t.tween_property(label, "modulate:a", 1.0, 0.08)
	t.parallel().tween_property(label, "position:x", 0.0, 0.12).from(-80.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(maxf(0.1, sec - 0.35))
	t.tween_property(label, "modulate:a", 0.0, 0.25)
	t.tween_callback(label.queue_free)


## Burst cut-in (idea I-1): a gold kanok-patterned band sweeps across a dimmed screen, the art's name in
## big Thai letters, then the game resumes. The game pauses during it (offline only).
func _cut_in(text: String, color: Color, band_color: Color, sec: float) -> void:
	var root := Control.new()
	root.name = "CutIn"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var band := ColorRect.new()
	band.name = "KanokBand"
	band.color = band_color
	band.material = _kanok_material(band_color, color)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.anchor_left = 0.0
	band.anchor_right = 1.0
	band.anchor_top = 0.36
	band.anchor_bottom = 0.64
	root.add_child(band)
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", 92)
	label.add_theme_color_override("font_color", Color("#fff4d6"))
	label.add_theme_color_override("font_outline_color", Color("#5a1000"))
	label.add_theme_constant_override("outline_size", 22)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(label)
	var vw: float = get_viewport().get_visible_rect().size.x if get_viewport() != null else 1280.0
	band.position.x = -vw
	label.position.x = vw * 0.6
	label.modulate.a = 0.0
	var was_paused := get_tree().paused
	get_tree().paused = true
	var t := root.create_tween()
	t.set_ignore_time_scale(true)
	t.set_parallel(true)
	t.tween_property(dim, "color:a", 0.55, 0.15)
	t.tween_property(band, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "position:x", 0.0, 0.25).set_delay(0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 1.0, 0.15).set_delay(0.1)
	t.chain().tween_interval(maxf(0.1, sec - 0.6))
	t.chain().tween_property(band, "position:x", vw, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(label, "modulate:a", 0.0, 0.18)
	t.tween_property(dim, "color:a", 0.0, 0.2)
	t.chain().tween_callback(func() -> void:
		get_tree().paused = was_paused
		root.queue_free())


func _exclaim(at: Vector3, words: Array) -> void:
	if words.is_empty():
		return
	var label := Label3D.new()
	label.name = "Exclaim"
	label.text = tr(String(words[_rng.randi_range(0, words.size() - 1)]))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = int(exclaim.get("size", 96))
	label.outline_size = 18
	label.modulate = Color(String(exclaim.get("color", "#ffcf5a")))
	label.outline_modulate = Color(String(exclaim.get("outline", "#3a1a00")))
	label.pixel_size = 0.004
	label.add_to_group(&"skill_fx_node")
	_scene_root().add_child(label)
	label.global_position = at + Vector3(_rng.randf_range(-0.3, 0.3), 0.6, 0)
	var sec := float(exclaim.get("sec", 0.8))
	var t := label.create_tween()
	t.set_parallel(true)
	t.tween_property(label, "global_position:y", label.global_position.y + float(exclaim.get("rise", 1.2)), sec)
	t.tween_property(label, "modulate:a", 0.0, sec).set_delay(sec * 0.5)
	t.chain().tween_callback(label.queue_free)
	fired.append([&"exclaim", StringName(label.text)])


func _glow_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m


func _kanok_material(base: Color, accent: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec4 base_color : source_color;
uniform vec4 accent : source_color;
void fragment() {
	vec2 uv = UV * vec2(18.0, 2.0);
	// Repeating flame-like curls in the spirit of kanok scrollwork (procedural, original).
	float curl = sin(uv.x * 3.14159 + sin(uv.y * 3.14159 * 2.0) * 1.6);
	float flame = smoothstep(0.55, 0.6, abs(curl) * (1.0 - abs(UV.y - 0.5) * 1.6));
	float edge = smoothstep(0.42, 0.5, abs(UV.y - 0.5));
	vec3 c = mix(base_color.rgb, accent.rgb, max(flame, edge));
	COLOR = vec4(c, 0.95);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("accent", accent)
	return m


func _fade_out(node: MeshInstance3D, sec: float) -> void:
	var t := node.create_tween()
	t.tween_property(node.material_override, "albedo_color:a", 0.0, maxf(0.01, sec))
	t.tween_callback(node.queue_free)


func _host(id: StringName) -> Node3D:
	var root_node := _scene_root()
	for ca in root_node.find_children("CombatActor", "", true, false):
		if StringName(ca.get("actor_id")) == id and ca.get_parent() is Node3D:
			return ca.get_parent() as Node3D
	return null


func _scene_root() -> Node:
	var scene := get_tree().current_scene if get_tree() != null else null
	return scene if scene != null else get_parent()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	# Release audio playbacks now, so none outlive the scene (headless runs report them as leaks).
	if get_tree() != null:
		for n in get_tree().get_nodes_in_group(&"skill_fx_sound"):
			n.call("stop")
			n.set("stream", null)
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false
	if camera != null and is_instance_valid(camera) and _base_fov > 0.0:
		camera.fov = _base_fov


func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
