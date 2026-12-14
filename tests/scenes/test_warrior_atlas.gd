extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var doll := PaperDoll2D.new()
	root.add_child(doll)
	doll.set_process(false)
	var failures := 0
	for slot in doll.piece_slots():
		doll.set_piece(slot, &"warrior_100")
	for sector in 8:
		var facing := PaperDoll2D.view_of_sector(sector)
		doll.set_view(facing[0], facing[1])
		var v := doll.view
		var chest := doll.sprite(v, &"top", "chest").texture
		var boot := doll.sprite(v, &"feet", "foot_l").texture
		doll.set_piece(&"feet", &"warrior_10")
		if doll.sprite(v, &"feet", "foot_l").texture == boot or doll.sprite(v, &"top", "chest").texture != chest:
			failures += 1
		doll.set_piece(&"feet", &"")
		if doll.sprite(v, &"feet", "foot_r") or not doll.sprite(v, &"body", "foot_r"):
			failures += 1
		doll.set_piece(&"feet", &"warrior_100")
		doll.set_piece(&"top", &"warrior_10")
		if doll.sprite(v, &"feet", "foot_l").texture != boot or not doll.sprite(v, &"body", "forearm_r"):
			failures += 1
		doll.set_piece(&"top", &"warrior_100")
		if doll.sprite(v, &"body", "forearm_r") or not doll.sprite(v, &"top", "forearm_r"):
			failures += 1
		doll.set_piece(&"cape", &"warrior_50")
		if doll.sprite(v, &"cape", "cape_root").get_node("Silk").visible or not doll.sprite(v, &"cape", "cape_2"):
			failures += 1
		doll.set_piece(&"cape", &"warrior_100")
	doll.free()
	print("Wardrobe directions: 8, failures: ", failures)
	quit(int(failures > 0))
