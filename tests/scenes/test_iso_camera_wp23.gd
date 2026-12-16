## Headless WP-2.3: iso camera data, follow lerp, yaw/zoom/reset, lock-on framing, occlusion fade.
extends SceneTree

const CAMERA_DEF := "res://data/defs/camera/iso.json"
const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")
const CameraScript := preload("res://game/camera/iso_test_camera.gd")

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _async_main()


func _async_main() -> void:
	_check_camera_data()
	await _check_arena_camera_apis()
	await _check_follow_lerp()
	await _check_occlusion_fade()
	if _failed:
		print("WP-2.3 iso camera tests FAILED")
		quit(1)
		return
	print("WP-2.3 iso camera tests passed")
	quit(0)


func _check_camera_data() -> void:
	if not FileAccess.file_exists(CAMERA_DEF):
		_fail("missing %s" % CAMERA_DEF)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMERA_DEF))
	if typeof(data) != TYPE_DICTIONARY:
		_fail("camera JSON invalid")
		return
	var d: Dictionary = data
	if str(d.get("schema", "")) != "camera_iso@1":
		_fail("schema must be camera_iso@1")
	var pitch := float(d.get("pitch_degrees", 0.0))
	if pitch < 40.0 or pitch > 60.0:
		_fail("pitch_degrees %.1f out of 40–60" % pitch)
	var fov := float(d.get("fov_degrees", 0.0))
	if absf(fov - 30.0) > 0.01:
		_fail("fov_degrees expected ~30 got %.1f" % fov)
	var zooms: Variant = d.get("zoom_distances", [])
	if not (zooms is Array) or (zooms as Array).size() != 3:
		_fail("zoom_distances must have exactly 3 levels")


func _check_arena_camera_apis() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await process_frame

	var cam: Camera3D = arena.get_node("IsoTestCamera") as Camera3D
	var player: Node3D = arena.get_node("Player") as Node3D
	var dummy: Node3D = arena.get_node("TrainingDummy") as Node3D
	if cam == null or player == null or dummy == null:
		_fail("arena missing camera/player/dummy")
		arena.queue_free()
		await process_frame
		return

	cam.set("test_disable_input", true)
	if absf(cam.fov - 30.0) > 0.05:
		_fail("camera fov %.2f expected ~30" % cam.fov)
	var pitch := float(cam.get("pitch_degrees"))
	if pitch < 40.0 or pitch > 60.0:
		_fail("runtime pitch %.1f out of range" % pitch)
	if int(cam.call("get_zoom_level_count")) != 3:
		_fail("expected 3 zoom levels")

	var yaw0 := float(cam.get("yaw_degrees"))
	cam.call("add_yaw_degrees", 30.0)
	# Let yaw lerp catch up.
	for _i in 45:
		await process_frame
	var yaw1 := float(cam.get("yaw_degrees"))
	if yaw1 <= yaw0 + 10.0:
		_fail("yaw did not increase after add_yaw_degrees (%.1f → %.1f)" % [yaw0, yaw1])

	cam.call("reset_north")
	for _j in 45:
		await process_frame
	var yaw_n := float(cam.get("yaw_degrees"))
	var north := 45.0
	if FileAccess.file_exists(CAMERA_DEF):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMERA_DEF))
		if typeof(raw) == TYPE_DICTIONARY:
			north = float((raw as Dictionary).get("north_yaw_degrees", 45.0))
	if absf(yaw_n - north) > 1.0:
		_fail("reset_north yaw %.1f expected ~%.1f" % [yaw_n, north])

	cam.call("set_zoom_index", 0)
	for _k in 40:
		await process_frame
	var near_dist := float(cam.get("follow_distance"))
	cam.call("set_zoom_index", 2)
	for _m in 40:
		await process_frame
	var far_dist := float(cam.get("follow_distance"))
	if far_dist <= near_dist + 1.0:
		_fail("far zoom %.1f should exceed near %.1f" % [far_dist, near_dist])
	cam.call("cycle_zoom", -1)
	if int(cam.call("get_zoom_index")) != 1:
		_fail("cycle_zoom did not land on mid index")

	# Stick rotate API
	cam.call("apply_cam_rotate_vector", Vector2(1.0, 0.0), 0.5)
	var yaw_before_stick := float(cam.get("yaw_degrees"))
	for _n in 30:
		await process_frame
	# desired yaw changed; lerp may still be catching — check desired via another add path
	cam.call("set_yaw_degrees", yaw_before_stick)
	cam.call("apply_cam_rotate_vector", Vector2(1.0, 0.0), 1.0)
	for _p in 45:
		await process_frame
	var yaw_stick := float(cam.get("yaw_degrees"))
	if absf(yaw_stick - yaw_before_stick) < 5.0:
		_fail("stick cam rotate did not change yaw (%.1f → %.1f)" % [yaw_before_stick, yaw_stick])

	# LEAD: Input.action_press must drive yaw/zoom (no physical-key bypass).
	await _check_action_press_yaw_zoom(cam)

	# Lock-on framing: focus should move toward midpoint.
	cam.call("set_yaw_degrees", north)
	cam.call("set_zoom_index", 1)
	for _q in 40:
		await process_frame
	var focus_free: Vector3 = cam.call("get_focus_position")
	if not dummy.is_in_group(&"lock_on_target"):
		_fail("TrainingDummy missing lock_on_target group")
	cam.call("toggle_lock_on")
	if not bool(cam.call("is_locked_on")):
		_fail("toggle_lock_on failed to lock")
	for _r in 50:
		await process_frame
	var focus_locked: Vector3 = cam.call("get_focus_position")
	var mid: Vector3 = (player.global_position + dummy.global_position) * 0.5
	mid.y = focus_locked.y
	if focus_locked.distance_to(mid) > focus_free.distance_to(mid):
		# locked focus should be closer to midpoint than free player-only focus
		if focus_locked.distance_to(mid) > 1.5:
			_fail("lock-on focus %.2f from mid (expected closer framing)" % focus_locked.distance_to(mid))
	cam.call("toggle_lock_on")
	if bool(cam.call("is_locked_on")):
		_fail("second toggle_lock_on should clear lock")

	# Arena routes lock_on combat_request
	var router: Node = arena.get_node_or_null("InputRouter")
	if router != null and router.has_method("route_action"):
		router.call("route_action", &"lock_on")
		await process_frame
		if not bool(cam.call("is_locked_on")):
			_fail("arena InputRouter lock_on did not toggle camera lock")
		router.call("route_action", &"lock_on")
		await process_frame

	arena.queue_free()
	await process_frame


func _check_follow_lerp() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var player := Node3D.new()
	player.name = "Player"
	player.position = Vector3.ZERO
	world.add_child(player)
	var cam: Camera3D = CameraScript.new() as Camera3D
	cam.name = "Cam"
	cam.set("test_disable_input", true)
	cam.set("target_path", NodePath("../Player"))
	world.add_child(cam)
	await process_frame
	for _i in 30:
		await process_frame
	var focus0: Vector3 = cam.call("get_focus_position")
	player.position = Vector3(8.0, 0.0, 0.0)
	await process_frame
	var focus1: Vector3 = cam.call("get_focus_position")
	for _j in 60:
		await process_frame
	var focus2: Vector3 = cam.call("get_focus_position")
	# Immediate frame should not fully catch; later should approach.
	if focus1.distance_to(focus0) > 7.5:
		_fail("follow should lerp (jumped too far in one frame)")
	if focus2.x < 6.0:
		_fail("follow lerp did not approach player x=8 (focus.x=%.2f)" % focus2.x)
	world.queue_free()
	await process_frame


func _check_occlusion_fade() -> void:
	# WP-2.3.1: subtree-only collect, ALPHA_HASH, restore original override, all surfaces.
	var world := Node3D.new()
	root.add_child(world)
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0.0, 0.9, 0.0)
	world.add_child(player)

	var pillar := StaticBody3D.new()
	pillar.name = "Pillar"
	pillar.collision_layer = 1
	pillar.position = Vector3(2.0, 1.0, 2.0)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.5, 3.0, 1.5)
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.6, 0.6, 1.0)
	mesh.material_override = mat
	pillar.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = box.size
	shape.shape = box_shape
	pillar.add_child(shape)
	world.add_child(pillar)

	# Sibling MeshInstance outside collider subtree must NOT fade (LEAD: no parent sweep).
	var sibling_holder := Node3D.new()
	sibling_holder.name = "SiblingHolder"
	world.add_child(sibling_holder)
	var sibling_mesh := MeshInstance3D.new()
	sibling_mesh.mesh = box.duplicate()
	var sibling_mat := StandardMaterial3D.new()
	sibling_mat.albedo_color = Color(1.0, 0.0, 0.0, 1.0)
	sibling_mesh.material_override = sibling_mat
	sibling_holder.add_child(sibling_mesh)

	var cam: Camera3D = CameraScript.new() as Camera3D
	cam.set("test_disable_input", true)
	cam.set("target_path", NodePath("../Player"))
	cam.set("test_yaw_override", 45.0)
	world.add_child(cam)
	await process_frame
	cam.global_position = Vector3(6.0, 4.0, 6.0)
	cam.look_at(player.global_position + Vector3(0, 1, 0), Vector3.UP)
	cam.set("test_yaw_override", 45.0)
	cam.call("set_zoom_index", 1)
	for _place in 10:
		await physics_frame
	var from0: Vector3 = cam.global_position
	var to0: Vector3 = player.global_position + Vector3(0, 1, 0)
	pillar.global_position = from0.lerp(to0, 0.45)
	sibling_mesh.global_position = pillar.global_position + Vector3(0.0, 0.0, 3.0)
	for _i in 60:
		await physics_frame

	var faded_mat := mesh.get_active_material(0) as StandardMaterial3D
	var alpha := 1.0
	if faded_mat != null:
		alpha = faded_mat.albedo_color.a
	if alpha > 0.5:
		_fail("occlusion fade alpha stayed high (%.2f)" % alpha)
	if faded_mat == null or faded_mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
		_fail("occlusion fade must use TRANSPARENCY_ALPHA_HASH")
	if sibling_mat.albedo_color.a < 0.99:
		_fail("sibling outside collider subtree was faded (a=%.2f)" % sibling_mat.albedo_color.a)

	# Clear occlusion: move pillar off the ray and wait for restore.
	pillar.global_position = Vector3(20.0, 1.0, 20.0)
	for _j in 90:
		await physics_frame
	if mesh.material_override != mat:
		_fail("fade end did not restore original material_override")
	var restored := mesh.get_active_material(0) as StandardMaterial3D
	if restored == null or restored.albedo_color.a < 0.99:
		_fail("fade end did not restore opaque alpha")

	world.queue_free()
	await process_frame


func _check_action_press_yaw_zoom(cam: Camera3D) -> void:
	# Re-enable input path; drive via InputMap actions only.
	cam.set("test_disable_input", false)
	cam.set("test_yaw_override", null)
	_ensure_cam_actions()
	cam.call("set_yaw_degrees", 45.0)
	cam.call("set_zoom_index", 1)
	for _i in 20:
		await process_frame
	var yaw_before := float(cam.get("yaw_degrees"))
	Input.action_press(&"cam_rotate_right")
	for _j in 40:
		await process_frame
	Input.action_release(&"cam_rotate_right")
	for _k in 20:
		await process_frame
	var yaw_after := float(cam.get("yaw_degrees"))
	if yaw_after <= yaw_before + 5.0:
		_fail("Input.action_press cam_rotate_right did not increase yaw (%.1f → %.1f)" % [yaw_before, yaw_after])

	var zoom_before := int(cam.call("get_zoom_index"))
	Input.action_press(&"cam_zoom_out")
	await process_frame
	Input.action_release(&"cam_zoom_out")
	for _m in 30:
		await process_frame
	var zoom_after := int(cam.call("get_zoom_index"))
	if zoom_after != zoom_before + 1:
		_fail("Input.action_press cam_zoom_out did not zoom out (%d → %d)" % [zoom_before, zoom_after])
	cam.set("test_disable_input", true)


func _ensure_cam_actions() -> void:
	var catalog := preload("res://game/input/action_catalog.gd")
	catalog.ensure_project_actions()
	# Drop legacy IDs if present so LEAD split is authoritative.
	for legacy in [&"cam_rotate", &"cam_zoom"]:
		if InputMap.has_action(legacy):
			InputMap.erase_action(legacy)


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-2.3: " + msg)
	print("FAIL: ", msg)
