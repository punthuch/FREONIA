## WP-3.11: player settings (autoload "Settings"). Defaults and allowed values come from
## data/defs/feel/accessibility.json (accessibility@1); the player's choices are kept in
## user://settings.cfg. Other scenes read: locale, text_scale(), reduce_screen_shake,
## shake_scale(), hold_toggle (HoldToggle) and listen to `changed`.
class_name GameSettings
extends Node

const DEFS_PATH := "res://data/defs/feel/accessibility.json"
const USER_PATH := "user://settings.cfg"

signal changed(key: StringName)

var defs: Dictionary = {}
var locale: String = "th"
var text_scale_index: int = 0
var reduce_screen_shake: bool = false
var toggles: Dictionary = {}          # action id (String) -> bool
## C-02: effect comfort options and bus volumes (0..1 linear, applied to AudioServer buses).
var reduce_flash: bool = false
var slow_motion: bool = true
var cut_in: bool = true
var volumes: Dictionary = {}          # bus name -> 0..1
var hold_toggle := HoldToggle.new()
var save_path: String = USER_PATH
var _theme := Theme.new()

func _ready() -> void:
	if defs.is_empty(): setup()
	load_user()
	apply()

## Reads the data file (or `row` for tests). Returns false and keeps safe defaults if invalid.
func setup(row: Variant = null) -> bool:
	if row == null:
		row = JSON.parse_string(FileAccess.get_file_as_string(DEFS_PATH)) if FileAccess.file_exists(DEFS_PATH) else null
	if not valid_defs(row): return false
	defs = row
	reset_to_defaults()
	return true

static func valid_defs(row: Variant) -> bool:
	if not row is Dictionary or row.get("schema") != "accessibility@1": return false
	for key in ["locales", "text_scales", "toggle_actions"]:
		if not row.get(key) is Array or row[key].is_empty(): return false
	for s in row.text_scales:
		if not WeaponDef.numeric(s) or s < 0.5 or s > 3.0: return false
	for l in row.locales:
		if not l is String or l.is_empty(): return false
	if not WeaponDef.numeric(row.get("base_font_size")) or row.base_font_size < 8: return false
	if not WeaponDef.numeric(row.get("reduced_shake_scale")) or row.reduced_shake_scale < 0 or row.reduced_shake_scale > 1: return false
	var d: Variant = row.get("defaults")
	if not d is Dictionary or not d.get("locale") in row.locales: return false
	if not WeaponDef.numeric(d.get("text_scale")) or d.text_scale < 0 or d.text_scale >= row.text_scales.size() or floorf(d.text_scale) != d.text_scale: return false
	if not d.get("reduce_screen_shake") is bool or not d.get("hold_to_toggle") is Dictionary: return false
	for action in d.hold_to_toggle:
		if not action in row.toggle_actions or not d.hold_to_toggle[action] is bool: return false
	return true

func reset_to_defaults() -> void:
	var d: Dictionary = defs.defaults
	locale = d.locale
	text_scale_index = int(d.text_scale)
	reduce_screen_shake = d.reduce_screen_shake
	reduce_flash = bool(d.get("reduce_flash", false))
	slow_motion = bool(d.get("slow_motion", true))
	cut_in = bool(d.get("cut_in", true))
	volumes.clear()
	var vol: Dictionary = d.get("volume", {})
	for bus in volume_buses():
		volumes[bus] = clampf(float(vol.get(bus, 1.0)), 0.0, 1.0)
	toggles.clear()
	for action in defs.toggle_actions: _set_toggle_mode(action, d.hold_to_toggle.get(action, false))

func locales() -> Array: return defs.get("locales", ["th"])
func text_scales() -> Array: return defs.get("text_scales", [1.0])
func toggle_actions() -> Array: return defs.get("toggle_actions", [])
func text_scale() -> float: return float(text_scales()[text_scale_index])
func font_size() -> int: return roundi(float(defs.get("base_font_size", 16)) * text_scale())
## Multiply every camera/screen shake amplitude by this (0 when "reduce screen shake" is on).
func shake_scale() -> float: return float(defs.get("reduced_shake_scale", 0.0)) if reduce_screen_shake else 1.0

func set_locale(value: String) -> bool:
	if not value in locales(): return false
	locale = value
	Localization.set_locale(value, locales())
	changed.emit(&"locale")
	return true

func set_text_scale_index(value: int) -> bool:
	if value < 0 or value >= text_scales().size(): return false
	text_scale_index = value
	_apply_theme()
	changed.emit(&"text_scale")
	return true

func set_reduce_screen_shake(value: bool) -> void:
	reduce_screen_shake = value
	changed.emit(&"reduce_screen_shake")

func volume_buses() -> Array: return defs.get("volume_buses", [])

func volume(bus: String) -> float: return float(volumes.get(bus, 1.0))

## Sets a bus volume (0..1) and applies it at once. False for an unknown bus.
func set_volume(bus: String, value: float) -> bool:
	if not bus in volume_buses() or not is_finite(value): return false
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_volume(bus)
	changed.emit(&"volume")
	return true

func _apply_volume(bus: String) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0: return
	var v := volume(bus)
	AudioServer.set_bus_mute(index, v <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(v, 0.001)))

func set_reduce_flash(value: bool) -> void:
	reduce_flash = value
	changed.emit(&"reduce_flash")

func set_slow_motion(value: bool) -> void:
	slow_motion = value
	changed.emit(&"slow_motion")

func set_cut_in(value: bool) -> void:
	cut_in = value
	changed.emit(&"cut_in")

func set_hold_to_toggle(action: String, value: bool) -> bool:
	if not action in toggle_actions(): return false
	_set_toggle_mode(action, value)
	changed.emit(&"hold_to_toggle")
	return true

func is_toggle(action: String) -> bool: return toggles.get(action, false)

func _set_toggle_mode(action: String, value: bool) -> void:
	toggles[action] = value
	hold_toggle.set_mode(StringName(action), value)

## Applies language and text size to the running game.
func apply() -> void:
	Localization.set_locale(locale, locales())
	_apply_theme()
	for bus in volume_buses(): _apply_volume(bus)

## The root window theme carries the default font size, so every Control follows text size.
func theme() -> Theme: return _theme

func _apply_theme() -> void:
	# WP-V.15: the Thai lacquer-and-gold look goes on the engine's default theme, so it reaches every
	# Control, also those under CanvasLayers that the root window theme does not reach.
	var base := ThemeDB.get_default_theme()
	if base != null and not base.has_meta("thai"):
		base.set_meta("thai", ThaiTheme.apply(base))
	_theme.default_font_size = font_size()
	if is_inside_tree(): get_tree().root.theme = _theme

func save_user() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("general", "locale", locale)
	cfg.set_value("accessibility", "text_scale", text_scale_index)
	cfg.set_value("accessibility", "reduce_screen_shake", reduce_screen_shake)
	for action in toggle_actions(): cfg.set_value("hold_to_toggle", action, is_toggle(action))
	cfg.set_value("effects", "reduce_flash", reduce_flash)
	cfg.set_value("effects", "slow_motion", slow_motion)
	cfg.set_value("effects", "cut_in", cut_in)
	for bus in volume_buses(): cfg.set_value("volume", bus, volume(bus))
	return cfg.save(save_path) == OK

## Loads the player's file; any missing or invalid entry keeps its default. Returns false if no file.
func load_user() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK: return false
	var l: Variant = cfg.get_value("general", "locale", locale)
	if l is String and l in locales(): locale = l
	var t: Variant = cfg.get_value("accessibility", "text_scale", text_scale_index)
	if t is int and t >= 0 and t < text_scales().size(): text_scale_index = t
	var s: Variant = cfg.get_value("accessibility", "reduce_screen_shake", reduce_screen_shake)
	if s is bool: reduce_screen_shake = s
	for action in toggle_actions():
		var v: Variant = cfg.get_value("hold_to_toggle", action, is_toggle(action))
		if v is bool: _set_toggle_mode(action, v)
	for key in ["reduce_flash", "slow_motion", "cut_in"]:
		var e: Variant = cfg.get_value("effects", key, get(key))
		if e is bool: set(key, e)
	for bus in volume_buses():
		var b: Variant = cfg.get_value("volume", bus, volume(bus))
		if (b is float or b is int) and is_finite(b): volumes[bus] = clampf(float(b), 0.0, 1.0)
	return true
