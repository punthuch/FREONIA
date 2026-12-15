extends SceneTree

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var vp := SubViewport.new()
	vp.size = Vector2i(512,512)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var doll := PaperDoll2D.new()
	vp.add_child(doll)
	await process_frame
	var sheet := Image.create(1400, 1740, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("161728"))
	for i in 10:
		for slot in doll.piece_slots():
			doll.set_piece(slot, StringName("warrior_%d" % ((i+1)*10)))
		for j in 3:
			doll.set_view([&"s", &"e", &"n"][j], false)
			await RenderingServer.frame_post_draw
			var cell := vp.get_texture().get_image().get_region(Rect2i(55, 32, 402, 480))
			cell.resize(230, 274, Image.INTERPOLATE_LANCZOS)
			var pos := Vector2i((i%2)*700 + j*230, (i/2)*348 + 46)
			sheet.blend_rect(cell, Rect2i(0,0,230,274), pos)
			if j == 0:
				var label := Label.new()
				label.text = "LV. %02d" % ((i+1)*10)
				label.position = Vector2(24, 4)
				label.add_theme_font_size_override("font_size", 26)
				label.modulate = Color("ffd27b")
				vp.add_child(label)
				await process_frame
				await RenderingServer.frame_post_draw
				sheet.blend_rect(vp.get_texture().get_image(), Rect2i(0,0,200,44), pos - Vector2i(0,44))
				label.queue_free()
				await process_frame
	sheet.save_png(out + "/helmets.png")
	vp.queue_free()
	var arena := preload("res://scenes/arena/arena_grey.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	var panel := arena.get_node("MenuLayer/EquipmentPanel") as EquipmentPanel
	panel.show()
	panel.wear_set_index(9)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/equipment.png")
	quit()

