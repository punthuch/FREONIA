## WP-3.11: localization (strings.csv → TranslationServer, th/en switch), settings defaults from
## data/defs/feel, user file round trip, text size theme, reduce screen shake, hold-to-toggle, menu.
extends SceneTree

const PATH := "user://wp311_settings.cfg"

var failures := 0

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_localization()
	_test_hold_toggle()
	await _test_settings()
	await _test_menu()
	DirAccess.remove_absolute(PATH)
	TranslationServer.set_locale("th")
	print("Settings/l10n failures: ", failures)
	quit(1 if failures else 0)

func _test_localization() -> void:
	var locales := Localization.ensure_loaded()
	check(locales.has("th") and locales.has("en"), "th and en loaded " + str(locales))
	check(Localization.set_locale("th"), "th")
	check(TranslationServer.translate("NPC_TEACHER_WARRIOR") == "ครูมวย", "th text")
	check(TranslationServer.translate("UI_SETTINGS_TITLE") == "ตั้งค่า", "th ui")
	check(Localization.set_locale("en") and Localization.locale().begins_with("en"), "en")
	check(TranslationServer.translate("NPC_TEACHER_WARRIOR") == "Muay Teacher", "en text")
	check(not Localization.set_locale("fr") and Localization.locale().begins_with("en"), "unknown locale refused")
	var keys := Localization.csv_keys()
	check(keys.size() > 30 and keys.has("UI_SETTINGS_CLOSE"), "csv keys")
	# Every key used by the settings menu exists in the CSV.
	var used: Array = ["UI_SETTINGS_TITLE", "UI_SETTINGS_LANGUAGE", "UI_SETTINGS_TEXT_SIZE", "UI_SETTINGS_REDUCE_SHAKE",
		"UI_SETTINGS_RESET", "UI_SETTINGS_CLOSE"] + SettingsMenu.LANG_KEYS.values() + SettingsMenu.SIZE_KEYS + SettingsMenu.TOGGLE_KEYS.values()
	for key in used: check(keys.has(key), "key " + key)
	for key in keys:
		Localization.set_locale("th")
		var th := TranslationServer.translate(key)
		Localization.set_locale("en")
		check(th != key and TranslationServer.translate(key) != key, "translated both " + key)
	Localization.set_locale("th")

func _test_hold_toggle() -> void:
	var h := HoldToggle.new()
	check(h.update(&"guard", true, true) and not h.update(&"guard", false, false), "hold mode follows the button")
	h.set_mode(&"guard", true)
	check(h.update(&"guard", true, true), "press turns on")
	check(h.update(&"guard", false, false), "stays on after release")
	check(h.update(&"guard", true, false), "held, no new press")
	check(not h.update(&"guard", true, true), "second press turns off")
	h.update(&"guard", true, true)
	h.release(&"guard")
	check(not h.update(&"guard", false, false), "release() drops the latch")
	check(not h.poll(&"no_such_action"), "unknown action")

func _test_settings() -> void:
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameSettings.DEFS_PATH))
	check(GameSettings.valid_defs(defs), "data valid")
	check(defs.text_scales.size() == 3 and defs.toggle_actions == ["guard", "sprint", "wai_khru"], "3 text sizes, 3 toggles (docs/09)")
	for bad in [{"schema": "x"}, {"locales": []}, {"text_scales": [0.1]}, {"reduced_shake_scale": 2},
			{"base_font_size": 2}, {"defaults": {"locale": "fr", "text_scale": 0, "reduce_screen_shake": false, "hold_to_toggle": {}}},
			{"defaults": {"locale": "th", "text_scale": 3, "reduce_screen_shake": false, "hold_to_toggle": {}}},
			{"defaults": {"locale": "th", "text_scale": 0, "reduce_screen_shake": false, "hold_to_toggle": {"dodge": true}}}]:
		check(not GameSettings.valid_defs(defs.merged(bad, true)), "reject " + str(bad))
	DirAccess.remove_absolute(PATH)
	var s := GameSettings.new()
	s.save_path = PATH
	root.add_child(s)
	await process_frame
	check(s.locale == "th" and s.text_scale_index == 0 and not s.reduce_screen_shake, "defaults from data")
	check(s.is_toggle("sprint") and not s.is_toggle("guard"), "sprint toggles by default (current controller)")
	check(TranslationServer.get_locale().begins_with("th"), "applied th")
	check(root.theme == s.theme() and s.theme().default_font_size == 16, "theme font 16")
	check(s.shake_scale() == 1.0, "shake on")
	var seen: Array = []
	s.changed.connect(func(k: StringName) -> void: seen.append(k))
	check(s.set_locale("en") and TranslationServer.translate("UI_SETTINGS_CLOSE") == "Close", "switch to en")
	check(not s.set_locale("jp") and s.locale == "en", "bad locale")
	check(s.set_text_scale_index(2) and s.theme().default_font_size == 24, "text x1.5 → 24")
	check(not s.set_text_scale_index(3) and not s.set_text_scale_index(-1) and s.text_scale_index == 2, "bad size")
	s.set_reduce_screen_shake(true)
	check(s.shake_scale() == 0.0, "reduced shake → 0")
	check(s.set_hold_to_toggle("guard", true) and s.hold_toggle.is_toggle(&"guard"), "guard toggle")
	check(not s.set_hold_to_toggle("dodge", true), "dodge has no toggle option")
	check(seen == [&"locale", &"text_scale", &"reduce_screen_shake", &"hold_to_toggle"], "changed " + str(seen))
	check(s.save_user(), "save")
	var t := GameSettings.new()
	t.save_path = PATH
	check(t.setup() and t.load_user(), "load")
	check(t.locale == "en" and t.text_scale_index == 2 and t.reduce_screen_shake and t.is_toggle("guard") and t.is_toggle("sprint"), "round trip")
	# A tampered file keeps defaults for the bad entries.
	var cfg := ConfigFile.new()
	cfg.set_value("general", "locale", "xx")
	cfg.set_value("accessibility", "text_scale", 99)
	cfg.set_value("accessibility", "reduce_screen_shake", "yes")
	cfg.set_value("hold_to_toggle", "guard", 1)
	cfg.save(PATH)
	var u := GameSettings.new()
	u.save_path = PATH
	check(u.setup() and u.load_user(), "load tampered")
	check(u.locale == "th" and u.text_scale_index == 0 and not u.reduce_screen_shake and not u.is_toggle("guard"), "bad entries ignored")
	t.free()
	u.free()
	s.queue_free()
	await process_frame

func _test_menu() -> void:
	DirAccess.remove_absolute(PATH)
	var s := GameSettings.new()
	s.save_path = PATH
	root.add_child(s)
	var menu := SettingsMenu.new()
	root.add_child(menu)
	menu.bind(s)
	await process_frame
	check(menu.language.item_count == 2 and menu.text_size.item_count == 3 and menu.toggle_boxes.size() == 3, "menu rows")
	check(menu.language.selected == 0 and menu.toggle_boxes.sprint.button_pressed, "menu shows settings")
	menu.language.select(1)
	menu.language.item_selected.emit(1)
	check(s.locale == "en" and TranslationServer.translate(menu.close_button.text) == "Close", "menu → en")
	menu.text_size.item_selected.emit(1)
	check(s.theme().default_font_size == 20, "menu → text x1.25")
	menu.reduce_shake.button_pressed = true
	menu.toggle_boxes.wai_khru.button_pressed = true
	check(s.reduce_screen_shake and s.is_toggle("wai_khru"), "menu → shake + wai khru toggle")
	var closed := [false]
	menu.closed.connect(func() -> void: closed[0] = true)
	menu.close_button.pressed.emit()
	check(closed[0] and not menu.visible and FileAccess.file_exists(PATH), "close saves")
	menu.reset_button.pressed.emit()
	check(s.locale == "th" and s.text_scale_index == 0 and not menu.reduce_shake.button_pressed, "reset")
	menu.queue_free()
	s.queue_free()
	await process_frame
