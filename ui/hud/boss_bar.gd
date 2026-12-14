## WP-V.3: boss HUD. Thai name from the boss's label_key, an HP bar with a tick at each phase threshold,
## one pip per chain (lit while it stands, struck when broken), and the freed banner.
class_name BossBar
extends CanvasLayer

var boss: Node
var title: Label
var bar: ProgressBar
var pips: HBoxContainer
var banner: Label
var _ticks: Control


func bind(target: Node) -> void:
	boss = target
	layer = 40
	var box := VBoxContainer.new()
	box.name = "Box"
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.custom_minimum_size = Vector2(640, 0)
	box.position = Vector2(-320, 16)
	add_child(box)
	title = Label.new()
	title.name = "Title"
	title.text = tr(boss.label_key())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	bar = ProgressBar.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(640, 18)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.78, 0.16, 0.12)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.08, 0.06, 0.06, 0.8)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	bar.max_value = maxi(1, boss.max_hp)
	bar.value = boss.hp()
	box.add_child(bar)
	_ticks = Control.new()
	_ticks.name = "Ticks"
	_ticks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_ticks)
	for t in boss.phase_thresholds():
		var mark := ColorRect.new()
		mark.name = "Tick"
		mark.color = Color(1, 1, 1, 0.85)
		mark.size = Vector2(2, 18)
		mark.position = Vector2(640.0 * float(t) - 1.0, 0)
		_ticks.add_child(mark)
	pips = HBoxContainer.new()
	pips.name = "Chains"
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 18)
	box.add_child(pips)
	for c in boss.chains:
		var pip := Label.new()
		pip.name = String(c.chain_id)
		pip.text = "⛓ " + tr(c.label_key)
		pips.add_child(pip)
	banner = Label.new()
	banner.name = "Banner"
	banner.set_anchors_preset(Control.PRESET_CENTER)
	banner.custom_minimum_size = Vector2(900, 0)
	banner.position = Vector2(-450, -40)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.autowrap_mode = TextServer.AUTOWRAP_WORD
	banner.add_theme_font_size_override("font_size", 30)
	banner.add_theme_color_override("font_color", Color(1, 0.86, 0.45))
	banner.hide()
	add_child(banner)
	refresh()


func _process(_delta: float) -> void:
	if boss != null and is_instance_valid(boss):
		refresh()


func refresh() -> void:
	bar.max_value = maxi(1, boss.max_hp)
	bar.value = boss.hp()
	for c in boss.chains:
		var pip := pips.get_node_or_null(String(c.chain_id)) as Label
		if pip == null:
			continue
		pip.modulate = Color(0.5, 0.5, 0.5, 0.6) if c.is_broken else (Color(0.85, 0.6, 1.0) if c.active else Color(1, 1, 1, 0.9))
		pip.text = ("✓ " if c.is_broken else "⛓ ") + tr(c.label_key)


func show_banner(key: String, seconds: float) -> void:
	banner.text = tr(key)
	banner.show()
	banner.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(seconds)
	t.tween_property(banner, "modulate:a", 0.0, 0.8)
