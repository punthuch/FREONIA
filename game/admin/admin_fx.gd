## Admin sandbox only: placeholder test effects so the owner can see when and where each effect fires.
## These are NOT final art: hit sparks, parry flash, element bursts and reactions (colours by element),
## status markers (coloured ring + name over the target for the status duration), screen shake and
## hit-stop. Nothing here changes rules; statuses shown are visual markers, the core is not touched.
class_name AdminFx
extends Node3D

const ELEMENT_COLORS := {&"neutral": Color(1, 0.95, 0.8), &"fire": Color(1, 0.45, 0.1), &"water": Color(0.2, 0.55, 1),
	&"earth": Color(0.6, 0.42, 0.2), &"wind": Color(0.55, 1, 0.7), &"divine": Color(1, 0.95, 0.5), &"occult": Color(0.6, 0.25, 0.85)}
const STATUS_COLORS := {&"burn": Color(1, 0.4, 0.1), &"bleed": Color(0.8, 0.05, 0.1), &"poison": Color(0.4, 0.85, 0.2),
	&"curse": Color(0.55, 0.2, 0.7), &"fear": Color(0.4, 0.3, 0.6), &"root": Color(0.45, 0.3, 0.15), &"seal": Color(0.3, 0.6, 0.9),
	&"slow": Color(0.5, 0.7, 1), &"stagger": Color(1, 0.85, 0.3), &"stun": Color(1, 1, 0.4), &"weaken": Color(0.6, 0.6, 0.6),
	&"armor_break": Color(0.75, 0.75, 0.8)}

var camera: Camera3D
var hit_stop: Node
var fired: Array = []          # [kind, id] log, newest last (tests and the on-screen log)
var _shake_left := 0.0
var _shake_strength := 0.0


## Burst of small particles at a point.
func spark(pos: Vector3, color: Color = Color(1, 0.9, 0.5), amount: int = 24, size: float = 0.06) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.material = mat
	p.mesh = mesh
	add_child(p)
	p.global_position = pos
	p.emitting = true
	_free_later(p, 1.0)
	fired.append([&"spark", &""])
	return p


## Expanding ring on the ground (parry, status, reactions).
func ring(pos: Vector3, color: Color, radius: float = 1.0, seconds: float = 0.35) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	m.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	m.material_override = mat
	add_child(m)
	m.global_position = pos + Vector3(0, 0.05, 0)
	m.scale = Vector3.ONE * 0.2
	var t := create_tween()
	t.tween_property(m, "scale", Vector3(radius, 0.2, radius), seconds)
	t.parallel().tween_property(mat, "albedo_color:a", 0.0, seconds)
	t.tween_callback(m.queue_free)
	return m


func hit(pos: Vector3, element: StringName = &"neutral", critical := false) -> void:
	spark(pos, ELEMENT_COLORS.get(element, ELEMENT_COLORS.neutral), 40 if critical else 24)
	shake(0.12 if critical else 0.06, 0.18)
	fired.append([&"hit", element])


func parry(pos: Vector3) -> void:
	spark(pos, Color(0.7, 0.9, 1), 32, 0.05)
	ring(pos, Color(0.6, 0.85, 1, 0.9), 1.4, 0.25)
	shake(0.1, 0.15)
	fired.append([&"parry", &""])


func element(pos: Vector3, id: StringName) -> void:
	var c: Color = ELEMENT_COLORS.get(id, ELEMENT_COLORS.neutral)
	spark(pos, c, 36, 0.08)
	ring(pos, Color(c, 0.85), 1.2, 0.4)
	fired.append([&"element", id])


## A reaction row (reaction@1): both element colours, a bigger ring, then its status marker on the target.
func reaction(target: Node3D, row: Dictionary) -> void:
	var pos := target.global_position + Vector3(0, 1.0, 0)
	for e in row.get("elements", []):
		spark(pos, ELEMENT_COLORS.get(StringName(e), ELEMENT_COLORS.neutral), 30, 0.08)
	var first: Color = ELEMENT_COLORS.get(StringName(row.elements[0]), ELEMENT_COLORS.neutral)
	ring(target.global_position, Color(first, 0.9), 2.0, 0.5)
	shake(0.15, 0.25)
	fired.append([&"reaction", StringName(row.id)])
	if row.get("status") is Dictionary:
		status(target, StringName(row.status.id), float(row.status.get("sec", 3.0)))


## Marker for a status on a target: a pulsing ring and its name above the head for `seconds`.
func status(target: Node3D, id: StringName, seconds: float = 3.0) -> Node3D:
	var marker := Node3D.new()
	marker.name = "Status_" + String(id)
	target.add_child(marker)
	var c: Color = STATUS_COLORS.get(id, Color.WHITE)
	var label := Label3D.new()
	label.text = tr("STATUS_" + String(id).to_upper())
	label.modulate = c
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.outline_size = 8
	label.position = Vector3(0, 2.3, 0)
	marker.add_child(label)
	var r := ring(target.global_position, Color(c, 0.7), 0.9, seconds)
	r.reparent(marker)
	_free_later(marker, seconds)
	fired.append([&"status", id])
	return marker


func shake(strength: float, seconds: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_left = maxf(_shake_left, seconds)
	fired.append([&"shake", &""])


func freeze(seconds: float = -1.0) -> void:
	if hit_stop != null and hit_stop.has_method("trigger"):
		hit_stop.call("trigger", seconds)
	fired.append([&"hit_stop", &""])


func _process(delta: float) -> void:
	if camera == null:
		return
	if _shake_left > 0.0:
		_shake_left -= delta
		var k := _shake_strength * clampf(_shake_left / 0.2, 0.0, 1.0)
		camera.h_offset = randf_range(-k, k)
		camera.v_offset = randf_range(-k, k)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		_shake_strength = 0.0


func _free_later(n: Node, seconds: float) -> void:
	get_tree().create_timer(seconds, false).timeout.connect(func() -> void:
		if is_instance_valid(n):
			n.queue_free())
