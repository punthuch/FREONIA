## C-04: the player's Potential (ศักยภาพ) sheet. Level and EXP bar, points left, the eight attributes
## with + / − to plan a spend, and a before -> after preview of the derived stats (docs/02). Nothing
## changes until Confirm, which spends the whole plan at once (PlayerGrowth.allocate_many) and updates
## the player's maxima. Retrain (ฝึกตนใหม่) refunds allocated points. Opens with the `skills` action (K)
## while the dev skill-tree preview flag is off (the dev panel keeps K when it is on).
class_name AttributePanel
extends CanvasLayer

const Rules = preload("res://core/attributes/attribute_rules.gd")
const DerivedStats = preload("res://core/attributes/derived_stats.gd")
const STATS := [["max_hp", "HUD_HP"], ["max_mp", "UI_STAT_MP"], ["max_stamina", "HUD_STA"],
		["armor", "UI_STAT_ARMOR"], ["poise", "UI_STAT_POISE"], ["accuracy_rating", "UI_STAT_ACCURACY"]]

var binder: GrowthBinder
var _plan := {}                 # attribute id -> points planned
var _panel: PanelContainer
var _level_label: Label
var _exp_bar: ProgressBar
var _points_label: Label
var _value_labels := {}         # id -> Label
var _plus := {}                 # id -> Button
var _minus := {}                # id -> Button
var _stat_labels := {}          # stat id -> Label
var _confirm: Button


func _ready() -> void:
	layer = 30
	_build()
	_panel.hide()


func bind(b: GrowthBinder) -> void:
	binder = b
	if b != null and b.growth != null and not b.growth.changed.is_connected(_refresh):
		b.growth.changed.connect(_refresh)
	_refresh()


func is_open() -> bool:
	return _panel != null and _panel.visible


func open() -> void:
	_plan.clear()
	_panel.show()
	_refresh()
	if _confirm != null:
		_confirm.grab_focus()


func close() -> void:
	_plan.clear()
	_panel.hide()


func _unhandled_input(event: InputEvent) -> void:
	if not InputMap.has_action(&"skills") or not event.is_action_pressed(&"skills"):
		return
	if FeatureFlags.enabled(&"skill_tree_preview"):
		return
	if is_open():
		close()
	else:
		open()
	get_viewport().set_input_as_handled()


## Planned (not yet spent) points per attribute.
func pending() -> Dictionary:
	return _plan.duplicate()


## Points that would be left after the plan; -1 when there is nothing bound.
func preview_points() -> int:
	var probe := _probe()
	return probe.remaining() if probe != null else -1


## Adds one planned point. False when it would break the budget or the cap.
func add_point(id: String) -> bool:
	var probe := _probe()
	if probe == null or not probe.allocate(id):
		return false
	_plan[id] = int(_plan.get(id, 0)) + 1
	_refresh()
	return true


func remove_point(id: String) -> bool:
	if int(_plan.get(id, 0)) <= 0:
		return false
	_plan[id] = int(_plan[id]) - 1
	if _plan[id] == 0:
		_plan.erase(id)
	_refresh()
	return true


## Derived stats now and with the plan: {"before": {...}, "after": {...}}.
func preview_stats() -> Dictionary:
	if not _bound():
		return {}
	return {"before": DerivedStats.calculate(binder.growth.attrs.snapshot()), "after": DerivedStats.calculate(_planned_snapshot(_probe()))}


## The player's effective attributes (equipment and other modifiers included) plus the plan.
func _planned_snapshot(probe: RefCounted) -> Dictionary:
	var attrs: RefCounted = binder.growth.attrs
	var snap: Dictionary = attrs.snapshot()
	if probe != null:
		for id in Rules.IDS:
			snap[id] = int(snap[id]) + probe.permanent(id) - attrs.permanent(id)
	return snap


## Spends the plan. False (and nothing spent) when the plan no longer fits.
func confirm() -> bool:
	if not _bound() or _plan.is_empty():
		return false
	if not binder.growth.allocate_many(_plan):
		return false
	_plan.clear()
	binder.refresh_actor()
	_refresh()
	return true


func reset_plan() -> void:
	_plan.clear()
	_refresh()


func retrain() -> void:
	if not _bound():
		return
	_plan.clear()
	binder.growth.retrain()
	binder.refresh_actor()
	_refresh()


func _bound() -> bool:
	return binder != null and binder.growth != null and binder.growth.attrs != null


## A copy of the player's attributes with the plan applied (null when unbound or the plan is stale).
func _probe() -> RefCounted:
	if not _bound():
		return null
	var attrs: RefCounted = binder.growth.attrs
	var probe: RefCounted = attrs.get_script().new()
	if not probe.load_data(attrs.save_data()):
		return null
	for id in _plan:
		for _i in int(_plan[id]):
			if not probe.allocate(id):
				return null
	return probe


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Sheet"
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(620, 0)
	_panel.position = Vector2(-310, -250)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.08, 0.06, 0.94)
	style.border_color = Color("#c9a24a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	_panel.add_child(root)
	var title := Label.new()
	title.text = tr("UI_ATTR_TITLE")
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#ffcf5a"))
	root.add_child(title)
	_level_label = Label.new()
	root.add_child(_level_label)
	_exp_bar = ProgressBar.new()
	_exp_bar.custom_minimum_size = Vector2(0, 14)
	_exp_bar.show_percentage = false
	root.add_child(_exp_bar)
	_points_label = Label.new()
	root.add_child(_points_label)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	root.add_child(cols)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	cols.add_child(grid)
	for id in Rules.IDS:
		var name_l := Label.new()
		name_l.text = tr("ATTR_" + id)
		name_l.custom_minimum_size = Vector2(150, 0)
		grid.add_child(name_l)
		var minus := Button.new()
		minus.text = "−"
		minus.custom_minimum_size = Vector2(32, 0)
		minus.pressed.connect(remove_point.bind(id))
		grid.add_child(minus)
		_minus[id] = minus
		var val := Label.new()
		val.custom_minimum_size = Vector2(70, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(val)
		_value_labels[id] = val
		var plus := Button.new()
		plus.text = "+"
		plus.custom_minimum_size = Vector2(32, 0)
		plus.pressed.connect(func() -> void: add_point(id))
		grid.add_child(plus)
		_plus[id] = plus
	var stats := VBoxContainer.new()
	cols.add_child(stats)
	for row in STATS:
		var l := Label.new()
		stats.add_child(l)
		_stat_labels[row[0]] = l
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	root.add_child(buttons)
	_confirm = _btn(buttons, "UI_ATTR_CONFIRM", func() -> void: confirm())
	_btn(buttons, "UI_ATTR_RESET", reset_plan)
	_btn(buttons, "UI_ATTR_RETRAIN", retrain)
	_btn(buttons, "UI_ATTR_CLOSE", close)


func _btn(box: Container, key: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = tr(key)
	b.pressed.connect(cb)
	box.add_child(b)
	return b


func _refresh() -> void:
	if _panel == null or not _bound():
		return
	var g := binder.growth
	_level_label.text = tr("UI_ATTR_LEVEL") % [g.level(), g.exp_points(), g.exp_to_next()]
	_exp_bar.max_value = maxf(1.0, float(g.exp_to_next()))
	_exp_bar.value = float(g.exp_points())
	var probe := _probe()
	if probe == null:          # the plan went stale (e.g. points spent elsewhere): drop it
		_plan.clear()
		probe = _probe()
	_points_label.text = tr("UI_ATTR_POINTS") % probe.remaining()
	for id in Rules.IDS:
		var add := int(_plan.get(id, 0))
		_value_labels[id].text = str(g.attrs.permanent(id)) + ("  +%d" % add if add > 0 else "")
		_minus[id].disabled = add <= 0
		var trial: RefCounted = probe.get_script().new()
		trial.load_data(probe.save_data())
		_plus[id].disabled = not trial.allocate(id)
	var before: Dictionary = DerivedStats.calculate(g.attrs.snapshot())
	var after: Dictionary = DerivedStats.calculate(_planned_snapshot(probe))
	for row in STATS:
		var a: int = int(before[row[0]])
		var b: int = int(after[row[0]])
		_stat_labels[row[0]].text = "%s  %d" % [tr(row[1]), a] + ("  →  %d" % b if b != a else "")
	_confirm.disabled = _plan.is_empty()
