## WP-A.3: shows a WP-A.2 model for an actor (visual only, no rules).
## Place as a child of the actor's facing MeshInstance3D (the controllers rotate that node), with
## position at the actor's feet. Plays the model's AnimationPlayer clips when it has one:
## idle/walk/run from body speed, windup/active/recovery from the CombatActor's action phases
## (scaled to the real phase length), dodge for the dodge action, hit when this actor is hit.
## Enemies call set_highlight() for the telegraph flash.
class_name ActorVisual
extends Node3D

@export var model_scene: PackedScene
@export var walk_speed := 0.3
@export var run_speed := 5.5

var model: Node3D
var _player: AnimationPlayer
var _body: CharacterBody3D
var _actor: Node
var _action_clip := false
var _hit_until := 0.0
var _overlay: StandardMaterial3D
## Admin preview: while on, clips play only through preview_play/preview_step (no automatic clips).
var preview := false

func _ready() -> void:
	if model_scene == null:
		return
	model = model_scene.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	_player = model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var n: Node = get_parent()
	while n != null and not n is CharacterBody3D:
		n = n.get_parent()
	_body = n as CharacterBody3D
	if _body == null:
		return
	_actor = _body.get_node_or_null("CombatActor")
	if _actor != null and _actor.has_signal("action_phase_changed"):
		_actor.action_phase_changed.connect(_on_phase)
	if _actor != null and _actor.has_method("find_combat_bus"):
		var bus: Node = _actor.find_combat_bus()
		if bus != null and bus.has_signal("combat_event"):
			bus.combat_event.connect(_on_combat_event)
		if bus != null and bus.has_signal("actor_died"):
			bus.actor_died.connect(_on_actor_died)
	_play("idle")

## WP-A.2s: swaps the shown model for the 2D paper doll (PaperDollModel) drawn from art_root.
## False (nothing changes) when that folder has no rig. Call before the equipment is first shown.
func use_paper_doll(art_root: String, weapons_root: String) -> bool:
	if not FileAccess.file_exists(art_root.path_join("rig/s.json")):
		return false
	var doll := PaperDollModel.new()
	doll.art_root = art_root
	doll.weapons_root = weapons_root
	doll.name = "Model"
	if model != null:
		remove_child(model)
		model.queue_free()
	model = doll
	add_child(model)
	_player = model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	_action_clip = false
	_play("idle")
	return true

## WP-A.2b: the model's EquipmentVisuals node (Codex, Model/EquipmentVisuals), or null.
func equipment_visuals() -> Node:
	return model.get_node_or_null("EquipmentVisuals") if model != null else null

func has_animations() -> bool:
	return _player != null

func current_clip() -> StringName:
	return _player.current_animation if _player != null else &""

## WP-A.4: plays "fall" (held) when this actor dies, and "talk" while talking. Revive or talk(false)
## gives the clip back to movement.
var fallen := false
var talking := false

func _on_actor_died(actor_id: StringName) -> void:
	if _actor == null or actor_id != _actor.get("actor_id") or _player == null or not _player.has_animation("fall"):
		return
	fallen = true
	_action_clip = false
	_player.speed_scale = 1.0
	_player.play("fall")

func talk(on: bool) -> void:
	talking = on and _player != null and _player.has_animation("talk")
	if talking:
		_player.speed_scale = 1.0
		_player.play("talk")

## C-05: plays the wai khru dance across `seconds` (the ritual length); ritual(false) gives the clip back.
var performing := false

func ritual(on: bool, seconds: float = 3.0) -> void:
	performing = on and _player != null and _player.has_animation("wai_khru")
	if performing:
		_action_clip = false
		var length := _player.get_animation("wai_khru").length
		_player.speed_scale = clampf(length / maxf(0.1, seconds), 0.25, 4.0)
		_player.play("wai_khru")
		_player.seek(0.0, true)
	elif _player != null:
		_play("idle")

func _process(_delta: float) -> void:
	if fallen and _actor != null and _actor.get("resources") != null and not _actor.resources.dead:
		fallen = false
		_hit_until = 0.0
		_play("idle")
	if preview or fallen or talking or performing or _player == null or _body == null or _action_clip:
		return
	if Time.get_ticks_msec() / 1000.0 < _hit_until:
		return
	var v := _body.velocity
	var speed := Vector2(v.x, v.z).length()
	if speed >= run_speed:
		_play("run")
	elif speed >= walk_speed:
		_play("walk")
	else:
		_play("idle")

func _on_phase(_actor_id: StringName, action_id: StringName, phase: StringName) -> void:
	if _player == null or preview:
		return
	var dodge := String(action_id).begins_with("dodge")
	var doll: Variant = model.get("doll") if model != null else null
	if doll is PaperDoll2D and phase == &"windup":
		(doll as PaperDoll2D).move = (doll as PaperDoll2D).move_for_action(action_id)
	match phase:
		&"windup", &"active", &"recovery":
			_action_clip = true
			if dodge:
				if phase == &"windup" or not _player.current_animation == &"dodge":
					_play("dodge", _action_seconds())
			else:
				_play(String(phase), _phase_seconds())
		_:
			_action_clip = false

## Seconds of the current phase from the action machine (0 when unknown).
func _phase_seconds() -> float:
	if _actor == null or not _actor.has_method("get_phase_length_ticks"):
		return 0.0
	var hz: float = _actor.get_action_hz() if _actor.has_method("get_action_hz") else 60.0
	return float(_actor.get_phase_length_ticks()) / maxf(1.0, hz)

## A dodge plays one clip across the whole action: use the phase in progress times three as an estimate.
func _action_seconds() -> float:
	return _phase_seconds() * 3.0

func _play(clip: String, seconds := 0.0) -> void:
	if _player == null or not _player.has_animation(clip):
		return
	var length := _player.get_animation(clip).length
	var rate := 1.0
	if seconds > 0.0 and length > 0.0:
		rate = clampf(length / seconds, 0.25, 4.0)
	if _player.current_animation == clip and not _action_clip:
		_player.speed_scale = rate
		return
	_player.speed_scale = rate
	_player.play(clip)
	if _action_clip:
		_player.seek(0.0, true)

func _on_combat_event(event: Object) -> void:
	if _player == null or _actor == null or event == null:
		return
	var ctx: Object = event.get("context")
	var result: Object = event.get("result")
	if ctx == null or result == null or not result.get("hit"):
		return
	if ctx.get("defender_id") != _actor.get("actor_id"):
		return
	if _action_clip:
		return
	_play("hit")
	_hit_until = Time.get_ticks_msec() / 1000.0 + _player.get_animation("hit").length

# --- Admin preview -----------------------------------------------------------------------------------

func clip_names() -> PackedStringArray:
	return _player.get_animation_list() if _player != null else PackedStringArray()


## Plays one clip at a speed (0 = frozen), optionally looping, ignoring movement and combat phases.
func preview_play(clip: String, speed: float = 1.0, loop: bool = false) -> bool:
	if _player == null or not _player.has_animation(clip):
		return false
	preview = true
	var anim := _player.get_animation(clip)
	if not anim.has_meta("base_loop"):
		anim.set_meta("base_loop", anim.loop_mode)
	anim.loop_mode = Animation.LOOP_LINEAR if loop else anim.get_meta("base_loop")
	_player.play(clip)
	_player.seek(0.0, true)
	_player.speed_scale = speed
	return true


## Freezes the preview clip and moves it by `frames` (1/60 s each, negative goes back).
func preview_step(frames: int) -> float:
	if _player == null or _player.current_animation == &"":
		return 0.0
	preview = true
	_player.speed_scale = 0.0
	var length := _player.current_animation_length
	var t := clampf(_player.current_animation_position + frames / 60.0, 0.0, length)
	_player.seek(t, true)
	return t


func preview_speed(speed: float) -> void:
	if _player != null:
		_player.speed_scale = speed


## Back to automatic clips (movement and combat phases).
func end_preview() -> void:
	if _player == null:
		preview = false
		return
	for clip in _player.get_animation_list():
		var anim := _player.get_animation(clip)
		if anim.has_meta("base_loop"):
			anim.loop_mode = anim.get_meta("base_loop")
	preview = false
	_action_clip = false
	_player.speed_scale = 1.0
	_play("idle")

## Telegraph flash for enemies: tints every mesh of the model.
func set_highlight(on: bool) -> void:
	if model == null:
		return
	if model.has_method("set_highlight"):
		model.call("set_highlight", on)
		return
	if _overlay == null:
		_overlay = StandardMaterial3D.new()
		_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_overlay.albedo_color = Color(1.0, 0.8, 0.1, 0.45)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_overlay = _overlay if on else null
