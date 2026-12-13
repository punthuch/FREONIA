## WP-A.1 placeholder asset generator.
## Builds every placeholder from Godot primitive meshes + flat colour materials,
## then saves each as .tscn (for scenes) and .glb (for Blender / art pass).
## Nothing here is downloaded or copied from another game: shapes and colours are code.
##
## Run from the project root:
##   godot --headless --path . --script res://assets/models/placeholders/build_placeholders.gd
extends SceneTree

const OUT_DIR := "res://assets/models/placeholders"

## Main palette (also listed in assets/README.md). Change here, then re-run.
const PALETTE := {
	"skin": Color("e0a878"),
	"hair": Color("2b1d16"),
	"shorts_blue": Color("2f5fb3"),
	"shorts_trim": Color("f2e6c8"),
	"prajiad_red": Color("c0392b"),
	"prajiad_gold": Color("e8b84a"),
	"wrap_white": Color("efe9dc"),
	"straw": Color("d9b45a"),
	"straw_dark": Color("a8843a"),
	"wood": Color("8a5a35"),
	"wood_dark": Color("5c3a22"),
	"rope": Color("c9a66b"),
	"dirt": Color("b07a4f"),
	"dirt_dark": Color("8c5d3a"),
	"cloth_red": Color("b8322a"),
	"eye": Color("1a1a1a"),
}

## Low-poly settings shared by every round primitive.
const RADIAL := 8
const RINGS := 4

var _materials := {}


func _initialize() -> void:
	var failures := 0
	for builder in [_build_warrior, _build_training_dummy, _build_arena_dirt_yard]:
		var root: Node3D = builder.call()
		if not _save(root):
			failures += 1
		root.free()
	print("Placeholders built, failures: %d" % failures)
	quit(1 if failures else 0)


# --- helpers -----------------------------------------------------------------

func _mat(key: String) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.resource_name = "mat_" + key
	m.albedo_color = PALETTE[key]
	m.roughness = 0.9
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	_materials[key] = m
	return m


func _part(parent: Node3D, part_name: String, mesh: PrimitiveMesh, color_key: String, pos: Vector3, rot_deg := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	mesh.material = _mat(color_key)
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _group(parent: Node3D, group_name: String, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = group_name
	n.position = pos
	parent.add_child(n)
	return n


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _cyl(top_r: float, bottom_r: float, height: float, radial := RADIAL) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = radial
	m.rings = 1
	return m


func _sphere(radius: float, height := -1.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0 if height < 0.0 else height
	m.radial_segments = RADIAL
	m.rings = RINGS
	return m


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = RADIAL
	m.rings = 2
	return m


func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		_set_owner_recursive(child, owner_node)


func _save(root: Node3D) -> bool:
	_set_owner_recursive(root, root)
	var base := OUT_DIR.path_join(root.name.to_snake_case())
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, base + ".tscn")
	if err != OK:
		push_error("Saving %s.tscn failed: %s" % [base, error_string(err)])
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	err = doc.append_from_scene(root, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(base + ".glb"))
	if err != OK:
		push_error("Saving %s.glb failed: %s" % [base, error_string(err)])
		return false
	print("Saved ", base, ".tscn + .glb")
	return true


# --- warrior -----------------------------------------------------------------
# Chibi Muay warrior, ~1.75 m tall, head ~0.72 m => ~2.4 heads.
# Pivot: feet centre on the ground (y = 0). Faces -Z (Godot forward).

func _build_warrior() -> Node3D:
	var root := Node3D.new()
	root.name = "PlaceholderWarrior"
	root.set_meta("wp", "WP-A.1")
	root.set_meta("height_m", 1.75)

	# Legs + feet (bare, toon skin) and white ankle wraps.
	for side in [-1.0, 1.0]:
		var tag := "L" if side < 0.0 else "R"
		var leg := _group(root, "Leg" + tag, Vector3(0.13 * side, 0.0, 0.0))
		_part(leg, "Foot", _box(Vector3(0.14, 0.07, 0.22)), "skin", Vector3(0, 0.035, -0.03))
		_part(leg, "AnkleWrap", _cyl(0.075, 0.08, 0.06), "wrap_white", Vector3(0, 0.1, 0))
		_part(leg, "Shin", _cyl(0.075, 0.065, 0.28), "skin", Vector3(0, 0.25, 0))

	# Muay shorts: wide, short, with a contrasting waistband and side stripes.
	var hips := _group(root, "Hips", Vector3(0, 0.5, 0))
	_part(hips, "Shorts", _cyl(0.24, 0.3, 0.26, 10), "shorts_blue", Vector3.ZERO)
	_part(hips, "Waistband", _cyl(0.245, 0.245, 0.06, 10), "shorts_trim", Vector3(0, 0.15, 0))
	for side in [-1.0, 1.0]:
		_part(hips, "SideStripe" + ("L" if side < 0.0 else "R"), _box(Vector3(0.02, 0.24, 0.1)), "shorts_trim", Vector3(0.275 * side, -0.01, 0), Vector3(0, 0, 12.0 * side))

	# Torso.
	var torso := _group(root, "Torso", Vector3(0, 0.84, 0))
	_part(torso, "Chest", _capsule(0.22, 0.52), "skin", Vector3.ZERO, Vector3.ZERO, Vector3(1.05, 1.0, 0.8))

	# Arms in a loose guard; prajiad tied on each upper arm.
	for side in [-1.0, 1.0]:
		var tag := "L" if side < 0.0 else "R"
		var arm := _group(torso, "Arm" + tag, Vector3(0.28 * side, 0.14, 0))
		_part(arm, "UpperArm", _capsule(0.065, 0.3), "skin", Vector3(0.03 * side, -0.12, 0), Vector3(0, 0, 15.0 * side))
		_part(arm, "Prajiad", _cyl(0.078, 0.078, 0.06), "prajiad_red", Vector3(0.05 * side, -0.07, 0), Vector3(0, 0, 15.0 * side))
		_part(arm, "PrajiadTrim", _cyl(0.08, 0.08, 0.015), "prajiad_gold", Vector3(0.05 * side, -0.07, 0), Vector3(0, 0, 15.0 * side))
		_part(arm, "PrajiadTail", _box(Vector3(0.03, 0.12, 0.012)), "prajiad_red", Vector3(0.12 * side, -0.12, 0.02), Vector3(0, 0, 25.0 * side))
		_part(arm, "Forearm", _capsule(0.06, 0.24), "skin", Vector3(0.06 * side, -0.24, -0.12), Vector3(-70, 0, 0))
		_part(arm, "HandWrap", _sphere(0.085), "wrap_white", Vector3(0.06 * side, -0.2, -0.27))

	# Big chibi head with short hair and simple eyes.
	var head := _group(root, "Head", Vector3(0, 1.36, 0))
	_part(head, "Neck", _cyl(0.07, 0.08, 0.1), "skin", Vector3(0, -0.33, 0))
	_part(head, "Skull", _sphere(0.36), "skin", Vector3.ZERO)
	_part(head, "Hair", _sphere(0.38, 0.56), "hair", Vector3(0, 0.1, 0.03))
	for side in [-1.0, 1.0]:
		_part(head, "Eye" + ("L" if side < 0.0 else "R"), _box(Vector3(0.06, 0.1, 0.02)), "eye", Vector3(0.12 * side, -0.02, -0.325))
		_part(head, "Ear" + ("L" if side < 0.0 else "R"), _sphere(0.06), "skin", Vector3(0.35 * side, -0.02, 0))
	return root


# --- training dummy ----------------------------------------------------------
# Straw-and-wood muay training dummy, ~1.7 m. Pivot: base centre on the ground.

func _build_training_dummy() -> Node3D:
	var root := Node3D.new()
	root.name = "PlaceholderTrainingDummy"
	root.set_meta("wp", "WP-A.1")
	root.set_meta("height_m", 1.7)

	var base := _group(root, "Base")
	_part(base, "FootBeamX", _box(Vector3(0.8, 0.1, 0.14)), "wood_dark", Vector3(0, 0.05, 0))
	_part(base, "FootBeamZ", _box(Vector3(0.14, 0.1, 0.8)), "wood_dark", Vector3(0, 0.05, 0))
	_part(base, "Post", _cyl(0.06, 0.07, 1.45, 6), "wood", Vector3(0, 0.75, 0))

	var body := _group(root, "Body", Vector3(0, 1.0, 0))
	_part(body, "StrawTorso", _cyl(0.24, 0.27, 0.7), "straw", Vector3.ZERO)
	for i in 3:
		_part(body, "RopeBand%d" % i, _cyl(0.255 + 0.01 * i, 0.255 + 0.01 * i, 0.04), "rope", Vector3(0, 0.25 - 0.25 * i, 0))
	_part(body, "StrawSkirt", _cyl(0.27, 0.32, 0.12), "straw_dark", Vector3(0, -0.4, 0))
	_part(body, "ArmBeam", _box(Vector3(0.95, 0.08, 0.08)), "wood", Vector3(0, 0.22, 0))
	for side in [-1.0, 1.0]:
		_part(body, "ArmStraw" + ("L" if side < 0.0 else "R"), _cyl(0.07, 0.07, 0.18), "straw", Vector3(0.43 * side, 0.22, 0), Vector3(0, 0, 90))

	var head := _group(root, "Head", Vector3(0, 1.52, 0))
	_part(head, "StrawHead", _sphere(0.19), "straw", Vector3.ZERO)
	_part(head, "HeadTie", _cyl(0.06, 0.08, 0.08), "rope", Vector3(0, 0.18, 0))
	_part(head, "ClothBand", _cyl(0.195, 0.195, 0.05), "cloth_red", Vector3(0, 0.03, 0))
	return root


# --- arena -------------------------------------------------------------------
# Packed-dirt training yard, 12 x 12 m, wooden post on each corner with cloth
# wraps and three rope lines per side. Pivot: floor centre, walk surface y = 0.
# Floor and posts carry static collision on layer 1 ("world"); ropes are visual only.

const ARENA_HALF := 6.0
const POST_HEIGHT := 1.6

func _build_arena_dirt_yard() -> Node3D:
	var root := Node3D.new()
	root.name = "PlaceholderArenaDirtYard"
	root.set_meta("wp", "WP-A.1")
	root.set_meta("size_m", Vector2(12, 12))

	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	root.add_child(floor_body)
	_part(floor_body, "Dirt", _box(Vector3(12, 0.2, 12)), "dirt", Vector3(0, -0.1, 0))
	_part(floor_body, "DirtRim", _box(Vector3(12.6, 0.15, 12.6)), "dirt_dark", Vector3(0, -0.15, 0))
	var floor_shape := CollisionShape3D.new()
	floor_shape.name = "FloorShape"
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(12, 0.2, 12)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(floor_shape)

	var corners := [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	var post_shape_res := CylinderShape3D.new()
	post_shape_res.radius = 0.12
	post_shape_res.height = POST_HEIGHT
	for i in corners.size():
		var c: Vector3 = corners[i] * ARENA_HALF
		var post := StaticBody3D.new()
		post.name = "CornerPost%d" % i
		post.collision_layer = 1
		post.collision_mask = 0
		post.position = c
		root.add_child(post)
		_part(post, "Post", _cyl(0.1, 0.12, POST_HEIGHT, 6), "wood", Vector3(0, POST_HEIGHT * 0.5, 0))
		_part(post, "Cap", _cyl(0.02, 0.13, 0.14, 6), "wood_dark", Vector3(0, POST_HEIGHT + 0.07, 0))
		_part(post, "ClothWrap", _cyl(0.125, 0.125, 0.18, 6), "cloth_red", Vector3(0, POST_HEIGHT - 0.25, 0))
		_part(post, "ClothWrapGold", _cyl(0.127, 0.127, 0.04, 6), "prajiad_gold", Vector3(0, POST_HEIGHT - 0.36, 0))
		var shape := CollisionShape3D.new()
		shape.name = "PostShape"
		shape.shape = post_shape_res
		shape.position = Vector3(0, POST_HEIGHT * 0.5, 0)
		post.add_child(shape)

	# Ropes between neighbouring corners (visual only).
	var ropes := _group(root, "Ropes")
	for i in corners.size():
		var a: Vector3 = corners[i] * ARENA_HALF
		var b: Vector3 = corners[(i + 1) % corners.size()] * ARENA_HALF
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		var along_x := absf(b.x - a.x) > 0.01
		for h in [0.5, 0.9, 1.3]:
			var rope_rot := Vector3(0, 0, 90) if along_x else Vector3(90, 0, 0)
			_part(ropes, "Rope%d_%d" % [i, int(h * 10)], _cyl(0.025, 0.025, length, 6), "rope", mid + Vector3(0, h, 0), rope_rot)
	return root
