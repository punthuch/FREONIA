## WP-V.10: shadow-puppet player (หนังใหญ่ style). Plays a cutscene@1 file: panels of black silhouettes
## swaying in front of a fire-lit cloth screen, with a Thai/English subtitle per panel (localization key).
## Hold Esc / Space / Enter (or the Skip button) to skip; at the end the showcase moves on.
## The cutscene comes from the current SceneFlow step's "cutscene" path, or from `cutscene_path`.
extends Control

signal finished(skipped: bool)

const SKIP_HOLD_SEC := 0.6

var cutscene_path := ""
var panels: Array = []
var index := -1
var subtitle: Label
var skip_button: Button
var stage: Node2D
var _left := 0.0
var _hold := 0.0
var _done := false
var _time := 0.0
var _figures: Array = []          # [node, base position, sway]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var flow := get_node_or_null("/root/SceneFlow")
	if cutscene_path == "" and flow != null:
		cutscene_path = String(flow.step(flow.current).get("cutscene", ""))
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(cutscene_path)) if FileAccess.file_exists(cutscene_path) else null
	if row is Dictionary and row.get("schema") == "cutscene@1" and row.get("panels") is Array:
		panels = row.panels
	var screen := ColorRect.new()
	screen.name = "Screen"
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float flicker = 0.0;
void fragment() {
	vec2 d = UV - vec2(0.5, 0.55);
	float glow = clamp(1.0 - length(d * vec2(1.2, 1.6)), 0.0, 1.0);
	vec3 cloth = mix(vec3(0.16, 0.06, 0.02), vec3(1.0, 0.72, 0.36), glow * (0.92 + flicker));
	COLOR = vec4(cloth, 1.0);
}
"""
	mat.shader = sh
	screen.material = mat
	add_child(screen)
	stage = Node2D.new()
	stage.name = "Stage"
	add_child(stage)
	subtitle = Label.new()
	subtitle.name = "Subtitle"
	subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle.custom_minimum_size = Vector2(1000, 0)
	subtitle.position = Vector2(-500, -110)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD
	subtitle.add_theme_font_size_override("font_size", 26)
	subtitle.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	subtitle.add_theme_constant_override("outline_size", 6)
	add_child(subtitle)
	skip_button = Button.new()
	skip_button.name = "Skip"
	skip_button.text = tr("CUT_SKIP")
	skip_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip_button.position = Vector2(-180, 20)
	skip_button.pressed.connect(skip)
	add_child(skip_button)
	_next_panel()


func _process(delta: float) -> void:
	if _done:
		return
	_time += delta
	var mat := (get_node("Screen") as ColorRect).material as ShaderMaterial
	mat.set_shader_parameter("flicker", 0.06 * sin(_time * 7.0) + 0.04 * sin(_time * 13.0))
	for f in _figures:
		(f[0] as Node2D).rotation_degrees = float(f[2]) * sin(_time * 1.3 + float(f[1].x) * 0.01)
	if Input.is_action_pressed(&"ui_cancel") or Input.is_action_pressed(&"ui_accept"):
		_hold += delta
		if _hold >= SKIP_HOLD_SEC:
			skip()
			return
	else:
		_hold = 0.0
	_left -= delta
	if _left <= 0.0:
		_next_panel()


func skip() -> void:
	_finish(true)


func _next_panel() -> void:
	index += 1
	if index >= panels.size():
		_finish(false)
		return
	var p: Dictionary = panels[index]
	_left = float(p.get("sec", 5.0))
	subtitle.text = tr(String(p.get("sub_key", "")))
	for c in stage.get_children():
		c.queue_free()
	_figures.clear()
	for f in p.get("figures", []):
		var node := _silhouette(String(f.get("shape", "person")))
		var at: Array = f.get("at", [640, 400])
		node.position = Vector2(float(at[0]), float(at[1]))
		node.scale = Vector2.ONE * float(f.get("scale", 1.0))
		stage.add_child(node)
		_figures.append([node, node.position, float(f.get("sway", 0.0))])
	stage.modulate.a = 0.0
	create_tween().tween_property(stage, "modulate:a", 1.0, 0.6)


func _finish(skipped: bool) -> void:
	if _done:
		return
	_done = true
	finished.emit(skipped)
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null and flow.current != &"":
		flow.next()


## Simple carved-leather silhouettes until Codex draws the puppets (V.7). Black, with punched holes.
func _silhouette(shape: String) -> Node2D:
	var root := Node2D.new()
	root.name = "Figure_" + shape
	var black := Color(0.04, 0.02, 0.01, 0.95)
	match shape:
		"person":
			_poly(root, [Vector2(-28, 0), Vector2(28, 0), Vector2(20, -120), Vector2(-20, -120)], black)
			_circle(root, Vector2(0, -150), 30, black)
			_poly(root, [Vector2(-20, -110), Vector2(-80, -40), Vector2(-70, -30), Vector2(-12, -90)], black)
			_poly(root, [Vector2(20, -110), Vector2(90, -150), Vector2(96, -138), Vector2(14, -88)], black)
			_poly(root, [Vector2(-6, -200), Vector2(6, -200), Vector2(0, -250)], black)
		"buffalo":
			_poly(root, [Vector2(-150, -40), Vector2(110, -50), Vector2(130, -110), Vector2(-130, -120)], black)
			_poly(root, [Vector2(110, -110), Vector2(190, -100), Vector2(200, -60), Vector2(120, -50)], black)
			_poly(root, [Vector2(160, -110), Vector2(230, -160), Vector2(210, -110)], black)
			_poly(root, [Vector2(150, -108), Vector2(110, -170), Vector2(135, -112)], black)
			for x in [-120, -70, 60, 100]:
				_poly(root, [Vector2(x - 10, -45), Vector2(x + 10, -45), Vector2(x + 8, 20), Vector2(x - 8, 20)], black)
		"chain", "chain_broken":
			var n := 7 if shape == "chain" else 3
			for i in n:
				var ring := _ring(root, Vector2(0, i * 34 - 100), 18, 7, black)
				if shape == "chain_broken":
					ring.rotation_degrees = 30.0 * i
					ring.position += Vector2(i * 22, 0)
	for i in 6:
		_circle(root, Vector2(randf_range(-20, 20), randf_range(-110, -20)), 3, Color(1, 0.75, 0.4, 0.5))
	return root


func _poly(parent: Node2D, pts: Array, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array(pts)
	p.color = color
	parent.add_child(p)
	return p


func _circle(parent: Node2D, at: Vector2, r: float, color: Color) -> Polygon2D:
	var pts := []
	for i in 20:
		pts.append(at + Vector2(r, 0).rotated(TAU * i / 20.0))
	return _poly(parent, pts, color)


func _ring(parent: Node2D, at: Vector2, r: float, w: float, color: Color) -> Line2D:
	var l := Line2D.new()
	l.width = w
	l.default_color = color
	for i in 21:
		l.add_point(at + Vector2(r, r * 1.4).rotated(0) * Vector2(cos(TAU * i / 20.0), sin(TAU * i / 20.0)))
	parent.add_child(l)
	return l
