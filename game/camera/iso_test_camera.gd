## WP-2.3 RO-style isometric camera: follow lerp, free yaw, 3-level zoom, lock-on, occlusion fade.
## Tunables: data/defs/camera/iso.json (camera_iso@1). No core/ edits. No combat auto-rotate.
extends Camera3D

const CAMERA_DEF_PATH := "res://data/defs/camera/iso.json"
const PhysicsLayersScript := preload("res://game/combat_nodes/physics_layers.gd")

@export var target_path: NodePath
@export var lock_candidates_group: StringName = &"lock_on_target"

## Headless / test seams (null = live Input).
var test_disable_input: bool = false
var test_cam_rotate_vector: Variant = null
var test_yaw_override: Variant = null
var test_lock_target: Variant = null

var pitch_degrees: float = 50.0
var yaw_degrees: float = 45.0
var follow_distance: float = 14.0

var _target: Node3D
var _lock_target: Node3D
var _locked: bool = false
var _zoom_index: int = 1
var _zoom_distances: Array[float] = [10.0, 14.0, 22.0]
var _pitch_min: float = 40.0
var _pitch_max: float = 60.0
var _north_yaw: float = 45.0
var _focus_height: float = 1.0
var _follow_lerp: float = 8.0
var _yaw_lerp: float = 12.0
var _distance_lerp: float = 10.0
var _rotate_deg_per_sec: float = 90.0
var _mouse_yaw_sens: float = 0.18
var _stick_yaw_sens: float = 120.0
var _lock_max_dist: float = 18.0
var _lock_padding: float = 1.25
var _fade_alpha: float = 0.28
var _fade_lerp: float = 10.0
var _desired_yaw: float = 45.0
var _desired_distance: float = 14.0
var _focus: Vector3 = Vector3.ZERO
## MeshInstance3D -> { original_override, original_surfaces, base_alpha, current, target }
var _faded: Dictionary = {}
## D-pad ↓ is on cam_zoom_out: tap = zoom out, hold >= threshold = reset north (LEAD PR #17).
const RESET_HOLD_SEC := 0.35
var _zoom_out_hold_sec: float = 0.0
var _zoom_out_hold_reset_done: bool = false
var _zoom_out_holding: bool = false


func _ready() -> void:
	_load_camera_def()
	current = true
	_resolve_target()
	_snap_focus_immediate()
	_apply_pose(true)


func _unhandled_input(event: InputEvent) -> void:
	if test_disable_input:
		return
	# RMB drag: action cam_rotate_drag held; mouse motion relative is raw while held.
	if event is InputEventMouseMotion and InputMap.has_action(&"cam_rotate_drag") and Input.is_action_pressed(&"cam_rotate_drag"):
		var motion := event as InputEventMouseMotion
		add_yaw_degrees(-motion.relative.x * _mouse_yaw_sens)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_resolve_target()
	if test_yaw_override != null:
		_desired_yaw = float(test_yaw_override)
		yaw_degrees = _desired_yaw
	else:
		_poll_rotate_input(delta)
		yaw_degrees = lerpf(yaw_degrees, _desired_yaw, 1.0 - exp(-_yaw_lerp * delta))
	follow_distance = lerpf(follow_distance, _desired_distance, 1.0 - exp(-_distance_lerp * delta))
	_update_focus(delta)
	_apply_pose(false)
	_update_occlusion_fade(delta)


## Public API — arena / tests / InputRouter stick.

func add_yaw_degrees(delta_yaw: float) -> void:
	_desired_yaw = _wrap_degrees(_desired_yaw + delta_yaw)


func set_yaw_degrees(yaw: float) -> void:
	_desired_yaw = _wrap_degrees(yaw)
	yaw_degrees = _desired_yaw


func reset_north() -> void:
	set_yaw_degrees(_north_yaw)


func cycle_zoom(step: int) -> void:
	if _zoom_distances.is_empty():
		return
	_zoom_index = clampi(_zoom_index + step, 0, _zoom_distances.size() - 1)
	_desired_distance = float(_zoom_distances[_zoom_index])


func set_zoom_index(index: int) -> void:
	if _zoom_distances.is_empty():
		return
	_zoom_index = clampi(index, 0, _zoom_distances.size() - 1)
	_desired_distance = float(_zoom_distances[_zoom_index])


func get_zoom_index() -> int:
	return _zoom_index


func get_zoom_level_count() -> int:
	return _zoom_distances.size()


func is_locked_on() -> bool:
	return _locked and _lock_target != null and is_instance_valid(_lock_target)


func get_lock_target() -> Node3D:
	if is_locked_on():
		return _lock_target
	return null


func get_focus_position() -> Vector3:
	return _focus


func toggle_lock_on() -> void:
	if _locked:
		clear_lock_on()
		return
	var candidate: Node3D = null
	if test_lock_target is Node3D:
		candidate = test_lock_target as Node3D
	else:
		candidate = _find_lock_candidate()
	if candidate == null:
		return
	_lock_target = candidate
	_locked = true


func clear_lock_on() -> void:
	_locked = false
	_lock_target = null


func apply_cam_rotate_vector(vector: Vector2, delta: float) -> void:
	if vector.length_squared() < 0.0001:
		return
	add_yaw_degrees(-vector.x * _stick_yaw_sens * delta)


func _load_camera_def() -> void:
	if not FileAccess.file_exists(CAMERA_DEF_PATH):
		push_error("Missing camera def: " + CAMERA_DEF_PATH)
		fov = 30.0
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMERA_DEF_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Invalid camera JSON: " + CAMERA_DEF_PATH)
		fov = 30.0
		return
	var d: Dictionary = data
	if str(d.get("schema", "")) != "camera_iso@1":
		push_error("camera schema must be camera_iso@1")
	pitch_degrees = clampf(float(d.get("pitch_degrees", 50.0)), 40.0, 60.0)
	_pitch_min = float(d.get("pitch_min_degrees", 40.0))
	_pitch_max = float(d.get("pitch_max_degrees", 60.0))
	pitch_degrees = clampf(pitch_degrees, _pitch_min, _pitch_max)
	fov = float(d.get("fov_degrees", 30.0))
	_north_yaw = float(d.get("north_yaw_degrees", 45.0))
	_desired_yaw = _north_yaw
	yaw_degrees = _north_yaw
	_focus_height = float(d.get("focus_height", 1.0))
	_follow_lerp = float(d.get("follow_lerp", 8.0))
	_yaw_lerp = float(d.get("yaw_lerp", 12.0))
	_distance_lerp = float(d.get("distance_lerp", 10.0))
	_rotate_deg_per_sec = float(d.get("rotate_deg_per_sec", 90.0))
	_mouse_yaw_sens = float(d.get("mouse_yaw_sensitivity", 0.18))
	_stick_yaw_sens = float(d.get("stick_yaw_sensitivity", 120.0))
	_lock_max_dist = float(d.get("lock_on_max_distance", 18.0))
	_lock_padding = float(d.get("lock_on_framing_padding", 1.25))
	_fade_alpha = float(d.get("occlusion_fade_alpha", 0.28))
	_fade_lerp = float(d.get("occlusion_fade_lerp", 10.0))
	_zoom_distances.clear()
	var zooms: Variant = d.get("zoom_distances", [10.0, 14.0, 22.0])
	if zooms is Array:
		for z in zooms:
			_zoom_distances.append(float(z))
	if _zoom_distances.is_empty():
		_zoom_distances = [10.0, 14.0, 22.0]
	_zoom_index = clampi(int(d.get("default_zoom_index", 1)), 0, _zoom_distances.size() - 1)
	_desired_distance = float(_zoom_distances[_zoom_index])
	follow_distance = _desired_distance


func _resolve_target() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null and get_parent() != null:
		_target = get_parent().get_node_or_null("Player") as Node3D
	if _locked:
		if test_lock_target is Node3D:
			_lock_target = test_lock_target as Node3D
		if _lock_target == null or not is_instance_valid(_lock_target):
			clear_lock_on()


func _snap_focus_immediate() -> void:
	_focus = _compute_desired_focus()


func _update_focus(delta: float) -> void:
	var desired := _compute_desired_focus()
	_focus = _focus.lerp(desired, 1.0 - exp(-_follow_lerp * delta))


func _compute_desired_focus() -> Vector3:
	if _target == null:
		return _focus
	var player_focus: Vector3 = _target.global_position + Vector3(0.0, _focus_height, 0.0)
	if not is_locked_on():
		return player_focus
	var lock_focus: Vector3 = _lock_target.global_position + Vector3(0.0, _focus_height, 0.0)
	return (player_focus + lock_focus) * 0.5


func _apply_pose(_immediate: bool) -> void:
	var distance := follow_distance
	if is_locked_on() and _target != null:
		var span: float = _target.global_position.distance_to(_lock_target.global_position)
		distance = maxf(distance, span * _lock_padding + float(_zoom_distances[0]) * 0.5)
	var yaw := deg_to_rad(yaw_degrees)
	var pitch := deg_to_rad(clampf(pitch_degrees, _pitch_min, _pitch_max))
	var offset := Vector3(
		distance * cos(pitch) * sin(yaw),
		distance * sin(pitch),
		distance * cos(pitch) * cos(yaw)
	)
	global_position = _focus + offset
	look_at(_focus, Vector3.UP)


func _poll_rotate_input(delta: float) -> void:
	if test_cam_rotate_vector is Vector2:
		apply_cam_rotate_vector(test_cam_rotate_vector as Vector2, delta)
	if test_disable_input:
		return
	# Keyboard / D-pad rotate via InputMap only (no is_physical_key_pressed).
	var key_dir := 0.0
	if InputMap.has_action(&"cam_rotate_left") and Input.is_action_pressed(&"cam_rotate_left"):
		key_dir -= 1.0
	if InputMap.has_action(&"cam_rotate_right") and Input.is_action_pressed(&"cam_rotate_right"):
		key_dir += 1.0
	if key_dir != 0.0:
		add_yaw_degrees(key_dir * _rotate_deg_per_sec * delta)
	if InputMap.has_action(&"cam_reset_north") and Input.is_action_just_pressed(&"cam_reset_north"):
		reset_north()
	_poll_zoom_and_hold_reset(delta)


func _poll_zoom_and_hold_reset(delta: float) -> void:
	# cam_zoom_in: wheel up / D-pad ↑
	if InputMap.has_action(&"cam_zoom_in") and Input.is_action_just_pressed(&"cam_zoom_in"):
		cycle_zoom(-1)
	# cam_zoom_out: wheel down / D-pad ↓ — tap zooms out; hold D-pad ↓ resets north.
	if not InputMap.has_action(&"cam_zoom_out"):
		return
	if Input.is_action_just_pressed(&"cam_zoom_out"):
		_zoom_out_holding = true
		_zoom_out_hold_sec = 0.0
		_zoom_out_hold_reset_done = false
	if _zoom_out_holding and Input.is_action_pressed(&"cam_zoom_out"):
		_zoom_out_hold_sec += delta
		if _zoom_out_hold_sec >= RESET_HOLD_SEC and not _zoom_out_hold_reset_done:
			reset_north()
			_zoom_out_hold_reset_done = true
	if _zoom_out_holding and Input.is_action_just_released(&"cam_zoom_out"):
		if not _zoom_out_hold_reset_done:
			cycle_zoom(1)
		_zoom_out_holding = false
		_zoom_out_hold_sec = 0.0
		_zoom_out_hold_reset_done = false


func _find_lock_candidate() -> Node3D:
	if _target == null:
		return null
	var best: Node3D = null
	var best_dist := _lock_max_dist
	var nodes: Array = get_tree().get_nodes_in_group(lock_candidates_group)
	for node in nodes:
		if not (node is Node3D):
			continue
		var n3: Node3D = node as Node3D
		if n3 == _target or not is_instance_valid(n3):
			continue
		var dist: float = _target.global_position.distance_to(n3.global_position)
		if dist < best_dist:
			best_dist = dist
			best = n3
	return best


func _update_occlusion_fade(delta: float) -> void:
	var hit_meshes: Dictionary = {}
	if _target != null:
		var space := get_world_3d().direct_space_state
		if space != null:
			var from: Vector3 = global_position
			var to: Vector3 = _target.global_position + Vector3(0.0, _focus_height, 0.0)
			var query := PhysicsRayQueryParameters3D.create(from, to)
			query.collision_mask = PhysicsLayersScript.WORLD
			query.exclude = []
			if _target is CollisionObject3D:
				query.exclude = [(_target as CollisionObject3D).get_rid()]
			var remaining := 4
			var exclude: Array[RID] = query.exclude
			while remaining > 0:
				query.exclude = exclude
				var hit: Dictionary = space.intersect_ray(query)
				if hit.is_empty():
					break
				var collider: Variant = hit.get("collider")
				if collider is CollisionObject3D:
					exclude.append((collider as CollisionObject3D).get_rid())
					if not (collider as Node).is_in_group(&"no_camera_fade"):
						_collect_fade_meshes(collider as Node, hit_meshes)
				remaining -= 1
	# Approach targets.
	for mesh in hit_meshes.keys():
		_ensure_fade_entry(mesh as MeshInstance3D)
		var entry: Dictionary = _faded[mesh]
		entry["target"] = _fade_alpha
		_faded[mesh] = entry
	for mesh in _faded.keys():
		if not hit_meshes.has(mesh):
			var entry2: Dictionary = _faded[mesh]
			entry2["target"] = float(entry2.get("base_alpha", 1.0))
			_faded[mesh] = entry2
	var to_clear: Array = []
	for mesh in _faded.keys():
		if not is_instance_valid(mesh):
			to_clear.append(mesh)
			continue
		var entry3: Dictionary = _faded[mesh]
		var cur: float = float(entry3.get("current", 1.0))
		var tgt: float = float(entry3.get("target", 1.0))
		cur = lerpf(cur, tgt, 1.0 - exp(-_fade_lerp * delta))
		entry3["current"] = cur
		_faded[mesh] = entry3
		_apply_mesh_alpha(mesh as MeshInstance3D, cur)
		var base_a: float = float(entry3.get("base_alpha", 1.0))
		if not hit_meshes.has(mesh) and absf(cur - base_a) < 0.01:
			_restore_fade_entry(mesh as MeshInstance3D, entry3)
			to_clear.append(mesh)
	for mesh2 in to_clear:
		_faded.erase(mesh2)


## LEAD WP-2.3.1: collider subtree only — no parent.get_children() sibling sweep.
func _collect_fade_meshes(node: Node, into: Dictionary) -> void:
	if node is MeshInstance3D:
		into[node] = true
	for child in node.get_children():
		_collect_fade_meshes(child, into)


func _ensure_fade_entry(mesh: MeshInstance3D) -> void:
	if _faded.has(mesh):
		return
	var original_override: Material = mesh.material_override
	var surface_count := _mesh_surface_count(mesh)
	var original_surfaces: Array = []
	var working_surfaces: Array = []
	var base_alpha := 1.0
	for i in surface_count:
		original_surfaces.append(mesh.get_surface_override_material(i))
		var src: Material = mesh.get_active_material(i)
		if src == null:
			src = StandardMaterial3D.new()
		var working: Material = src
		if src is StandardMaterial3D:
			if not (src as StandardMaterial3D).resource_local_to_scene:
				working = src.duplicate()
			base_alpha = minf(base_alpha, (working as StandardMaterial3D).albedo_color.a)
		working_surfaces.append(working)
		mesh.set_surface_override_material(i, working)
	# Clear mesh-wide override so per-surface working mats drive all surfaces.
	mesh.material_override = null
	_faded[mesh] = {
		"original_override": original_override,
		"original_surfaces": original_surfaces,
		"working_surfaces": working_surfaces,
		"base_alpha": base_alpha,
		"current": base_alpha,
		"target": base_alpha,
	}


func _restore_fade_entry(mesh: MeshInstance3D, entry: Dictionary) -> void:
	if not is_instance_valid(mesh):
		return
	var original_surfaces: Array = entry.get("original_surfaces", []) as Array
	for i in original_surfaces.size():
		mesh.set_surface_override_material(i, original_surfaces[i] as Material)
	mesh.material_override = entry.get("original_override") as Material


func _mesh_surface_count(mesh: MeshInstance3D) -> int:
	if mesh.mesh != null:
		return maxi(1, mesh.mesh.get_surface_count())
	return 1


func _apply_mesh_alpha(mesh: MeshInstance3D, alpha: float) -> void:
	var entry: Dictionary = _faded.get(mesh, {})
	var working: Array = entry.get("working_surfaces", []) as Array
	if working.is_empty():
		var fallback := mesh.material_override
		if fallback == null:
			fallback = mesh.get_active_material(0)
		if fallback != null:
			working = [fallback]
	for mat in working:
		if not (mat is StandardMaterial3D):
			continue
		var std := mat as StandardMaterial3D
		std.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
		var c := std.albedo_color
		c.a = alpha
		std.albedo_color = c


func _wrap_degrees(value: float) -> float:
	var wrapped := fmod(value, 360.0)
	if wrapped < 0.0:
		wrapped += 360.0
	return wrapped
