## WP-V.15: fills a Theme with the Thai lacquer-and-gold look from data/defs/feel/ui_theme.json:
## panels, buttons (normal / hover / pressed / disabled / focus), progress bar backing, label and button
## text colours. Codex frames (assets/ui/frame_*.png, 9-patch) replace the flat boxes when present.
## GameSettings applies it to the root window theme, so every Control in every scene follows it.
class_name ThaiTheme
extends RefCounted

const PATH := "res://data/defs/feel/ui_theme.json"


static func load_row() -> Dictionary:
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	return row if row is Dictionary and row.get("schema") == "ui_theme@1" else {}


static func apply(theme: Theme, row: Dictionary = {}) -> bool:
	if row.is_empty():
		row = load_row()
	if row.is_empty() or theme == null:
		return false
	var c: Dictionary = row.get("colors", {})
	var col := func(key: String, fallback: String) -> Color: return Color(String(c.get(key, fallback)))
	var frames: Dictionary = row.get("frames", {})
	theme.set_stylebox("panel", "PanelContainer", _box(row, col.call("panel", "#2a1410"), col.call("panel_border", "#c9a24a"), String(frames.get("panel", ""))))
	theme.set_stylebox("panel", "Panel", theme.get_stylebox("panel", "PanelContainer"))
	var btn_frame := String(frames.get("button", ""))
	for state in [["normal", "button"], ["hover", "button_hover"], ["pressed", "button_pressed"], ["disabled", "button_disabled"]]:
		theme.set_stylebox(state[0], "Button", _box(row, col.call(state[1], "#5a1a14"), col.call("button_border", "#d9b45a"), btn_frame))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(int(row.get("border", 2)) + 1)
	focus.border_color = col.call("focus", "#ffe08a")
	focus.set_corner_radius_all(int(row.get("corner", 6)))
	theme.set_stylebox("focus", "Button", focus)
	for type in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		theme.set_color("font_color", type, col.call("text", "#f6ead2"))
		theme.set_color("font_hover_color", type, col.call("accent", "#ffcf5a"))
		theme.set_color("font_pressed_color", type, col.call("accent", "#ffcf5a"))
		theme.set_color("font_disabled_color", type, col.call("text_disabled", "#9b8b78"))
	theme.set_color("font_color", "Label", col.call("text", "#f6ead2"))
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = col.call("bar_bg", "#140a08")
	bar_bg.set_corner_radius_all(3)
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	return true


static func _box(row: Dictionary, fill: Color, border: Color, frame_path: String) -> StyleBox:
	var pad: Array = row.get("padding", [12, 8])
	if frame_path != "" and ResourceLoader.exists(frame_path):
		var t := StyleBoxTexture.new()
		t.texture = load(frame_path)
		var m := float(row.get("frames", {}).get("margin", 14))
		t.texture_margin_left = m
		t.texture_margin_right = m
		t.texture_margin_top = m
		t.texture_margin_bottom = m
		t.content_margin_left = float(pad[0])
		t.content_margin_right = float(pad[0])
		t.content_margin_top = float(pad[1])
		t.content_margin_bottom = float(pad[1])
		return t
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = border
	b.set_border_width_all(int(row.get("border", 2)))
	b.set_corner_radius_all(int(row.get("corner", 6)))
	b.content_margin_left = float(pad[0])
	b.content_margin_right = float(pad[0])
	b.content_margin_top = float(pad[1])
	b.content_margin_bottom = float(pad[1])
	return b
