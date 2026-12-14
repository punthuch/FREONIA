## WP-V.9: the before/after look of one region. A full-screen post effect drains colour and cools the
## image while the region is rusted (rust = 1), and warms it to gold when freed (rust = 0); nodes in
## group "rust_only" show only while rusted, "freed_only" only once freed. A change while the scene
## runs plays as a fade over `seconds` (data); entering a scene shows the current state at once.
class_name RustLook
extends CanvasLayer

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float rust : hint_range(0.0, 1.0) = 1.0;
uniform float rust_saturation = 0.25;
uniform vec3 rust_tint = vec3(0.78, 0.8, 0.86);
uniform float freed_saturation = 1.15;
uniform vec3 freed_tint = vec3(1.06, 1.0, 0.86);
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	float sat = mix(freed_saturation, rust_saturation, rust);
	vec3 tint = mix(freed_tint, rust_tint, rust);
	COLOR = vec4(clamp(mix(vec3(grey), c, sat) * tint, 0.0, 1.0), 1.0);
}
"""

var region_id: StringName = &""
var rust := 1.0
var rect: ColorRect
var _mat: ShaderMaterial
var _tween: Tween


func setup(region: StringName) -> void:
	region_id = region


func _ready() -> void:
	layer = -1
	name = "RustLook"
	rect = ColorRect.new()
	rect.name = "Post"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	var ws := _world()
	var lk: Dictionary = ws.look if ws != null else {}
	_mat.set_shader_parameter("rust_saturation", float(lk.get("rust_saturation", 0.25)))
	_mat.set_shader_parameter("freed_saturation", float(lk.get("freed_saturation", 1.15)))
	_mat.set_shader_parameter("rust_tint", _v3(lk.get("rust_tint", [0.78, 0.8, 0.86])))
	_mat.set_shader_parameter("freed_tint", _v3(lk.get("freed_tint", [1.06, 1.0, 0.86])))
	rect.material = _mat
	add_child(rect)
	if ws != null:
		ws.region_changed.connect(_on_region_changed)
	set_rust(0.0 if ws != null and ws.is_freed(region_id) else 1.0)


func set_rust(value: float) -> void:
	rust = clampf(value, 0.0, 1.0)
	_mat.set_shader_parameter("rust", rust)
	var tree := get_tree()
	if tree == null:
		return
	for n in tree.get_nodes_in_group(&"rust_only"):
		if n is Node3D or n is CanvasItem:
			n.visible = rust > 0.5
	for n in tree.get_nodes_in_group(&"freed_only"):
		if n is Node3D or n is CanvasItem:
			n.visible = rust <= 0.5


func _on_region_changed(region: StringName, value: StringName) -> void:
	if region != region_id:
		return
	if _tween != null:
		_tween.kill()
	var ws := _world()
	var seconds := float(ws.look.get("seconds", 3.0)) if ws != null else 3.0
	_tween = create_tween()
	_tween.tween_method(set_rust, rust, 0.0 if value == &"freed" else 1.0, seconds)


func _world() -> Node:
	return get_node_or_null("/root/WorldState")


func _v3(v: Variant) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if v is Array and v.size() >= 3 else Vector3.ONE
