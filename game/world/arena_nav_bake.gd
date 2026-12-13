## Bake a flat NavigationRegion3D over the arena floor for WP-2.12 click-to-move.
## Uses collision/procedural faces (not RenderingServer meshes) for headless-safe bake.
class_name ArenaNavBake
extends RefCounted


static func ensure_region(arena: Node3D, floor_body: Node3D = null) -> NavigationRegion3D:
	var region := arena.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	if region == null:
		region = NavigationRegion3D.new()
		region.name = "NavigationRegion3D"
		arena.add_child(region)
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_climb = 0.5
	nav_mesh.agent_max_slope = 45.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	var half := 9.5
	var y := 0.0
	if floor_body != null:
		y = floor_body.global_position.y
	var source := NavigationMeshSourceGeometryData3D.new()
	# Procedural walkable quad (avoids GPU mesh parse warning).
	var faces := PackedVector3Array([
		Vector3(-half, y, -half), Vector3(half, y, -half), Vector3(half, y, half),
		Vector3(-half, y, -half), Vector3(half, y, half), Vector3(-half, y, half),
	])
	source.add_faces(faces, Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	region.navigation_mesh = nav_mesh
	return region
