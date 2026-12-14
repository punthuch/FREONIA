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
	return true
