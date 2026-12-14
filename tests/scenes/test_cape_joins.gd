extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var doll := PaperDoll2D.new()
	root.add_child(doll)
	doll.set_process(false)
	var count := 0
	var failures := 0
	for tier in range(10, 101, 10):
		doll.set_piece(&"cape", StringName("warrior_%d" % tier))
		for sector in 8:
			var facing := PaperDoll2D.view_of_sector(sector)
			doll.set_view(facing[0], facing[1])
			for action: StringName in [&"idle", &"walk", &"run"]:
				doll.clip = action
				doll.speed = {&"idle": 0.0, &"walk": 4.0, &"run": 6.5}[action]
				doll._process(0.17)
				if doll.look_is_single_cape():
					var root_layer := doll.sprite(doll.view, &"cape", "cape_root")
					var silk := root_layer.get_node("Silk") as Polygon2D
					if not silk.visible or silk.polygon[0] != Vector2.ZERO or silk.polygon[-1].is_equal_approx(silk.uv[-1]):
						failures += 1
					if doll.sprite(doll.view, &"cape", "cape_1") or doll.sprite(doll.view, &"cape", "cape_2"):
						failures += 1
					continue
				var previous: Sprite2D = null
				for bone in ["cape_root", "cape_1", "cape_2"]:
					var panel := doll.sprite(doll.view, &"cape", bone)
					if not panel or not panel.region_enabled:
						failures += 1
						continue
					if previous:
						var bottom := previous.to_global(previous.offset + Vector2.DOWN * previous.region_rect.size.y)
						var top := panel.to_global(panel.offset)
						var axis := panel.global_transform.x.normalized()
						var overlap := absf(axis.cross(bottom - top))
						if not axis.is_equal_approx(previous.global_transform.x.normalized()) or not is_equal_approx(snappedf(overlap, 0.01), 1.0):
							failures += 1
						count += 1
					previous = panel
	doll.free()
	print("Cape joins: ", count, ", failures: ", failures)
	quit(int(failures > 0 or count != 432))
