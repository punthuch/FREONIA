extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var doll := PaperDoll2D.new()
	root.add_child(doll)
	doll.set_process(false)
	doll.set_piece(&"bottom", &"warrior_100")
	var checks := 0
	var failures := 0
	for sector in 8:
		var facing := PaperDoll2D.view_of_sector(sector)
		doll.set_view(facing[0], facing[1])
		var bones: Dictionary = doll._rigs[doll.view].bones
		for clip in [&"walk", &"run", &"idle"]:
			doll.clip = clip
			doll.speed = {&"walk":4.0, &"run":6.5, &"idle":0.0}[clip]
			for frame in 30:
				doll._process(1.0 / 30.0)
				for suffix in ["_l", "_r"]:
					for pair in [["thigh","shin"],["shin","foot"]]:
						var end: Bone2D = bones[pair[1]+suffix]
						for slot in [&"body", &"bottom"]:
							var layer := doll.sprite(doll.view, slot, pair[0]+suffix)
							checks += 1
							if not layer or layer.to_global(end.rest.origin).distance_to(end.global_position) > 0.01:
								failures += 1
	doll.free()
	print("Leg endpoints: ", checks, ", failures: ", failures)
	quit(int(failures != 0))
