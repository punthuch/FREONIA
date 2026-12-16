## Bake NavigationRegion3D from WORLD static colliders (WP-2.12 LEAD a–d re-PR).
## Uses NavigationServer3D.parse_source_geometry_data + PARSED_GEOMETRY_STATIC_COLLIDERS.
## Agent radius/height/cell sizes from data/defs/movement/nav.json.
class_name ArenaNavBake
extends RefCounted

const NAV_PATH := "res://data/defs/movement/nav.json"


static func ensure_region(arena: Node3D, _floor_body: Node3D = null) -> NavigationRegion3D:
	var region := arena.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	if region == null:
		region = NavigationRegion3D.new()
		region.name = "NavigationRegion3D"
		arena.add_child(region)
	var cfg: Dictionary = _load_nav_cfg()
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = float(cfg.get("agent_radius", 0.5))
	nav_mesh.agent_height = float(cfg.get("agent_height", 2.0))
	nav_mesh.agent_max_climb = float(cfg.get("agent_max_climb", 0.5))
	nav_mesh.agent_max_slope = float(cfg.get("agent_max_slope", 45.0))
	nav_mesh.cell_size = float(cfg.get("cell_size", 0.25))
	nav_mesh.cell_height = float(cfg.get("cell_height", 0.25))
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = PhysicsLayers.WORLD
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, arena)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	region.navigation_mesh = nav_mesh
	return region


static func _load_nav_cfg() -> Dictionary:
	if not FileAccess.file_exists(NAV_PATH):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(NAV_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data as Dictionary
