## WP-A.1: placeholder assets load, are self-contained, sit on their pivot and match the documented sizes.
extends SceneTree

const DIR := "res://assets/models/placeholders/"

## name -> [min height m, max height m, max footprint m]
const SPECS := {
	"placeholder_warrior": [1.6, 1.85, 1.0],
	"placeholder_training_dummy": [1.6, 1.8, 1.2],
	"placeholder_arena_dirt_yard": [1.6, 1.9, 12.8],
}

var failures: int = 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)


func _local_transform(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n := node
	while n != root and n != null:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _collect(node: Node, out: Array[Node]) -> void:
	for child in node.get_children():
		out.append(child)
		_collect(child, out)


func _bounds(root: Node3D) -> AABB:
	var nodes: Array[Node] = []
	_collect(root, nodes)
	var box := AABB()
	var first := true
	for n in nodes:
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var b: AABB = _local_transform(n, root) * (n as MeshInstance3D).mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
	return box


func _initialize() -> void:
	for asset_name: String in SPECS:
		var path: String = DIR + asset_name + ".tscn"
		check(ResourceLoader.exists(path), asset_name + " tscn exists")
		var text := FileAccess.get_file_as_string(path)
		check(not text.contains("ext_resource"), asset_name + " is self-contained (no external files)")
		var scene := load(path) as PackedScene
		check(scene != null, asset_name + " loads")
		if scene == null:
			continue
		var root := scene.instantiate() as Node3D
		check(root != null, asset_name + " root is Node3D")
		if root == null:
			continue
		check(root.get_meta("wp", "") == "WP-A.1", asset_name + " tagged WP-A.1")

		var nodes: Array[Node] = []
		_collect(root, nodes)
		var meshes := 0
		for n in nodes:
			if n is MeshInstance3D:
				meshes += 1
				var mi := n as MeshInstance3D
				check(mi.mesh is PrimitiveMesh, "%s/%s is a primitive mesh" % [asset_name, n.name])
				check(mi.mesh != null and mi.mesh.surface_get_material(0) is StandardMaterial3D, "%s/%s has a colour material" % [asset_name, n.name])
		check(meshes >= 8, asset_name + " has parts")

		var spec: Array = SPECS[asset_name]
		var box := _bounds(root)
		var top := box.position.y + box.size.y
		check(top >= spec[0] and top <= spec[1], "%s height %.2f in [%.2f, %.2f]" % [asset_name, top, spec[0], spec[1]])
		check(maxf(box.size.x, box.size.z) <= spec[2], "%s footprint %.2f <= %.2f" % [asset_name, maxf(box.size.x, box.size.z), spec[2]])
		var center := box.get_center()
		check(absf(center.x) < 0.1 and absf(center.z) < 0.1, asset_name + " pivot centred on X/Z")
		if asset_name == "placeholder_arena_dirt_yard":
			check(box.position.y < -0.1, "arena floor slab sits below y=0")
			var bodies := 0
			for n in nodes:
				if n is StaticBody3D:
					bodies += 1
					check((n as StaticBody3D).collision_layer == 1, "%s on world layer" % n.name)
			check(bodies == 5, "arena has floor + 4 post bodies, got %d" % bodies)
		else:
			check(absf(box.position.y) < 0.01, "%s pivot at feet (min y %.3f)" % [asset_name, box.position.y])
		root.free()

		var glb := DIR + asset_name + ".glb"
		check(FileAccess.file_exists(glb), asset_name + " glb exists")

	print("Placeholder asset checks, failures: %d" % failures)
	quit(1 if failures else 0)
