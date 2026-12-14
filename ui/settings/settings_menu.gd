## WP-3.11: settings panel (language, text size, reduce screen shake, hold-to-toggle).
## Every label is a localization key; Godot's auto-translate re-renders it when the locale changes.
## Pass a GameSettings with bind(); otherwise the "Settings" autoload is used on _ready.
class_name SettingsMenu
extends PanelContainer

signal closed

const LANG_KEYS := {"th": "UI_LANG_TH", "en": "UI_LANG_EN"}
const SIZE_KEYS := ["UI_TEXT_SIZE_1", "UI_TEXT_SIZE_2", "UI_TEXT_SIZE_3"]
const TOGGLE_KEYS := {"guard": "UI_SETTINGS_TOGGLE_GUARD", "sprint": "UI_SETTINGS_TOGGLE_SPRINT", "wai_khru": "UI_SETTINGS_TOGGLE_WAI_KHRU"}

var settings: GameSettings
var language: OptionButton
var text_size: OptionButton
var reduce_shake: CheckBox
var toggle_boxes := {}     # action -> CheckBox
var effect_boxes := {}     # "reduce_flash" | "slow_motion" | "cut_in" -> CheckBox (C-02)
var volume_sliders := {}   # bus -> HSlider (C-02)
var close_button: Button
var reset_button: Button

func _ready() -> void:
	if settings == null:
		var auto := get_node_or_null("/root/Settings")
		if auto is GameSettings: bind(auto)

func bind(target: GameSettings) -> void:
	settings = target
	_build()
	refresh()

func _build() -> void:
	for child in get_children(): child.queue_free()
	toggle_boxes.clear()
	effect_boxes.clear()
	volume_sliders.clear()
	var box := VBoxContainer.new()
	box.name = "Rows"
	add_child(box)
	var title := Label.new()
	title.text = "UI_SETTINGS_TITLE"
	box.add_child(title)
	language = OptionButton.new()
	for l in settings.locales(): language.add_item(LANG_KEYS.get(l, l.to_upper()))
	language.item_selected.connect(_on_language)
	box.add_child(_row("UI_SETTINGS_LANGUAGE", language))
	text_size = OptionButton.new()
	for i in settings.text_scales().size(): text_size.add_item(SIZE_KEYS[mini(i, SIZE_KEYS.size() - 1)])
	text_size.item_selected.connect(_on_text_size)
	box.add_child(_row("UI_SETTINGS_TEXT_SIZE", text_size))
	reduce_shake = CheckBox.new()
	reduce_shake.text = "UI_SETTINGS_REDUCE_SHAKE"
	reduce_shake.toggled.connect(_on_shake)
	box.add_child(reduce_shake)
	for key in ["reduce_flash", "slow_motion", "cut_in"]:
		var eff := CheckBox.new()
		eff.text = "UI_SETTINGS_" + key.to_upper()
		eff.toggled.connect(_on_effect.bind(key))
		effect_boxes[key] = eff
		box.add_child(eff)
	for bus in settings.volume_buses():
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(180, 0)
		slider.value_changed.connect(_on_volume.bind(bus))
		volume_sliders[bus] = slider
		box.add_child(_row("UI_SETTINGS_VOLUME_" + String(bus).to_upper(), slider))
	for action in settings.toggle_actions():
		var check := CheckBox.new()
		check.text = TOGGLE_KEYS.get(action, "UI_SETTINGS_TOGGLE_" + action.to_upper())
		check.toggled.connect(_on_toggle.bind(action))
		toggle_boxes[action] = check
		box.add_child(check)
	var buttons := HBoxContainer.new()
	reset_button = Button.new()
	reset_button.text = "UI_SETTINGS_RESET"
	reset_button.pressed.connect(_on_reset)
	close_button = Button.new()
	close_button.text = "UI_SETTINGS_CLOSE"
	close_button.pressed.connect(close)
	buttons.add_child(reset_button)
	buttons.add_child(close_button)
	box.add_child(buttons)

func _row(key: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = key
	row.add_child(label)
	row.add_child(control)
	return row

## Shows the current settings without emitting changes.
func refresh() -> void:
	if settings == null: return
	language.select(settings.locales().find(settings.locale))
	text_size.select(settings.text_scale_index)
	reduce_shake.set_pressed_no_signal(settings.reduce_screen_shake)
	for action in toggle_boxes: toggle_boxes[action].set_pressed_no_signal(settings.is_toggle(action))
	for key in effect_boxes: effect_boxes[key].set_pressed_no_signal(bool(settings.get(key)))
	for bus in volume_sliders: volume_sliders[bus].set_value_no_signal(settings.volume(bus))

func open() -> void:
	refresh()
	show()

## Saves and hides.
func close() -> void:
	if settings != null: settings.save_user()
	hide()
	closed.emit()

func _on_language(index: int) -> void: settings.set_locale(settings.locales()[index])
func _on_text_size(index: int) -> void: settings.set_text_scale_index(index)
func _on_shake(on: bool) -> void: settings.set_reduce_screen_shake(on)
func _on_effect(on: bool, key: String) -> void: settings.call("set_" + key, on)
func _on_volume(value: float, bus: String) -> void: settings.set_volume(bus, value)
func _on_toggle(on: bool, action: String) -> void: settings.set_hold_to_toggle(action, on)
func _on_reset() -> void:
	settings.reset_to_defaults()
	settings.apply()
	refresh()
