## WP-2.10 combat HUD. Reads CombatBus only (docs/11): HP/STA bars from resource_changed, four
## loadout slots (locked ones show a lock) from loadout_slot_unlocked, a combo trail from the
## player's action windups, and the combo name from combo_triggered. Static data (loadout@1
## default unlocks, action families, combo label keys) comes from data/defs. No game logic here.
class_name CombatHud
extends CanvasLayer

const LOADOUT_PATH := "res://data/defs/loadout/warrior_loadout.json"
const ACTIONS_DIR := "res://data/defs/actions"
const COMBOS_DIR := "res://data/defs/combos"
const CLASS_RES_DIR := "res://data/defs/class_resources"
## C-01: which skill sits in each slot (skill_set@1) and the skill cooldowns (skill@1).
const SKILL_SET_PATH := "res://data/defs/loadout/warrior_m1_skills.json"
const SKILLS_DIR := "res://data/defs/skills"
const TRAIL_LENGTH := 4
const TRAIL_FADE_SEC := 1.5
const COMBO_SHOW_SEC := 1.4
const FAMILY_LABELS := {&"atk_a": "A", &"atk_b": "B", &"atk_c": "C", &"atk_d": "D"}

@export var actor_id: StringName = &"player"
@export var loadout_path: String = LOADOUT_PATH

var _bars := {}            # res -> {"bar": ProgressBar, "label": Label, "key": String}
var _slots := {}           # slot index -> {"panel": PanelContainer, "label": Label}
var _unlocked := {}        # slot index -> true
var _families := {}        # action id -> family
var _combo_labels := {}    # combo id -> label key
var _class_res_keys := {}  # class resource res id -> label key (WP-4.1)
var _column: VBoxContainer
var _trail: Array[StringName] = []
var _trail_age: float = 0.0
var _trail_box: HBoxContainer
var _combo_label: Label
var _combo_left: float = 0.0
var _slot_skill := {}      # slot index -> skill id (C-01)
var _skill_rows := {}      # skill id -> {"label_key", "cooldown"}
var _cooldown_left := {}   # skill id -> seconds left (from skill_started windup)
var _spirit_ready := false # class resource full: bar pulses, hint shows
var _burst_hint: Label
## C-05: buff chips (id -> Label) and the wai khru hold bar.
var _buff_box: HBoxContainer
var _buffs := {}
var _ritual_bar: ProgressBar
var _pulse := 0.0


func _ready() -> void:
	layer = 10
	_load_static_data()
	_build()
	var bus := _bus()
	if bus == null:
		push_error("CombatHud: CombatBus autoload missing")
		return
	bus.resource_changed.connect(_on_resource_changed)
	bus.loadout_slot_unlocked.connect(_on_slot_unlocked)
	bus.action_phase_changed.connect(_on_action_phase_changed)
	bus.combo_triggered.connect(_on_combo_triggered)
	bus.skill_started.connect(_on_skill_started)


func _process(delta: float) -> void:
	if not _cooldown_left.is_empty():
		for skill in _cooldown_left.keys():
			_cooldown_left[skill] = maxf(0.0, _cooldown_left[skill] - delta)
			if _cooldown_left[skill] <= 0.0:
				_cooldown_left.erase(skill)
		for index in _slots:
			_refresh_slot(index)
	_pulse += delta
	for res in _bars:
		var full: bool = _spirit_ready and _class_res_keys.has(res)
		(_bars[res].bar as ProgressBar).modulate = Color(1.0, 0.85 + 0.15 * sin(_pulse * 8.0), 0.4) if full else Color.WHITE
	if not _trail.is_empty():
		_trail_age += delta
		if _trail_age >= TRAIL_FADE_SEC:
			_trail.clear()
			_refresh_trail()
	if _combo_left > 0.0:
		_combo_left -= delta
		_combo_label.modulate.a = clampf(_combo_left / 0.4, 0.0, 1.0)
		if _combo_left <= 0.0:
			_combo_label.text = ""


# --- read-only accessors for tests and other UI ---

func bar_value(res: StringName) -> Vector2i:
	if not _bars.has(res):
		return Vector2i(-1, -1)
	var bar: ProgressBar = _bars[res].bar
	return Vector2i(int(bar.value), int(bar.max_value))

func is_slot_unlocked(index: int) -> bool:
	return _unlocked.has(index)

func slot_count() -> int:
	return _slots.size()

func trail() -> Array[StringName]:
	return _trail.duplicate()

func combo_text() -> String:
	return _combo_label.text if _combo_label != null else ""


# --- bus handlers ---

func _on_resource_changed(actor: StringName, res: StringName, current: int, maximum: int) -> void:
	if actor != actor_id:
		return
	if _class_res_keys.has(res):
		_spirit_ready = maximum > 0 and current >= maximum
		if _burst_hint != null:
			_burst_hint.visible = _spirit_ready
	if not _bars.has(res):
		if not _class_res_keys.has(res) or maximum <= 0:
			return
		# A class resource bar appears the first time its value is published (WP-4.1).
		var bar_box := _make_bar(res, _class_res_keys[res], Color(0.35, 0.75, 0.95))
		_column.add_child(bar_box)
		_column.move_child(bar_box, _column.get_node("Slots").get_index())
	var row: Dictionary = _bars[res]
	(row.bar as ProgressBar).get_parent().visible = maximum > 0
	var bar: ProgressBar = row.bar
	bar.max_value = maxi(1, maximum)
	bar.value = current
	(row.label as Label).text = "%s %d/%d" % [tr(row.key), current, maximum]


func _on_slot_unlocked(slot_index: int) -> void:
	if not _slots.has(slot_index):
		return
	_unlocked[slot_index] = true
	_refresh_slot(slot_index)


func _on_action_phase_changed(actor: StringName, action_id: StringName, phase: StringName) -> void:
	if actor != actor_id or phase != &"windup" or not _families.has(action_id):
		return
	var family: StringName = _families[action_id]
	if not FAMILY_LABELS.has(family):
		return
	_trail.append(family)
	while _trail.size() > TRAIL_LENGTH:
		_trail.pop_front()
	_trail_age = 0.0
	_refresh_trail()


func _on_combo_triggered(actor: StringName, combo_id: StringName) -> void:
	if actor != actor_id:
		return
	_combo_label.text = tr(_combo_labels.get(combo_id, String(combo_id)))
	_combo_label.modulate.a = 1.0
	_combo_left = COMBO_SHOW_SEC
	_trail_age = 0.0


# --- building ---

func _build() -> void:
	var root := MarginContainer.new()
	root.name = "HudRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	root.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_theme_constant_override("margin_left", 16)
	root.add_theme_constant_override("margin_bottom", 16)
	add_child(root)
	var column := VBoxContainer.new()
	_column = column
	column.add_theme_constant_override("separation", 6)
	root.add_child(column)

	_combo_label = Label.new()
	_combo_label.name = "ComboName"
	_combo_label.add_theme_font_size_override("font_size", 28)
	_combo_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	column.add_child(_combo_label)

	_trail_box = HBoxContainer.new()
	_trail_box.name = "ComboTrail"
	_trail_box.custom_minimum_size = Vector2(0, 28)
	column.add_child(_trail_box)

	_buff_box = HBoxContainer.new()
	_buff_box.name = "Buffs"
	_buff_box.add_theme_constant_override("separation", 6)
	column.add_child(_buff_box)
	_ritual_bar = ProgressBar.new()
	_ritual_bar.name = "Ritual"
	_ritual_bar.custom_minimum_size = Vector2(220, 10)
	_ritual_bar.show_percentage = false
	_ritual_bar.max_value = 1.0
	_ritual_bar.step = 0.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ffcf5a")
	_ritual_bar.add_theme_stylebox_override("fill", fill)
	_ritual_bar.visible = false
	column.add_child(_ritual_bar)

	for res in [&"hp", &"sta"]:
		column.add_child(_make_bar(res, "HUD_HP" if res == &"hp" else "HUD_STA",
			Color(0.85, 0.2, 0.2) if res == &"hp" else Color(0.95, 0.75, 0.2)))

	var slots := HBoxContainer.new()
	slots.name = "Slots"
	slots.add_theme_constant_override("separation", 6)
	column.add_child(slots)
	for index in _slot_indices():
		var panel := PanelContainer.new()
		panel.name = "Slot%d" % index
		panel.custom_minimum_size = Vector2(104, 56)
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		panel.add_child(label)
		slots.add_child(panel)
		_slots[index] = {"panel": panel, "label": label}
		_refresh_slot(index)
	_burst_hint = Label.new()
	_burst_hint.name = "BurstHint"
	_burst_hint.text = tr("HUD_SPIRIT_READY")
	_burst_hint.add_theme_font_size_override("font_size", 20)
	_burst_hint.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3))
	_burst_hint.visible = false
	column.add_child(_burst_hint)


func _make_bar(res: StringName, key: String, color: Color) -> Control:
	var box := VBoxContainer.new()
	box.name = "Bar_%s" % res
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = tr(key)
	box.add_child(label)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(240, 14)
	bar.show_percentage = false
	bar.max_value = 1
	bar.value = 0
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	box.add_child(bar)
	_bars[res] = {"bar": bar, "label": label, "key": key}
	return box


func _refresh_slot(index: int) -> void:
	var row: Dictionary = _slots[index]
	var open := _unlocked.has(index)
	var skill: StringName = _slot_skill.get(index, &"")
	var name_key: String = _skill_rows.get(skill, {}).get("label_key", "")
	var name := tr(name_key) if name_key != "" else ""
	var left: float = _cooldown_left.get(skill, 0.0)
	var text := str(index)
	if not open:
		text = "%d\n%s" % [index, tr("HUD_SLOT_LOCKED")]
	elif left > 0.0:
		text = "%d\n%.1f" % [index, left]
	elif name != "":
		text = "%d\n%s" % [index, name]
	(row.label as Label).text = text
	(row.panel as PanelContainer).modulate = Color.WHITE if open and left <= 0.0 else Color(0.5, 0.5, 0.5)


## C-01: seconds of cooldown the HUD shows for a skill (0 = ready). For tests.
## C-05: shows (or updates) a buff chip, e.g. "ขวัญ 58".
func set_buff(id: StringName, text: String, color: Color = Color("#ffcf5a")) -> void:
	if _buff_box == null:
		return
	var chip: Label = _buffs.get(id)
	if chip == null:
		chip = Label.new()
		chip.name = "Buff_%s" % id
		chip.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.15, 0.1, 0.04, 0.85)
		box.border_color = color
		box.set_border_width_all(2)
		box.set_corner_radius_all(4)
		box.set_content_margin_all(4)
		chip.add_theme_stylebox_override("normal", box)
		chip.add_theme_color_override("font_color", color)
		_buff_box.add_child(chip)
		_buffs[id] = chip
	chip.text = text


func clear_buff(id: StringName) -> void:
	var chip: Label = _buffs.get(id)
	if chip != null:
		chip.queue_free()
		_buffs.erase(id)


func buff_ids() -> Array:
	return _buffs.keys()


func buff_text(id: StringName) -> String:
	var chip: Label = _buffs.get(id)
	return chip.text if chip != null else ""


## Wai khru hold progress 0..1; hidden at 0.
func set_ritual(progress: float) -> void:
	if _ritual_bar == null:
		return
	_ritual_bar.visible = progress > 0.0
	_ritual_bar.value = clampf(progress, 0.0, 1.0)


func ritual_shown() -> bool:
	return _ritual_bar != null and _ritual_bar.visible


func cooldown_left(skill: StringName) -> float:
	return _cooldown_left.get(skill, 0.0)


func slot_text(index: int) -> String:
	return (_slots[index].label as Label).text if _slots.has(index) else ""


func is_burst_ready() -> bool:
	return _spirit_ready


func _on_skill_started(actor: StringName, skill: StringName, phase: StringName) -> void:
	if actor != actor_id or phase != &"windup":
		return
	var cd: float = float(_skill_rows.get(skill, {}).get("cooldown", 0.0))
	if cd > 0.0:
		_cooldown_left[skill] = cd
	for index in _slots:
		_refresh_slot(index)


func _refresh_trail() -> void:
	for child in _trail_box.get_children():
		_trail_box.remove_child(child)
		child.queue_free()
	for family in _trail:
		var chip := Label.new()
		chip.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		chip.text = FAMILY_LABELS[family]
		chip.add_theme_font_size_override("font_size", 22)
		_trail_box.add_child(chip)


# --- static data ---

var _slot_rows: Array = []

func _slot_indices() -> Array[int]:
	var out: Array[int] = []
	for slot in _slot_rows:
		out.append(int(slot.get("index", 0)))
	out.sort()
	return out


func _load_static_data() -> void:
	var loadout: Variant = _read_json(loadout_path)
	if loadout is Dictionary and loadout.get("slots") is Array:
		_slot_rows = loadout.slots
		for slot in _slot_rows:
			if slot is Dictionary and slot.get("unlock") == "default":
				_unlocked[int(slot.index)] = true
	for row in _read_dir(ACTIONS_DIR):
		if row.has("id") and row.has("family"):
			_families[StringName(row.id)] = StringName(row.family)
	var skill_set: Variant = _read_json(SKILL_SET_PATH)
	if skill_set is Dictionary and skill_set.get("slots") is Dictionary:
		for key in skill_set.slots:
			_slot_skill[int(key)] = StringName(str(skill_set.slots[key]))
	for row in _read_dir(SKILLS_DIR):
		if row.has("id"):
			_skill_rows[StringName(row.id)] = {"label_key": str(row.get("label_key", "")), "cooldown": float(row.get("cooldown", 0.0))}
	for row in _read_dir(CLASS_RES_DIR):
		if row.has("res") and row.has("label_key"):
			_class_res_keys[StringName(row.res)] = String(row.label_key)
	for row in _read_dir(COMBOS_DIR):
		if row.has("id") and row.has("label_key"):
			_combo_labels[StringName(row.id)] = String(row.label_key)


func _read_dir(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file in DirAccess.get_files_at(path):
		if file.ends_with(".json"):
			var row: Variant = _read_json(path.path_join(file))
			if row is Dictionary:
				out.append(row)
	return out


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _bus() -> Node:
	return get_tree().root.get_node_or_null("CombatBus") if is_inside_tree() else null
