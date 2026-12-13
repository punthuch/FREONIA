## WP-2.2: CharacterBody3D walk / sprint / dodge / facing.
## Speeds and dodge distance from data/defs/rules/player_move_rules.json.
## Dodge i-frame window from ActionDef `dodge_roll` (iframe relative to active phase).
## Click-to-move stays WP-2.12; camera follow WP-2.3.
class_name PlayerController
extends CharacterBody3D

const MOVE_RULES_PATH := "res://data/defs/rules/player_move_rules.json"
const DODGE_ACTION_PATH := "res://data/defs/actions/dodge_roll.json"

signal dodge_started
signal dodge_finished
signal facing_changed(facing: Vector3)

@export var camera_path: NodePath

var walk_speed: float = 5.0
var sprint_speed: float = 8.0
var dodge_distance: float = 3.0
var aim_ray_length: float = 80.0
var gravity: float = 20.0

## Test seams (null = read Input / camera ray).
var test_move_vector: Variant = null
var test_sprint: Variant = null
var test_aim_point: Variant = null
var test_floor_y: Variant = null

var _facing: Vector3 = Vector3(0.0, 0.0, -1.0)
var _sprint_on: bool = false

var _dodge_id: StringName = &"dodge_roll"
var _dodge_windup: float = 0.02
var _dodge_active: float = 0.25
var _dodge_recovery: float = 0.13
var _iframe_from: float = 0.0
var _iframe_to: float = 0.25
var _dodge_sta_cost: int = 15

var _dodge_phase: StringName = &"idle"
var _dodge_phase_left: float = 0.0
var _dodge_active_elapsed: float = 0.0
var _dodge_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _dodge_speed: float = 0.0


func _ready() -> void:
	_load_move_rules()
	_load_dodge_action()
	if collision_layer == 0:
		collision_layer = PhysicsLayers.PLAYER_BODY
	if collision_mask == 0:
		collision_mask = PhysicsLayers.WORLD


func _physics_process(delta: float) -> void:
	_poll_sprint_toggle()
	if _dodge_phase != &"idle":
		_tick_dodge(delta)
	else:
		_apply_locomotion(delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	_update_facing()


## WASD / stick move. Returns horizontal unit-ish Vector2 (x=right, y=forward in camera/world XZ).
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
	return _dodge_phase


## True while inside ActionDef iframe window during dodge active phase.
func is_invulnerable() -> bool:
	if _dodge_phase != &"active":
		return false
	return _dodge_active_elapsed >= _iframe_from and _dodge_active_elapsed <= _iframe_to


## Public entry for InputRouter combat_request(&"dodge") and headless tests.
func request_dodge(dir: Vector3 = Vector3.ZERO) -> bool:
	if _dodge_phase != &"idle":
		return false
	var horizontal := dir
	horizontal.y = 0.0
	if horizontal.length_squared() < 0.0001:
		horizontal = _facing
	horizontal = horizontal.normalized()
	_dodge_dir = horizontal
	var travel_time := maxf(_dodge_active, 0.001)
	_dodge_speed = dodge_distance / travel_time
	_dodge_active_elapsed = 0.0
	_enter_dodge_phase(&"windup", _dodge_windup)
	dodge_started.emit()
	return true


func _poll_sprint_toggle() -> void:
	if test_sprint != null:
		return
	if InputMap.has_action(&"sprint") and Input.is_action_just_pressed(&"sprint"):
		_sprint_on = not _sprint_on


func _apply_locomotion(_delta: float) -> void:
	var move2 := get_move_vector()
	var wish := Vector3(move2.x, 0.0, -move2.y)
	if wish.length_squared() > 0.0001:
		wish = wish.normalized()
		var speed := sprint_speed if is_sprinting() else walk_speed
		velocity.x = wish.x * speed
		velocity.z = wish.z * speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0



func _tick_dodge(delta: float) -> void:
	_dodge_phase_left -= delta
	if _dodge_phase == &"active":
		_dodge_active_elapsed += delta
		velocity.x = _dodge_dir.x * _dodge_speed
		velocity.z = _dodge_dir.z * _dodge_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	if _dodge_phase_left > 0.0:
		return
	match _dodge_phase:
		&"windup":
			_enter_dodge_phase(&"active", _dodge_active)
			_dodge_active_elapsed = 0.0
		&"active":
			velocity.x = 0.0
			velocity.z = 0.0
			_enter_dodge_phase(&"recovery", _dodge_recovery)
		&"recovery":
			_enter_dodge_phase(&"idle", 0.0)
			dodge_finished.emit()
		_:
			_enter_dodge_phase(&"idle", 0.0)


func _enter_dodge_phase(phase: StringName, duration: float) -> void:
	_dodge_phase = phase
	_dodge_phase_left = duration


func _update_facing() -> void:
	var aim: Variant = _resolve_aim_point()
	var next: Vector3 = _facing
	if aim is Vector3:
		var aim_point: Vector3 = aim
		var to_aim: Vector3 = aim_point - global_position
		to_aim.y = 0.0
		if to_aim.length_squared() > 0.0001:
			next = to_aim.normalized()
	else:
		var move2: Vector2 = get_move_vector()
		var wish := Vector3(move2.x, 0.0, -move2.y)
		if wish.length_squared() > 0.0001:
			next = wish.normalized()
		elif _dodge_phase == &"active" or _dodge_phase == &"windup":
			next = _dodge_dir
	if next.distance_squared_to(_facing) > 0.0001:
		_facing = next
		facing_changed.emit(_facing)
	# Do not look_at() the CharacterBody3D: hitbox/hurtbox offsets are authored in
	# body space (arena jab along +Z). Rotate a visual mesh child only when present.
	var mesh := get_node_or_null("MeshInstance3D") as Node3D
	if mesh != null and _facing.length_squared() > 0.0001:
		var mesh_target: Vector3 = mesh.global_position + _facing
		if absf(_facing.dot(Vector3.UP)) < 0.99:
			mesh.look_at(mesh_target, Vector3.UP)



## Returns Vector3 aim point, or null when unavailable.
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
	if not FileAccess.file_exists(MOVE_RULES_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVE_RULES_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var d: Dictionary = data
	walk_speed = float(d.get("walk_speed", walk_speed))
	sprint_speed = float(d.get("sprint_speed", sprint_speed))
	dodge_distance = float(d.get("dodge_distance", dodge_distance))
	aim_ray_length = float(d.get("aim_ray_length", aim_ray_length))
	gravity = float(d.get("gravity", gravity))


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
	_dodge_windup = float(d.get("windup", 0.02))
	_dodge_active = float(d.get("active", 0.25))
	_dodge_recovery = float(d.get("recovery", 0.13))
	var cost: Variant = d.get("cost", {})
	if typeof(cost) == TYPE_DICTIONARY and cost.has("sta"):
		_dodge_sta_cost = int(cost["sta"])
	var iframe: Variant = d.get("iframe", {})
	if typeof(iframe) == TYPE_DICTIONARY:
		_iframe_from = float(iframe.get("from", 0.0))
		_iframe_to = float(iframe.get("to", _dodge_active))
