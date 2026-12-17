## WP-A.3 SCENE: the arena shows the WP-A.2 models; the warrior animates from its action phases;
## enemy telegraph flash reaches the model.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena := ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame

	for path in ["Player", "TrainingDummy", "SoldierSpear", "Floor"]:
		var mi := arena.get_node_or_null(path + "/MeshInstance3D") as MeshInstance3D
		_check(mi != null and mi.mesh == null, path + ": grey mesh hidden")
		var model := arena.get_node_or_null(path + "/MeshInstance3D/Visual/Model") as Node3D
		_check(model != null, path + ": model instanced")
		if model is PaperDollModel:
			_check(path == "Player" and model.sprite.texture != null and model.doll.views().size() == 5, "warrior billboard and rigs")
			for view in model.doll.views():
				var head: Sprite2D = model.doll.sprite(view, &"face", "head")
				if head:
					var pos := head.global_position
					_check(absf(pos.x - 256.0) < 8 and absf(pos.y - 152.0) < 8, "tall head joint in canvas " + String(view) + str(pos))
				_check(head != null and head.texture != null and head.texture.get_width() <= 512 and head.texture.get_height() <= 512, "head in " + String(view))
		elif model != null:
			_check(not model.find_children("*", "MeshInstance3D", true, false).is_empty(), path + ": model has meshes")
	_check(arena.get_node_or_null("Floor/MeshInstance3D/Visual/Model").name == &"Model", "instance renamed")

	var player := arena.get_node("Player") as CharacterBody3D
	var visual := arena.get_node("Player/MeshInstance3D/Visual") as ActorVisual
	_check(visual.has_animations(), "warrior has an AnimationPlayer")
	# Feet on the floor top (y = 0.1) once the body settles.
	for _i in 30: await physics_frame
	var feet := visual.global_position.y
	_check(absf(feet - 0.1) < 0.05, "warrior feet on the floor: %f" % feet)
	_check(visual.current_clip() == &"idle", "idle at rest: " + String(visual.current_clip()))

	# Punch through the real action machine: clips follow windup -> active -> recovery.
	var seen := {}
	_check(player.call("request_punch") != false, "punch starts")
	for _i in 120:
		await process_frame
		await physics_frame
		seen[String(visual.current_clip())] = true
	for clip in ["windup", "active", "recovery"]:
		_check(seen.has(clip), "punch plays " + clip + " " + str(seen.keys()))

	# Dodge plays the dodge clip.
	seen.clear()
	_check(player.call("request_dodge", Vector3(1, 0, 0)), "dodge starts")
	for _i in 60:
		await process_frame
		await physics_frame
		seen[String(visual.current_clip())] = true
	_check(seen.has("dodge"), "dodge clip " + str(seen.keys()))

	# Enemy telegraph flash tints the model.
	var dummy_visual := arena.get_node("TrainingDummy/MeshInstance3D/Visual") as ActorVisual
	dummy_visual.set_highlight(true)
	var piece := dummy_visual.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_check(piece.material_overlay != null, "highlight on")
	dummy_visual.set_highlight(false)
	_check(piece.material_overlay == null, "highlight off")

	arena.queue_free()
	await process_frame
	print("WP-A.3 arena art tests " + ("FAILED" if _failed else "passed"))
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		print("FAIL ", what)
