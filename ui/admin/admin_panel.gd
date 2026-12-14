## Admin test room panel (left side). F1 hides/shows it, F2 shows/hides the wardrobe (also I).
## Tabs: Combat (attacks, combos, dodge, guard, spawn, revive), Animation (clip, 8 directions, speed,
## frame step, loop), Cheats (god mode, stamina, mana, time scale, hitboxes, debug overlay, auto effects),
## Effects (hit, critical, parry, elements, reactions, statuses, shake, hit-stop). Calls AdminSandbox only.
class_name AdminPanel
extends PanelContainer

const SPEEDS := [0.1, 0.25, 0.5, 1.0, 2.0]
const ELEMENTS: Array[StringName] = [&"fire", &"water", &"earth", &"wind", &"divine", &"occult"]
const DIR_KEYS := ["ADMIN_DIR_N", "ADMIN_DIR_NW", "ADMIN_DIR_W", "ADMIN_DIR_SW", "ADMIN_DIR_S", "ADMIN_DIR_SE", "ADMIN_DIR_E", "ADMIN_DIR_NE"]

var sandbox: AdminSandbox
var tabs: TabContainer
var clip: StringName = &"idle"
var speed := 1.0
var loop := true
var status_label: Label


func _ready() -> void:
	position = Vector2(12, 60)
	var root := VBoxContainer.new()
	add_child(root)
	var title := Label.new()
	title.text = tr("ADMIN_TITLE")
	root.add_child(title)
	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(380, 470)
	tabs.focus_mode = Control.FOCUS_NONE
	root.add_child(tabs)
	_combat_tab()
	_anim_tab()
	_cheat_tab()
	_fx_tab()
	status_label = Label.new()
	status_label.name = "Status"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_label.custom_minimum_size = Vector2(380, 0)
	root.add_child(status_label)
	var hint := Label.new()
	hint.text = tr("ADMIN_HINT")
	root.add_child(hint)


func _tab(key: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = key
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	tabs.set_tab_title(tabs.get_tab_count() - 1, tr(key))
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box


func _heading(box: Container, key: String) -> void:
	var l := Label.new()
	l.text = tr(key)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	box.add_child(l)


func _grid(box: Container, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	box.add_child(g)
	return g


func _button(into: Container, text: String, on_press: Callable, node_name := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if node_name != "":
		b.name = node_name
	b.pressed.connect(on_press)
	into.add_child(b)
	return b


func _check(into: Container, key: String, on_toggle: Callable, node_name: String, pressed := false) -> CheckBox:
	var c := CheckBox.new()
	c.text = tr(key)
	c.name = node_name
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = pressed
	c.toggled.connect(on_toggle)
	into.add_child(c)
	return c


func say(text: String) -> void:
	if status_label != null:
		status_label.text = text


# --- Tabs -----------------------------------------------------------------------------------------

func _combat_tab() -> void:
	var box := _tab("ADMIN_TAB_COMBAT")
	_heading(box, "ADMIN_ATTACKS")
	var g := _grid(box, 2)
	for family in AdminSandbox.FAMILIES:
		_button(g, tr("ADMIN_" + String(family).to_upper()), func() -> void:
			say(tr("ADMIN_DONE") if sandbox.attack(family) else tr("ADMIN_BUSY")), "Attack_" + String(family))
	_heading(box, "ADMIN_COMBOS")
	var cg := _grid(box, 2)
	var ids: Array = sandbox.combos.keys() if sandbox != null else []
	ids.sort()
	for id in ids:
		var row: Dictionary = sandbox.combos[id]
		_button(cg, tr(row.label_key), func() -> void: _combo(id), "Combo_" + String(id))
	_heading(box, "ADMIN_MOVES")
	var mg := _grid(box, 2)
	_button(mg, tr("ADMIN_DODGE"), func() -> void: sandbox.dodge(), "Dodge")
	_check(mg, "ADMIN_GUARD", func(on: bool) -> void: sandbox.set_guard(on), "Guard")
	_button(mg, tr("ADMIN_SPAWN_SOLDIER"), func() -> void: sandbox.spawn_soldier(), "Spawn")
	_button(mg, tr("ADMIN_REVIVE"), func() -> void: sandbox.revive_all(), "Revive")
	_button(mg, tr("ADMIN_WARDROBE"), func() -> void: sandbox.toggle_wardrobe(), "Wardrobe")


func _combo(id: String) -> void:
	say(tr("ADMIN_COMBO_RUNNING"))
	var ok: bool = await sandbox.play_combo(id)
	say(tr("ADMIN_DONE") if ok else tr("ADMIN_BUSY"))


func _anim_tab() -> void:
	var box := _tab("ADMIN_TAB_ANIM")
	_heading(box, "ADMIN_CLIP")
	var g := _grid(box, 4)
	for c in AdminSandbox.CLIPS:
		_button(g, tr("ADMIN_CLIP_" + String(c).to_upper()), func() -> void: play_clip(c), "Clip_" + String(c))
	_heading(box, "ADMIN_DIRECTION")
	var d := _grid(box, 4)
	for i in 8:
		_button(d, tr(DIR_KEYS[i]), func() -> void: sandbox.face(i), "Dir_%d" % i)
	_button(box, tr("ADMIN_DIR_FREE"), func() -> void: sandbox.face(-1), "DirFree")
	_heading(box, "ADMIN_SPEED")
	var s := _grid(box, 5)
	for v in SPEEDS:
		_button(s, "x%s" % v, func() -> void: set_speed(v), "Speed_%s" % v)
	var step := _grid(box, 4)
	_button(step, tr("ADMIN_STEP_BACK"), func() -> void: say("%.3f s" % sandbox.preview_step(-1)), "StepBack")
	_button(step, tr("ADMIN_STEP_FWD"), func() -> void: say("%.3f s" % sandbox.preview_step(1)), "StepFwd")
	_check(step, "ADMIN_LOOP", func(on: bool) -> void: loop = on; play_clip(clip), "Loop", true)
	_button(step, tr("ADMIN_AUTO"), func() -> void: sandbox.end_preview(); say(tr("ADMIN_AUTO")), "Auto")


func play_clip(c: StringName) -> void:
	clip = c
	say(tr("ADMIN_DONE") if sandbox.preview_clip(c, speed, loop) else tr("ADMIN_BUSY"))


func set_speed(v: float) -> void:
	speed = v
	sandbox.preview_speed(v)
	say("x%s" % v)


func _cheat_tab() -> void:
	var box := _tab("ADMIN_TAB_CHEATS")
	_check(box, "ADMIN_GOD", func(on: bool) -> void: sandbox.god_mode = on, "God")
	_check(box, "ADMIN_STA", func(on: bool) -> void: sandbox.endless_sta = on, "Stamina")
	_check(box, "ADMIN_MP", func(on: bool) -> void: sandbox.endless_mp = on, "Mana")
	_check(box, "ADMIN_HITBOXES", func(on: bool) -> void: sandbox.set_hitboxes(on), "Hitboxes")
	_check(box, "ADMIN_DEBUG", func(on: bool) -> void: sandbox.set_debug_overlay(on), "Debug", true)
	_check(box, "ADMIN_AUTO_FX", func(on: bool) -> void: sandbox.auto_effects = on, "AutoFx", true)
	_heading(box, "ADMIN_TIME")
	var t := _grid(box, 5)
	for v in SPEEDS:
		_button(t, "x%s" % v, func() -> void: sandbox.set_time_scale(v); say(tr("ADMIN_TIME") + " x%s" % v), "Time_%s" % v)


func _fx_tab() -> void:
	var box := _tab("ADMIN_TAB_FX")
	var g := _grid(box, 2)
	_button(g, tr("ADMIN_FX_HIT"), func() -> void: sandbox.fx.hit(sandbox.target_point()), "FxHit")
	_button(g, tr("ADMIN_FX_CRIT"), func() -> void: sandbox.fx.hit(sandbox.target_point(), &"neutral", true), "FxCrit")
	_button(g, tr("ADMIN_FX_PARRY"), func() -> void: sandbox.fx.parry(sandbox.target_point()), "FxParry")
	_button(g, tr("ADMIN_FX_SHAKE"), func() -> void: sandbox.fx.shake(0.2, 0.4), "FxShake")
	_button(g, tr("ADMIN_FX_HITSTOP"), func() -> void: sandbox.fx.freeze(0.25), "FxHitStop")
	_heading(box, "ADMIN_ELEMENTS")
	var e := _grid(box, 3)
	for el in ELEMENTS:
		_button(e, tr("ADMIN_EL_" + String(el).to_upper()), func() -> void: sandbox.fx.element(sandbox.target_point(), el), "El_" + String(el))
	_heading(box, "ADMIN_REACTIONS")
	var r := _grid(box, 2)
	var rids: Array = sandbox.reactions.keys() if sandbox != null else []
	rids.sort()
	for id in rids:
		_button(r, tr(sandbox.reactions[id].label_key), func() -> void: sandbox.fx_reaction(id), "Re_" + String(id))
	_heading(box, "ADMIN_STATUSES")
	var st := _grid(box, 3)
	if sandbox != null:
		for id in sandbox.statuses:
			_button(st, tr("STATUS_" + String(id).to_upper()), func() -> void: sandbox.fx_status(id), "St_" + String(id))


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_F1:
		visible = not visible
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_F2 and sandbox != null:
		sandbox.toggle_wardrobe()
		get_viewport().set_input_as_handled()
