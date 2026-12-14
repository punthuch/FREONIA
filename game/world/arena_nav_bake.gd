## Bake a NavigationRegion3D over the arena floor for WP-2.12 click-to-move.
## Uses procedural faces (not RenderingServer meshes) so the bake works headless.
## The walkable quad sits on the floor's top surface. Every StaticBody3D in the
## `nav_obstacle` group is carved out using its box collision footprint, so paths go
## around pillars and walls instead of into them. carve=false so the bake also keeps
## agent_radius of clearance from each obstacle.
class_name ArenaNavBake
extends RefCounted

const OBSTACLE_GROUP := &"nav_obstacle"
const AGENT_RADIUS := 0.5


static func ensure_region(arena: Node3D, floor_body: Node3D = null) -> NavigationRegion3D:
	var region := arena.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	if region == null:
		region = NavigationRegion3D.new()
		region.name = "NavigationRegion3D"
		arena.add_child(region)
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = AGENT_RADIUS
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_climb = 0.5
	nav_mesh.agent_max_slope = 45.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	var half := 9.5
	var y := _floor_top(floor_body)
	var source := NavigationMeshSourceGeometryData3D.new()
	var faces := PackedVector3Array([
		Vector3(-half, y, -half), Vector3(half, y, -half), Vector3(half, y, half),
		Vector3(-half, y, -half), Vector3(half, y, half), Vector3(-half, y, half),
	])
	source.add_faces(faces, Transform3D.IDENTITY)
	if arena.is_inside_tree():
		for node in arena.get_tree().get_nodes_in_group(OBSTACLE_GROUP):
			if node is Node3D and arena.is_ancestor_of(node):
				_add_obstacle(source, node as Node3D, y)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	region.navigation_mesh = nav_mesh
	return region


## Top of the floor's box collision, or the floor origin if it has none.
static func _floor_top(floor_body: Node3D) -> float:
	if floor_body == null:
		return 0.0
	for child in floor_body.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			var cs := child as CollisionShape3D
			return cs.global_position.y + (cs.shape as BoxShape3D).size.y * 0.5
	return floor_body.global_position.y


## Carves the XZ footprint of each box collision under `body` (rotation around Y respected).
static func _add_obstacle(source: NavigationMeshSourceGeometryData3D, body: Node3D, floor_y: float) -> void:
	for child in body.get_children():
		if not (child is CollisionShape3D) or not ((child as CollisionShape3D).shape is BoxShape3D):
			continue
		var cs := child as CollisionShape3D
		var size: Vector3 = (cs.shape as BoxShape3D).size
		var xf: Transform3D = cs.global_transform
		var hx := size.x * 0.5
		var hz := size.z * 0.5
		var outline := PackedVector3Array()
		for corner in [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]:
			var p: Vector3 = xf * corner
			outline.append(Vector3(p.x, floor_y, p.z))
		source.add_projected_obstruction(outline, floor_y - 0.5, size.y + 1.0, false)
