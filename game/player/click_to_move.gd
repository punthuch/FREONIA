## WP-2.12: click-to-move (NavigationAgent3D) + click-target auto-attack (core AutoAttack).
## WASD / dodge cancel path. No core/ edits. RO camera RMB is WP-2.3.
class_name ClickToMove
extends Node

const AutoAttackScript := preload("res://core/actions/auto_attack.gd")
const ComboResolverScript := preload("res://core/combo/combo_resolver.gd")

signal path_started(destination: Vector3)
signal path_cancelled(reason: StringName)
signal auto_engaged(target_id: StringName)
signal auto_stopped(reason: StringName)
## Emitted when ComboResolver completes a combo (id + result_skill from combo@1).
signal combo_finished(combo_id: StringName, result_skill: StringName)

@export var agent_path: NodePath = NodePath("../NavigationAgent3D")
@export var stop_distance: float = 0.4
@export var auto_attack_range: float = 1.6

## Test seams.
var test_disable_input: bool = false
var test_time: Variant = null

var _host: CharacterBody3D
var _agent: NavigationAgent3D
var _auto: RefCounted
var _combo: RefCounted
var _click_active: bool = false
var _hold_follow: bool = false
var _ground_target: Vector3 = Vector3.ZERO
var _attack_target: Node3D
var _attack_target_id: StringName = &""
var _action_id: StringName = &"muay_punch_jab"
var _clock: float = 0.0


func setup(host: CharacterBody3D, action_id: StringName = &"muay_punch_jab") -> bool:
	_host = host
	_action_id = action_id
	_agent = get_node_or_null(agent_path) as NavigationAgent3D
	if _agent == null and host != null:
		_agent = host.get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	if _agent == null:
		_agent = NavigationAgent3D.new()
		_agent.name = "NavigationAgent3D"
		if host != null:
			host.add_child(_agent)
	_agent.path_desired_distance = stop_distance
	_agent.target_desired_distance = stop_distance
	_agent.avoidance_enabled = false
	return _ensure_auto_attack()


func _physics_process(delta: float) -> void:
	if _host == null:
		return
	_clock += delta
	if _click_active:
		_align_path_height()
	if not test_disable_input:
		_poll_click_primary()
	_update_attack_chase()
	_tick_auto_attack()


## The baked navmesh surface sits at a different height than the host's origin, and the agent
## measures waypoint distance in 3D. Offset the path to the host's height so waypoints count
## as reached on XZ distance alone (otherwise the host circles a waypoint it can never reach).
func _align_path_height() -> void:
	if _agent == null or not _host.is_inside_tree():
		return
	var map: RID = _agent.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return
	var surface: Vector3 = NavigationServer3D.map_get_closest_point(map, _host.global_position)
	_agent.path_height_offset = surface.y - _host.global_position.y


func is_navigating() -> bool:
	return _click_active and _agent != null and not _agent.is_navigation_finished()


func has_click_move() -> bool:
	return _click_active


func is_auto_attacking() -> bool:
	return _auto != null and bool(_auto.call("active"))


func get_ground_target() -> Vector3:
	return _ground_target


func get_attack_target() -> Node3D:
	return _attack_target


## Locomotion wish toward click/attack goal (XZ). Empty if idle or in auto-attack range.
## LEAD: always follow NavigationAgent3D path while a path exists — no straight-line
## fallback (dot>0.25 / direct goal removed). Steer remaining path points on XZ.
func get_nav_wish() -> Vector3:
	if not _click_active or _host == null:
		return Vector3.ZERO
	if _attack_target != null and _in_auto_range():
		return Vector3.ZERO
	var goal := _ground_target
	if _attack_target != null and is_instance_valid(_attack_target):
		goal = _attack_target.global_position
	var to_goal: Vector3 = goal - _host.global_position
	to_goal.y = 0.0
	var goal_dist := to_goal.length()
	var stop_at := stop_distance
	if _attack_target != null:
		stop_at = maxf(0.05, auto_attack_range - 0.15)
	if goal_dist <= stop_at:
		return Vector3.ZERO
	if _agent != null and not _agent.is_navigation_finished():
		# Follow remaining nav path on XZ. next_path_position often shares XZ with the host
		# when navmesh Y differs; skip near points and never jump to final (skips detours).
		var near_next: float = maxf(stop_distance, _agent.path_desired_distance)
		var path: PackedVector3Array = _agent.get_current_navigation_path()
		var idx: int = clampi(_agent.get_current_navigation_path_index(), 0, path.size())
		for i in range(idx, path.size()):
			var to_pt: Vector3 = _xz_to(path[i])
			if to_pt.length() > near_next:
				return to_pt.normalized()
		var to_final: Vector3 = _xz_to(_agent.get_final_position())
		if to_final.length() > near_next:
			return to_final.normalized()
	return Vector3.ZERO


func _xz_to(world_point: Vector3) -> Vector3:
	var d: Vector3 = world_point - _host.global_position
	d.y = 0.0
	return d


func set_ground_destination(world_point: Vector3, hold_follow: bool = false) -> void:
	_clear_attack_target(false)
	_ground_target = world_point
	_hold_follow = hold_follow
	_click_active = true
	if _agent != null:
		_agent.target_position = world_point
	path_started.emit(world_point)


func set_attack_destination(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	_hold_follow = false
	_attack_target = target
	_attack_target_id = _resolve_actor_id(target)
	_click_active = true
	_ground_target = target.global_position
	if _agent != null:
		_agent.target_position = _ground_target
	path_started.emit(_ground_target)
	# Engage AutoAttack only once in range — core treats out_of_range as a hard stop.
	if _in_auto_range():
		_engage_auto_if_needed()


func cancel_path(reason: StringName = &"player_command") -> void:
	if not _click_active and not is_auto_attacking():
		return
	_click_active = false
	_hold_follow = false
	_clear_attack_target(true)
	if _agent != null and _host != null:
		_agent.target_position = _host.global_position
	path_cancelled.emit(reason)


## Manual family press: push combo when the action actually starts (LEAD PR #18).
## If auto-attack is engaged, ends auto and continues the same combo chain.
var manual_family_notify_count: int = 0
var _defs: DefRegistry


func notify_manual_family(family: StringName) -> StringName:
	manual_family_notify_count += 1
	var combo_id: StringName = &""
	if _auto != null and bool(_auto.call("active")):
		combo_id = _auto.call("command_family", family, _now()) as StringName
	elif _combo != null:
		combo_id = _combo.call("push", family, _now()) as StringName
	_emit_combo_if_any(combo_id)
	return combo_id


func _poll_click_primary() -> void:
	if not InputMap.has_action(&"click_primary"):
		return
	if Input.is_action_just_pressed(&"click_primary"):
		_handle_click(true)
	elif Input.is_action_pressed(&"click_primary") and _hold_follow and _attack_target == null:
		var point: Variant = _ray_ground_point()
		if point is Vector3:
			set_ground_destination(point as Vector3, true)
	elif Input.is_action_just_released(&"click_primary"):
		_hold_follow = false


func _handle_click(_pressed: bool) -> void:
	var enemy: Node3D = _ray_enemy()
	if enemy != null:
		set_attack_destination(enemy)
		return
	var point: Variant = _ray_ground_point()
	if point is Vector3:
		set_ground_destination(point as Vector3, true)


func _update_attack_chase() -> void:
	if _attack_target == null or not is_instance_valid(_attack_target):
		if _attack_target != null:
			_clear_attack_target(true)
		return
	_ground_target = _attack_target.global_position
	if _agent != null:
		_agent.target_position = _ground_target
	if _in_auto_range():
		_engage_auto_if_needed()
		# Park near target; AutoAttack drives punches.
		if _agent != null and _host != null:
			_agent.target_position = _host.global_position


func _engage_auto_if_needed() -> void:
	if _auto == null or _attack_target_id == &"":
		return
	if bool(_auto.call("active")):
		return
	_auto.call("engage", _attack_target_id)
	auto_engaged.emit(_attack_target_id)


func _tick_auto_attack() -> void:
	if _auto == null:
		return
	# Chase without ticking AutoAttack until in range (OOR would cancel engagement).
	# Out-of-range after engage: keep chase + keep auto engaged; do not feed OOR to core AutoAttack.
	if not _in_auto_range():
		return
	if not bool(_auto.call("active")):
		_engage_auto_if_needed()
	if not bool(_auto.call("active")):
		return
	var combo_id: StringName = _auto.call("update", _now(), _target_alive(), true) as StringName
	_emit_combo_if_any(combo_id)


func _emit_combo_if_any(combo_id: StringName) -> void:
	if combo_id == &"":
		return
	var result_skill: StringName = _result_skill_for_combo(combo_id)
	combo_finished.emit(combo_id, result_skill)


func _result_skill_for_combo(combo_id: StringName) -> StringName:
	if _defs == null or not _defs.combos.has(combo_id):
		return &""
	var row: Variant = _defs.combos[combo_id]
	if typeof(row) != TYPE_DICTIONARY:
		return &""
	return StringName(str((row as Dictionary).get("result_skill", "")))


func _in_auto_range() -> bool:
	if _host == null or _attack_target == null or not is_instance_valid(_attack_target):
		return false
	var a := _host.global_position
	var b := _attack_target.global_position
	a.y = 0.0
	b.y = 0.0
	return a.distance_to(b) <= auto_attack_range


func _target_alive() -> bool:
	if _attack_target == null or not is_instance_valid(_attack_target):
		return false
	var actor := _attack_target.get_node_or_null("CombatActor") as CombatActor
	if actor == null:
		return true
	if actor.resources == null:
		return true
	return int(actor.resources.current(&"hp")) > 0


func _clear_attack_target(cancel_auto: bool) -> void:
	_attack_target = null
	_attack_target_id = &""
	if cancel_auto and _auto != null and bool(_auto.call("active")):
		_auto.call("cancel")


func _ensure_auto_attack() -> bool:
	if _host == null:
		return false
	var actor := _host.get_node_or_null("CombatActor") as CombatActor
	if actor == null:
		return false
	actor.ensure_action_systems()
	if actor.action_machine == null:
		return false
	_defs = DefRegistry.new()
	if not _defs.load_defs():
		push_error("ClickToMove: DefRegistry.load_defs failed")
		return false
	_combo = ComboResolverScript.new(_defs)
	_auto = AutoAttackScript.new()
	if not bool(_auto.call("setup", actor.action_machine, _combo, _action_id)):
		push_error("ClickToMove: AutoAttack.setup failed")
		return false
	if _auto.has_signal("stopped") and not _auto.is_connected("stopped", _on_auto_stopped):
		_auto.connect("stopped", _on_auto_stopped)
	return true


func _on_auto_stopped(reason: StringName) -> void:
	auto_stopped.emit(reason)
	if reason != &"player_command":
		_attack_target = null
		_attack_target_id = &""
		_click_active = false


func _ray_enemy() -> Node3D:
	var hit: Dictionary = _raycast_mouse()
	if hit.is_empty():
		return null
	var collider: Variant = hit.get("collider")
	if not (collider is Node):
		return null
	var node: Node = collider as Node
	# Hurtbox Area3D under enemy, or the enemy root itself.
	var n: Node = node
	while n != null:
		if n is Node3D and (n as Node3D).is_in_group(&"lock_on_target"):
			return n as Node3D
		n = n.get_parent()
	return null


func _ray_ground_point() -> Variant:
	var hit: Dictionary = _raycast_mouse()
	if hit.is_empty():
		return null
	var collider: Variant = hit.get("collider")
	if collider is Node and (collider as Node).is_in_group(&"lock_on_target"):
		return null
	# Prefer floor / world bodies; also accept any WORLD hit position.
	if hit.has("position"):
		return hit["position"] as Vector3
	return null


## Test/public seam: ground hit under a screen point (excludes host; no PLAYER_HURTBOX).
func probe_ground_at_screen(screen: Vector2) -> Variant:
	var hit: Dictionary = _raycast_at_screen(screen)
	if hit.is_empty() or not hit.has("position"):
		return null
	var collider: Variant = hit.get("collider")
	if collider is Node and (collider as Node).is_in_group(&"lock_on_target"):
		return null
	return hit["position"] as Vector3


func _raycast_mouse() -> Dictionary:
	if _host == null:
		return {}
	var viewport := _host.get_viewport()
	if viewport == null:
		return {}
	return _raycast_at_screen(viewport.get_mouse_position())


func _raycast_at_screen(screen: Vector2) -> Dictionary:
	if _host == null:
		return {}
	var cam := _resolve_camera()
	if cam == null:
		return {}
	var from: Vector3 = cam.project_ray_origin(screen)
	var dir: Vector3 = cam.project_ray_normal(screen)
	var space := _host.get_world_3d().direct_space_state
	if space == null:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 200.0)
	# WORLD + enemy hurtboxes only (LEAD: drop PLAYER_HURTBOX; exclude host RIDs).
	query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.ENEMY_HURTBOX
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var exclude: Array[RID] = []
	exclude.append(_host.get_rid())
	var host_hurt := _host.get_node_or_null("Hurtbox") as CollisionObject3D
	if host_hurt != null:
		exclude.append(host_hurt.get_rid())
	query.exclude = exclude
	return space.intersect_ray(query)


func _resolve_camera() -> Camera3D:
	if _host != null and _host.has_method("_resolve_camera"):
		return _host.call("_resolve_camera") as Camera3D
	var viewport := get_viewport()
	if viewport == null:
		return null
	return viewport.get_camera_3d()


func _resolve_actor_id(target: Node) -> StringName:
	var actor := target.get_node_or_null("CombatActor") as CombatActor
	if actor != null:
		return actor.actor_id
	return StringName(target.name)


func _now() -> float:
	if test_time != null:
		return float(test_time)
	return _clock
