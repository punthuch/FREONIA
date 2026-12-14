extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var doll := PaperDoll2D.new()
	root.add_child(doll)
	doll.set_process(false)
	doll.set_piece(&"cape", &"warrior_100")
	var samples := 0
	var max_step := 0.0
	for fps: int in [30, 60, 120]:
		var dt := 1.0 / float(fps)
		for sector in 8:
			var pick := PaperDoll2D.view_of_sector(sector)
			doll.set_view(pick[0], pick[1])
			var rig: Dictionary = doll._rigs[doll.view]
			var ankle: Bone2D = rig.bones.foot_l
			var skel: Node2D = rig.root.get_node("Skeleton")
			var rest: Vector2 = rig.joints.foot_l
			var last := rest
			var extent := 0.0
			for frame in range(2 * fps):
				doll.clip = &"walk"
				doll.speed = 4.0
				doll._process(dt)
				var point := skel.to_local(ankle.global_position)
				var step := last.distance_to(point) * fps / 60.0
				max_step = maxf(max_step, step)
				if not point.is_finite() or step > 9.0:
					failures += 1
				extent = maxf(extent, point.distance_to(rest))
				last = point
				samples += 1
			if extent < 12.0 or not is_equal_approx(doll._stride_phase, 0.2):
				failures += 1
			doll.clip = &"idle"
			doll.speed = 0.0
			for frame in range(fps / 3):
				doll._process(dt)
			if doll._tracking or skel.to_local(ankle.global_position).distance_to(rest) > 0.01:
				failures += 1
	doll.clip = &"walk"
	doll.speed = 4.0
	for frame in 240:
		var pick := PaperDoll2D.view_of_sector(frame / 15)
		doll.set_view(pick[0], pick[1])
		doll._process(1.0 / 60.0)
		var silk := doll.sprite(doll.view, &"cape", "cape_root").get_node("Silk")
		if absf(silk.clock - doll._time) > 0.001 or absf(wrapf(doll._stride_phase - (frame + 1) * 1.1 / 60.0, -0.5, 0.5)) > 0.0001:
			failures += 1
	doll.free()
	print("Walk samples: ", samples, ", peak px/60Hz: ", snappedf(max_step, 0.01), ", failures: ", failures)
	quit(int(failures > 0))
