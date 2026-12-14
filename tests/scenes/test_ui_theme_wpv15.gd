## WP-V.15: the Thai lacquer-and-gold look reaches every Control (also under CanvasLayers), Codex frames
## replace the flat boxes when present, and at 1280x720 and 1920x1080 the menu, HUD, boss bar, glossary
## book and wardrobe sit fully inside the screen with readable text sizes.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var row := ThaiTheme.load_row()
	_check(not row.is_empty(), "ui_theme@1 data")
	var base := ThemeDB.get_default_theme()
	var btn := base.get_stylebox("normal", "Button") as StyleBoxFlat
	_check(btn != null and btn.bg_color.is_equal_approx(Color(String(row.colors.button))), "default theme buttons are lacquer red")
	_check((base.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).border_color.is_equal_approx(Color(String(row.colors.panel_border))), "panels have the gold border")
	# A frame texture, when it exists, replaces the flat box.
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	img.save_png("user://frame_test.png")
	var t := Theme.new()
	var r2: Dictionary = row.duplicate(true)
	r2.frames.panel = "user://frame_test.png"
	ThaiTheme.apply(t, r2)
	_check(t.get_stylebox("panel", "PanelContainer") is StyleBoxFlat, "missing-by-import frame falls back to flat (ResourceLoader)")
	var under_layer := PanelContainer.new()
	var layer := CanvasLayer.new()
	root.add_child(layer)
	layer.add_child(under_layer)
	await process_frame
	_check((under_layer.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.is_equal_approx(Color(String(row.colors.panel))), "a panel under a CanvasLayer gets the look")
	layer.queue_free()

	var flow := root.get_node("SceneFlow")
	flow.fade_sec = 0.0
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		await flow.go_to(&"menu")
		await _frames(3)
		_fits(current_scene.find_child("Start", true, false), "menu Start", size)
		_fits(current_scene.find_child("Quit", true, false), "menu Quit", size)
		await flow.go_to(&"boss")
		await _frames(5)
		_fits(current_scene.find_child("BossBar", true, false).get_node("Box"), "boss bar", size)
		_fits(current_scene.find_child("CombatHud", true, false).get_child(0), "combat HUD", size)
		var eq := current_scene.find_child("EquipmentPanel", true, false) as Control
		eq.show()
		await _frames(2)
		_fits(eq, "wardrobe", size)
		var g := root.get_node("Glossary")
		g.toggle_book()
		await _frames(2)
		_fits(g.book, "glossary book", size)
		g.toggle_book()
	_check(root.get_node("Settings").font_size() >= 16, "base font size at least 16 px on the 720p canvas")
	print("UI theme tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _fits(c: Variant, label: String, size: Vector2i) -> void:
	if not c is Control:
		_check(false, "%s missing at %s" % [label, size])
		return
	var vis := (c as Control).get_viewport().get_visible_rect()
	var r := (c as Control).get_global_rect()
	_check(vis.grow(1.0).encloses(r) and r.size.x > 0, "%s inside the screen at %s (%s in %s)" % [label, size, r, vis])

func _frames(n: int) -> void:
	for i in n:
		await process_frame
