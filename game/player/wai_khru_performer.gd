## C-05: the player's wai khru (docs/09, SYS_WAIKRU). Hold V (or the pad's left stick) for ritual_sec
## while standing still: the paper doll dances the three beats, a gold aura grows at the feet and the
## HUD shows the hold bar. Letting go, moving, starting an action or taking a hit cancels it (no buff,
## no cooldown). On completion the buff (ขวัญ: damage, สมาธิ: poise) runs for duration_sec with chips on
## the HUD, and the cooldown starts. Settings "toggle instead of hold" is honoured through
## GameSettings.hold_toggle. Every number is in data/defs/effects/wai_khru.json; the bonus itself is
## applied by core WaiKhru.apply_to on the player's outgoing CombatContext.
class_name WaiKhruPerformer
extends Node3D

const DEF_PATH := "res://data/defs/effects/wai_khru.json"
const ACTION := &"wai_khru"
const MOVE_CANCEL := 0.3

## Tests drive the hold without Input (null = read the wai_khru action).
var test_hold: Variant = null

var wai: WaiKhru
var aura_color := Color("#ffcf5a")
var last_cancel: StringName = &""
var _player: Node
var _actor: CombatActor
var _visual: Node
var _hud: Node
var _fx: Node
var _settings: Node
var _bus: Node
var _prev_raw := false
var _aura: CPUParticles3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _chained_hook: Callable


func _ready() -> void:
	_player = get_parent()
	_actor = _player.get_node_or_null("CombatActor") as CombatActor
	_bus = get_node_or_null("/root/CombatBus")
	_settings = get_node_or_null("/root/Settings")
	if _actor == null or not _actor.ensure_action_systems():
		return
	var def: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH)) if FileAccess.file_exists(DEF_PATH) else null
	wai = WaiKhru.new()
	if not wai.setup(def if def is Dictionary else {}, _actor.poise as PoiseTracker):
		push_error("WaiKhruPerformer: invalid %s" % DEF_PATH)
		wai = null
		return
	if def.get("aura_color") is String:
		aura_color = Color(def.aura_color)
	wai.ritual_started.connect(_on_started)
	wai.ritual_cancelled.connect(_on_cancelled)
	wai.buff_started.connect(_on_buff_started)
	wai.buff_ended.connect(_on_buff_ended)
	# Outgoing hits get the buff; keep any hook that was already there.
	_chained_hook = _actor.context_hook
	_actor.context_hook = _apply_hook
	if _bus != null:
		_bus.combat_event.connect(_on_combat_event)
	_build_aura()


func _apply_hook(ctx: CombatContext) -> void:
	if _chained_hook.is_valid():
		_chained_hook.call(ctx)
	wai.apply_to(ctx)


func _physics_process(delta: float) -> void:
	if wai == null:
		return
	var active := _held()
	if wai.in_ritual():
		if not active:
			wai.release()
		elif _moving() or _actor.get_action_phase() != &"idle" or _actor.resources.dead:
			_release_hold()
			wai.release()
	elif active and wai.can_start() and _can_begin():
		wai.start()
	wai.tick(delta)
	_update_view()


## The ritual may begin only standing, idle and alive.
func _can_begin() -> bool:
	return not _moving() and _actor.get_action_phase() == &"idle" and not _actor.resources.dead


func _moving() -> bool:
	return _player.has_method("get_move_vector") and (_player.call("get_move_vector") as Vector2).length() > MOVE_CANCEL


func _held() -> bool:
	var raw: bool = bool(test_hold) if test_hold != null else (InputMap.has_action(ACTION) and Input.is_action_pressed(ACTION))
	var just := raw and not _prev_raw
	_prev_raw = raw
	var ht: Variant = _settings.get("hold_toggle") if _settings != null else null
	if ht is HoldToggle:
		return (ht as HoldToggle).update(ACTION, raw, just)
	return raw


func _release_hold() -> void:
	var ht: Variant = _settings.get("hold_toggle") if _settings != null else null
	if ht is HoldToggle:
		(ht as HoldToggle).release(ACTION)


func _on_combat_event(event: CombatEvent) -> void:
	if event == null or event.context == null or event.context.defender_id != _actor.actor_id:
		return
	if wai.notify_hit(event.result):
		_release_hold()


func _on_started() -> void:
	last_cancel = &""
	var v := _visual_node()
	if v != null and v.has_method("ritual"):
		v.call("ritual", true, wai.ritual_sec)
	_sound("whoosh", -12.0)


func _on_cancelled(reason: StringName) -> void:
	last_cancel = reason
	var v := _visual_node()
	if v != null and v.has_method("ritual"):
		v.call("ritual", false)
	if reason == &"hit":
		_banner(tr("WAI_KHRU_BROKEN"), Color("#ff7a5a"))


func _on_buff_started() -> void:
	_release_hold()
	var v := _visual_node()
	if v != null and v.has_method("ritual"):
		v.call("ritual", false)
	_banner(tr("WAI_KHRU_DONE"), aura_color)
	_sound("gong", -4.0)


func _on_buff_ended() -> void:
	var hud := _hud_node()
	if hud != null:
		hud.call("clear_buff", &"khwan")
		hud.call("clear_buff", &"samadhi")


func _update_view() -> void:
	var hud := _hud_node()
	if hud != null and hud.has_method("set_ritual"):
		hud.call("set_ritual", wai.ritual_progress())
		if wai.buff_active():
			var left := ceili(wai.buff_left())
			hud.call("set_buff", &"khwan", tr("BUFF_KHWAN") % [roundi(wai.damage_pct * 100.0), left], aura_color)
			hud.call("set_buff", &"samadhi", tr("BUFF_SAMADHI") % [wai.poise_bonus, left], Color("#9fd8ff"))
		if wai.cooldown_left() > 0.0 and not wai.buff_active():
			hud.call("set_buff", &"wai_cooldown", tr("WAI_KHRU_COOLDOWN") % ceili(wai.cooldown_left()), Color(0.7, 0.7, 0.7))
		else:
			hud.call("clear_buff", &"wai_cooldown")
	# Aura: grows during the ritual, a soft glow while the buff lasts.
	var p := wai.ritual_progress()
	_aura.emitting = wai.in_ritual() or wai.buff_active()
	_aura.speed_scale = 1.0 if wai.in_ritual() else 0.5
	_ring.visible = wai.in_ritual() or wai.buff_active()
	var s := lerpf(0.4, 1.0, p) if wai.in_ritual() else 1.0
	_ring.scale = Vector3(s, 1.0, s)
	_ring_mat.albedo_color = Color(aura_color, 0.25 + 0.5 * p if wai.in_ritual() else 0.25)


func is_aura_on() -> bool:
	return _aura != null and _aura.emitting


func _build_aura() -> void:
	_aura = CPUParticles3D.new()
	_aura.name = "Aura"
	_aura.amount = 48
	_aura.lifetime = 1.2
	_aura.emitting = false
	_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_aura.emission_ring_axis = Vector3.UP
	_aura.emission_ring_radius = 0.7
	_aura.emission_ring_inner_radius = 0.5
	_aura.emission_ring_height = 0.05
	_aura.direction = Vector3.UP
	_aura.spread = 8.0
	_aura.gravity = Vector3(0, 0.6, 0)
	_aura.initial_velocity_min = 0.6
	_aura.initial_velocity_max = 1.2
	_aura.scale_amount_min = 0.04
	_aura.scale_amount_max = 0.09
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = aura_color
	mesh.material = mat
	_aura.mesh = mesh
	_aura.position = Vector3(0, 0.05, 0)
	add_child(_aura)
	_ring = MeshInstance3D.new()
	_ring.name = "AuraRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.72
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	torus.material = _ring_mat
	_ring.mesh = torus
	_ring.position = Vector3(0, 0.04, 0)
	_ring.visible = false
	add_child(_ring)


func _visual_node() -> Node:
	if _visual == null or not is_instance_valid(_visual):
		_visual = _player.get_node_or_null("MeshInstance3D/Visual")
	return _visual


func _hud_node() -> Node:
	if _hud == null or not is_instance_valid(_hud):
		var scene := get_tree().current_scene
		_hud = scene.find_child("CombatHud", true, false) if scene != null else null
	return _hud


func _fx_node() -> Node:
	if _fx == null or not is_instance_valid(_fx):
		var scene := get_tree().current_scene
		_fx = scene.find_child("SkillFx", true, false) if scene != null else null
	return _fx


func _banner(text: String, color: Color) -> void:
	var fx := _fx_node()
	if fx != null and fx.has_method("banner"):
		fx.call("banner", text, color, 1.2)


func _sound(id: String, db: float) -> void:
	var fx := _fx_node()
	if fx != null and fx.has_method("play_sound"):
		fx.call("play_sound", id, _player, db)
