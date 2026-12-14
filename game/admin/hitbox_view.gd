## Admin sandbox only: draws every Area3D box/sphere/capsule shape in the scene. Red = an attack hitbox
## while it is monitoring (active frames), blue = a hurtbox that can be hit, grey = off.
class_name HitboxView
extends Node

var enabled := false:
	set(on):
		enabled = on
		_sync()
var _views := {}   # CollisionShape3D -> MeshInstance3D


func _process(_delta: float) -> void:
	if enabled:
		_sync()


func _sync() -> void:
	var root := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for shape in root.find_children("*", "CollisionShape3D", true, false):
		var area := shape.get_parent() as Area3D
		if area == null:
			continue
		var view: MeshInstance3D = _views.get(shape)
		if view == null or not is_instance_valid(view):
			view = _make(shape)
			if view == null:
				continue
			_views[shape] = view
		view.visible = enabled and not shape.disabled
		if shape.shape is BoxShape3D and view.mesh is BoxMesh:
			(view.mesh as BoxMesh).size = (shape.shape as BoxShape3D).size
		var mat := view.material_override as StandardMaterial3D
		if area.monitoring and area.monitorable == false:
			mat.albedo_color = Color(1, 0.15, 0.1, 0.45)
		elif area.monitoring:
			mat.albedo_color = Color(1, 0.5, 0.1, 0.4)
		elif area.monitorable:
			mat.albedo_color = Color(0.2, 0.5, 1, 0.3)
		else:
			mat.albedo_color = Color(0.6, 0.6, 0.6, 0.15)
	for s in _views.keys():
		if not is_instance_valid(s):
			_views.erase(s)


func _make(shape: CollisionShape3D) -> MeshInstance3D:
	var mesh: Mesh
	if shape.shape is BoxShape3D:
		var b := BoxMesh.new()
		b.size = (shape.shape as BoxShape3D).size
		mesh = b
	elif shape.shape is SphereShape3D:
		var s := SphereMesh.new()
		s.radius = (shape.shape as SphereShape3D).radius
		s.height = s.radius * 2.0
		mesh = s
	elif shape.shape is CapsuleShape3D:
		var c := CapsuleMesh.new()
		c.radius = (shape.shape as CapsuleShape3D).radius
		c.height = (shape.shape as CapsuleShape3D).height
		mesh = c
	else:
		return null
	var m := MeshInstance3D.new()
	m.name = "HitboxView"
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.add_child(m)
	return m
