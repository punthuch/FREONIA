## WP-2.2: CharacterBody3D walk / sprint / dodge / facing.
## Movement from data/defs/movement/player.json (movement@1).
## Dodge through CombatActor → ActionStateMachine (dodge_roll); i-frames via ASM phase_tick.
## WP-2.12: ClickToMove (nav path + auto-attack); WASD/dodge cancel path.
class_name PlayerController
extends CharacterBody3D

const MOVE_PATH := "res://data/defs/movement/player.json"
const DODGE_ACTION_PATH := "res://data/defs/actions/dodge_roll.json"
const COMBAT_RULES_PATH := "res://data/defs/rules/combat_rules.json"
const Rounding = preload("res://core/math/rounding.gd")
const ClickToMoveScript := preload("res://game/player/click_to_move.gd")

signal dodge_started
signal dodge_finished
signal facing_changed(facing: Vector3)

@export var camera_path: NodePath
@export var combat_actor_path: NodePath = NodePath("CombatActor")
@export var hurtbox_path: NodePath = NodePath("Hurtbox")

var walk_speed: float = 4.0
var sprint_speed: float = 6.5
var accel: float = 30.0
var turn_rate: float = 720.0
var dodge_distance: float = 4.0
var aim_ray_length: float = 80.0
var gravity: float = 20.0
var click_stop_distance: float = 0.4
var auto_attack_range: float = 1.6

## Test seams (null = read Input / camera ray).
var test_move_vector: Variant = null
var test_sprint: Variant = null
var test_aim_point: Variant = null
var test_floor_y: Variant = null

var _facing: Vector3 = Vector3(0.0, 0.0, -1.0)
var _sprint_on: bool = false

var _dodge_id: StringName = &"dodge_roll"
var _dodge_active_sec: float = 0.25
var _iframe_from: float = 0.0
var _iframe_to: float = 0.25
var _iframe_from_tick: int = 0
var _iframe_to_tick: int = 0

var _dodge_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _dodge_speed: float = 0.0
var _last_action_phase: StringName = &"idle"
var _dodging: bool = false

var _combat_actor: CombatActor
var _hurtbox: Area3D
var _hurtbox_shape: CollisionShape3D
var click_move: ClickToMove


func _ready() -> void:
	_load_move_rules()
	_load_dodge_action()
	if collision_layer == 0:
		collision_layer = PhysicsLayers.PLAYER_BODY
	if collision_mask == 0:
		collision_mask = PhysicsLayers.WORLD
	add_to_group(&"player_target")
	_bind_combat_actor()
	_recompute_iframe_ticks()
	_bind_hurtbox()
	_ensure_click_to_move()


func _physics_process(delta: float) -> void:
	_poll_sprint_toggle()
	if _combat_actor != null:
		_combat_actor.tick_actions(delta)
	_sync_phase_from_asm()
	if _dodging and get_dodge_phase() == &"active":
		velocity.x = _dodge_dir.x * _dodge_speed
		velocity.z = _dodge_dir.z * _dodge_speed
		_apply_iframe_hurtbox()
	elif _dodging:
		velocity.x = 0.0
		velocity.z = 0.0
		_set_hurtbox_vulnerable(true)
	else:
		_apply_locomotion(delta)
		_set_hurtbox_vulnerable(true)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	_update_facing(delta)


func get_move_vector() -> Vector2:
	if test_move_vector is Vector2:
		return test_move_vector as Vector2
	var raw := Vector2(
		Input.get_axis(&"move_left", &"move_right"),
		Input.get_axis(&"move_down", &"move_up")
	)
	if raw.length() > 1.0:
		return raw.normalized()
	return raw


func is_sprinting() -> bool:
	if test_sprint != null:
		return bool(test_sprint)
	return _sprint_on


func get_facing() -> Vector3:
	return _facing


func get_dodge_phase() -> StringName:
	if _combat_actor == null:
		return &"idle"
	if not _dodging:
		return &"idle"
	return _combat_actor.get_action_phase()


func is_invulnerable() -> bool:
	if get_dodge_phase() != &"active":
		return false
	if _combat_actor == null or _combat_actor.get_current_action_id() != _dodge_id:
		return false
	var t: int = _combat_actor.get_phase_tick()
	return t >= _iframe_from_tick and t < _iframe_to_tick


func get_iframe_tick_window() -> Vector2i:
	return Vector2i(_iframe_from_tick, _iframe_to_tick)


## ASM phase_tick while dodge active (replaces scene physics-tick counting).
func get_phase_tick() -> int:
	if _combat_actor == null:
		return 0
	return _combat_actor.get_phase_tick()


func get_phase_length_ticks() -> int:
	if _combat_actor == null:
		return 0
	return _combat_actor.get_phase_length_ticks()


## Compat alias for WP-2.2 tests — now ASM phase_tick, not physics frames.
func get_active_physics_ticks() -> int:
	return get_phase_tick()


func is_hurtbox_monitorable() -> bool:
	if _hurtbox == null:
		return false
	return _hurtbox.monitorable


## Public entry for InputRouter combat_request(&"dodge") and headless tests.
## No-arg / zero dir: current move input, else facing (not mouse aim).
func request_dodge(dir: Vector3 = Vector3.ZERO) -> bool:
	if _combat_actor == null and not _bind_combat_actor():
		return false
	cancel_click_path(&"dodge")
	var horizontal := dir
	horizontal.y = 0.0
	if horizontal.length_squared() < 0.0001:
		var move2 := get_move_vector()
		var wish := Vector3(move2.x, 0.0, -move2.y)
		if wish.length_squared() > 0.0001:
			horizontal = wish.normalized()
		else:
			horizontal = _facing
	else:
		horizontal = horizontal.normalized()
	_dodge_dir = horizontal
	var hz := _action_hz()
	if hz <= 0.0:
		push_error("PlayerController: action_hz missing from combat_rules")
		return false
	# Prefer ASM-quantised active length (round_away(active_sec * action_hz)).
	var active_ticks := maxi(1, Rounding.round_away(_dodge_active_sec * hz))
	var travel_time := float(active_ticks) / hz
	_dodge_speed = dodge_distance / travel_time
	var started: bool = _combat_actor.start_action(_dodge_id)
	if not started:
		return false
	_dodging = true
	_last_action_phase = _combat_actor.get_action_phase()
	return true


func _bind_combat_actor() -> bool:
	var node := get_node_or_null(combat_actor_path)
	if node is CombatActor:
		_combat_actor = node as CombatActor
	else:
		_combat_actor = get_node_or_null("CombatActor") as CombatActor
	if _combat_actor == null:
		push_error("PlayerController: CombatActor child required")
		return false
	_combat_actor.actor_id = &"player" if _combat_actor.actor_id == &"actor" else _combat_actor.actor_id
	if not _combat_actor.ensure_action_systems():
		return false
	if not _combat_actor.action_phase_changed.is_connected(_on_action_phase_changed):
		_combat_actor.action_phase_changed.connect(_on_action_phase_changed)
	_recompute_iframe_ticks()
	return true


func _bind_hurtbox() -> void:
	var node := get_node_or_null(hurtbox_path)
	if node is Area3D:
		_hurtbox = node as Area3D
	else:
		_hurtbox = get_node_or_null("Hurtbox") as Area3D
	if _hurtbox == null:
		_hurtbox = Area3D.new()
		_hurtbox.name = "Hurtbox"
		add_child(_hurtbox)
		var shape := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		shape.shape = cap
		_hurtbox.add_child(shape)
	_hurtbox.add_to_group(&"hurtbox")
	_hurtbox.monitoring = false
	_hurtbox.monitorable = true
	_hurtbox.collision_layer = PhysicsLayers.PLAYER_HURTBOX
	_hurtbox.collision_mask = 0
	_hurtbox_shape = _hurtbox.get_node_or_null("CollisionShape3D") as CollisionShape3D


func _on_action_phase_changed(_actor: StringName, action_id: StringName, phase: StringName) -> void:
	if action_id != _dodge_id:
		return
	_last_action_phase = phase
	if phase == &"windup":
		_dodging = true
		dodge_started.emit()
	elif phase == &"active":
		# Prefer live ASM active length for travel once active is entered.
		var len_ticks: int = _combat_actor.get_phase_length_ticks() if _combat_actor != null else 0
		var hz := _action_hz()
		if len_ticks > 0 and hz > 0.0:
			_dodge_speed = dodge_distance / (float(len_ticks) / hz)
	elif phase == &"idle":
		_dodging = false
		_set_hurtbox_vulnerable(true)
		dodge_finished.emit()


func _sync_phase_from_asm() -> void:
	if _combat_actor == null:
		return
	var phase: StringName = _combat_actor.get_action_phase()
	var aid: StringName = _combat_actor.get_current_action_id()
	if aid == _dodge_id or _dodging:
		if phase != _last_action_phase:
			if phase == &"idle" and _dodging:
				_dodging = false
				_set_hurtbox_vulnerable(true)
				dodge_finished.emit()
			_last_action_phase = phase


func _apply_iframe_hurtbox() -> void:
	_set_hurtbox_vulnerable(not is_invulnerable())


func _set_hurtbox_vulnerable(vulnerable: bool) -> void:
	if _hurtbox == null:
		return
	_hurtbox.monitorable = vulnerable
	if _hurtbox_shape != null:
		_hurtbox_shape.disabled = not vulnerable


func _poll_sprint_toggle() -> void:
	if test_sprint != null:
		return
	if InputMap.has_action(&"sprint") and Input.is_action_just_pressed(&"sprint"):
		_sprint_on = not _sprint_on


func _apply_locomotion(delta: float) -> void:
	var move2 := get_move_vector()
	var wish := Vector3(move2.x, 0.0, -move2.y)
	if wish.length_squared() > 0.0001:
		# WASD cancels click path immediately (docs/09).
		cancel_click_path(&"wasd")
		wish = wish.normalized()
	elif click_move != null:
		wish = click_move.get_nav_wish()
	var target := Vector3.ZERO
	if wish.length_squared() > 0.0001:
		wish = wish.normalized()
		var speed := sprint_speed if is_sprinting() else walk_speed
		target = wish * speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var max_step := accel * delta
	var delta_v := target - horizontal
	if delta_v.length() <= max_step:
		horizontal = target
	else:
		horizontal += delta_v.normalized() * max_step
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func cancel_click_path(reason: StringName = &"player_command") -> void:
	if click_move != null:
		click_move.cancel_path(reason)


func _ensure_click_to_move() -> void:
	click_move = get_node_or_null("ClickToMove") as ClickToMove
	if click_move == null:
		click_move = ClickToMoveScript.new() as ClickToMove
		click_move.name = "ClickToMove"
		add_child(click_move)
	click_move.stop_distance = click_stop_distance
	click_move.auto_attack_range = auto_attack_range
	click_move.setup(self, &"muay_punch_jab")


func _update_facing(delta: float) -> void:
	var aim: Variant = _resolve_aim_point()
	var desired: Vector3 = _facing
	if aim is Vector3:
		var aim_point: Vector3 = aim
		var to_aim: Vector3 = aim_point - global_position
		to_aim.y = 0.0
		if to_aim.length_squared() > 0.0001:
			desired = to_aim.normalized()
	else:
		var move2: Vector2 = get_move_vector()
		var wish := Vector3(move2.x, 0.0, -move2.y)
		if wish.length_squared() > 0.0001:
			desired = wish.normalized()
		elif click_move != null and click_move.get_nav_wish().length_squared() > 0.0001:
			desired = click_move.get_nav_wish().normalized()
		elif click_move != null and click_move.get_attack_target() != null:
			var to_tgt: Vector3 = click_move.get_attack_target().global_position - global_position
			to_tgt.y = 0.0
			if to_tgt.length_squared() > 0.0001:
				desired = to_tgt.normalized()
		elif _dodging:
			desired = _dodge_dir
	desired.y = 0.0
	if desired.length_squared() < 0.0001:
		return
	desired = desired.normalized()
	var max_deg := turn_rate * delta
	var angle := rad_to_deg(acos(clampf(_facing.dot(desired), -1.0, 1.0)))
	var next: Vector3
	if angle <= max_deg or angle < 0.01:
		next = desired
	else:
		var t := max_deg / angle
		next = _facing.slerp(desired, t).normalized()
		next.y = 0.0
		if next.length_squared() > 0.0001:
			next = next.normalized()
		else:
			next = desired
	if next.distance_squared_to(_facing) > 0.0001:
		_facing = next
		facing_changed.emit(_facing)
	var mesh := get_node_or_null("MeshInstance3D") as Node3D
	if mesh != null and _facing.length_squared() > 0.0001:
		var mesh_target: Vector3 = mesh.global_position + _facing
		if absf(_facing.dot(Vector3.UP)) < 0.99:
			mesh.look_at(mesh_target, Vector3.UP)


func _resolve_aim_point() -> Variant:
	if test_aim_point is Vector3:
		return test_aim_point
	var cam: Camera3D = _resolve_camera()
	if cam == null:
		return null
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return null
	var mouse: Vector2 = viewport.get_mouse_position()
	var from: Vector3 = cam.project_ray_origin(mouse)
	var dir: Vector3 = cam.project_ray_normal(mouse)
	var floor_y: float = 0.0
	if test_floor_y != null:
		floor_y = float(test_floor_y)
	if absf(dir.y) < 0.0001:
		return null
	var t: float = (floor_y - from.y) / dir.y
	if t < 0.0 or t > aim_ray_length:
		return null
	return from + dir * t


func _resolve_camera() -> Camera3D:
	if camera_path != NodePath(""):
		var node: Node = get_node_or_null(camera_path)
		if node is Camera3D:
			return node as Camera3D
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return null
	return viewport.get_camera_3d()


func _load_move_rules() -> void:
	if not FileAccess.file_exists(MOVE_PATH):
		push_error("Missing movement def: " + MOVE_PATH)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Invalid movement JSON: " + MOVE_PATH)
		return
	var d: Dictionary = data
	if str(d.get("schema", "")) != "movement@1":
		push_error("movement schema must be movement@1: " + MOVE_PATH)
		return
	walk_speed = float(d.get("walk_speed", walk_speed))
	sprint_speed = float(d.get("sprint_speed", sprint_speed))
	accel = float(d.get("accel", accel))
	turn_rate = float(d.get("turn_rate", turn_rate))
	dodge_distance = float(d.get("dodge_distance", dodge_distance))
	aim_ray_length = float(d.get("aim_ray_length", aim_ray_length))
	gravity = float(d.get("gravity", gravity))
	click_stop_distance = float(d.get("click_stop_distance", click_stop_distance))
	auto_attack_range = float(d.get("auto_attack_range", auto_attack_range))


func _load_dodge_action() -> void:
	if not FileAccess.file_exists(DODGE_ACTION_PATH):
		push_error("Missing dodge ActionDef: " + DODGE_ACTION_PATH)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DODGE_ACTION_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Invalid dodge ActionDef JSON")
		return
	var d: Dictionary = data
	_dodge_id = StringName(str(d.get("id", "dodge_roll")))
	_dodge_active_sec = float(d.get("active", 0.25))
	var iframe: Variant = d.get("iframe", {})
	if typeof(iframe) == TYPE_DICTIONARY:
		_iframe_from = float(iframe.get("from", 0.0))
		_iframe_to = float(iframe.get("to", _dodge_active_sec))
	_recompute_iframe_ticks()


func _recompute_iframe_ticks() -> void:
	var hz := _action_hz()
	if hz <= 0.0:
		return
	_iframe_from_tick = Rounding.round_away(_iframe_from * hz)
	_iframe_to_tick = Rounding.round_away(_iframe_to * hz)


## action_hz from CombatActor / combat_rules.json — never a hard-coded 60.0 literal.
func _action_hz() -> float:
	if _combat_actor != null:
		var hz := _combat_actor.get_action_hz()
		if hz > 0.0:
			return hz
	if not FileAccess.file_exists(COMBAT_RULES_PATH):
		return 0.0
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(COMBAT_RULES_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return 0.0
	return float(data.get("action_hz", 0))
