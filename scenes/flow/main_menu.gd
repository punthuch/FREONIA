## WP-V.1: title menu. Start begins the showcase (intro), Language switches ไทย / English, Settings
## opens the settings menu, Quit leaves. Thai is the default language (D-6).
extends Control

const SettingsMenuScript := preload("res://ui/settings/settings_menu.gd")

var start: Button
var test_room: Button
var continue_btn: Button
var language: Button
var settings: Button
var quit: Button
var _settings_menu: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.08, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(420, 0)
	box.position = Vector2(-210, -160)
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	var title := Label.new()
	title.name = "Title"
	title.text = tr("FLOW_GAME_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	box.add_child(title)
	continue_btn = _button(box, "Continue", "FLOW_CONTINUE", _on_continue)
	start = _button(box, "Start", "FLOW_START", _on_start)
	test_room = _button(box, "TestRoom", "FLOW_TEST_ROOM", _on_test_room)
	test_room.visible = FeatureFlags.enabled(&"test_room")
	language = _button(box, "Language", "FLOW_LANGUAGE", _on_language)
	settings = _button(box, "Settings", "UI_SETTINGS_TITLE", _on_settings)
	quit = _button(box, "Quit", "FLOW_QUIT", func() -> void: get_tree().quit())
	var flow := get_node_or_null("/root/SceneFlow")
	continue_btn.visible = flow != null and flow.has_method("has_save") and flow.has_save()
	_refresh()
	(continue_btn if continue_btn.visible else start).grab_focus()


func _button(box: Container, node_name: String, key: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.set_meta("key", key)
	b.pressed.connect(on_press)
	box.add_child(b)
	return b


func _refresh() -> void:
	for b in [continue_btn, start, test_room, language, settings, quit]:
		b.text = tr(b.get_meta("key"))
	language.text = "%s: %s" % [tr("FLOW_LANGUAGE"), tr("UI_LANG_TH") if TranslationServer.get_locale().begins_with("th") else tr("UI_LANG_EN")]
	var t := find_child("Title", true, false) as Label
	if t != null:
		t.text = tr("FLOW_GAME_TITLE")


func _on_start() -> void:
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null:
		flow.next()


const TEST_ROOM := "res://scenes/sandbox/test_room.tscn"

func _on_test_room() -> void:
	get_tree().change_scene_to_file(TEST_ROOM)


func _on_continue() -> void:
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null:
		flow.continue_game()


func _on_language() -> void:
	var want := "en" if TranslationServer.get_locale().begins_with("th") else "th"
	var s := get_node_or_null("/root/Settings")
	if s != null and s.has_method("set_locale"):
		s.call("set_locale", want)
		if s.has_method("save_user"):
			s.call("save_user")
	else:
		Localization.set_locale(want)
	_refresh()


func _on_settings() -> void:
	if _settings_menu == null:
		_settings_menu = SettingsMenuScript.new()
		add_child(_settings_menu)
		var s := get_node_or_null("/root/Settings")
		if s != null and _settings_menu.has_method("bind"):
			_settings_menu.call("bind", s)
	if _settings_menu.has_method("open"):
		_settings_menu.call("open")
