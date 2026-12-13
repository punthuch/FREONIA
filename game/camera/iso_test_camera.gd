## Simple isometric test camera (full RO camera is WP-2.3).
extends Camera3D

@export var target_path: NodePath
@export var follow_distance: float = 14.0
@export var pitch_degrees: float = 50.0
@export var yaw_degrees: float = 45.0

var _target: Node3D


func _ready() -> void:
	fov = 30.0
	current = true
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null and get_parent() != null:
		_target = get_parent().get_node_or_null("Player") as Node3D
	_snap_to_target()


func _process(_delta: float) -> void:
	_snap_to_target()


func _snap_to_target() -> void:
	if _target == null:
		return
	var focus: Vector3 = _target.global_position + Vector3(0.0, 1.0, 0.0)
	var yaw := deg_to_rad(yaw_degrees)
	var pitch := deg_to_rad(pitch_degrees)
	var offset := Vector3(
		follow_distance * cos(pitch) * sin(yaw),
		follow_distance * sin(pitch),
		follow_distance * cos(pitch) * cos(yaw)
	)
	global_position = focus + offset
	look_at(focus, Vector3.UP)
