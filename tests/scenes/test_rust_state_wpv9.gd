## WP-V.9: regions start rusted; freeing the boss frees its region; the look fades from grey to gold and
## swaps rust_only / freed_only nodes; the state carries through the flow and Retry; the menu resets it.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ws := root.get_node("WorldState")
	var flow := root.get_node("SceneFlow")
	flow.fade_sec = 0.0
	_check(ws.state(&"region_rice_plain") == &"rust", "rice plain starts rusted")
	_check(not ws.set_state(&"nope", &"freed") and not ws.set_state(&"region_rice_plain", &"gold"), "unknown region or state refused")
	var bus := root.get_node("CombatBus")
	bus.boss_freed.emit(&"some_other_boss")
	_check(ws.state(&"region_rice_plain") == &"rust", "another boss frees nothing")

	# The field scene: rusted look, props swap, then the fade to gold.
	await flow.go_to(&"menu")
	await flow.go_to(&"field")
	await _frames(3)
	var look := current_scene.find_child("RustLook", true, false) as RustLook
	_check(look != null and is_equal_approx(look.rust, 1.0), "field shows the rust look")
	var rust_prop := Node3D.new()
	rust_prop.add_to_group(&"rust_only")
	var gold_prop := Node3D.new()
	gold_prop.add_to_group(&"freed_only")
	current_scene.add_child(rust_prop)
	current_scene.add_child(gold_prop)
	look.set_rust(1.0)
	_check(rust_prop.visible and not gold_prop.visible, "rust props shown, freed props hidden")
	ws.look.seconds = 0.5
	bus.boss_freed.emit(&"boss_chain_buffalo")
	_check(ws.is_freed(&"region_rice_plain"), "freeing the buffalo frees the rice plain")
	await create_timer(0.25).timeout
	_check(look.rust > 0.05 and look.rust < 0.95, "fades over time (%.2f)" % look.rust)
	await create_timer(0.5).timeout
	_check(is_equal_approx(look.rust, 0.0) and not rust_prop.visible and gold_prop.visible, "gold at the end, props swapped")

	# Carried to the next scene, shown at once.
	await flow.go_to(&"field")
	await _frames(3)
	look = current_scene.find_child("RustLook", true, false) as RustLook
	_check(look != null and is_equal_approx(look.rust, 0.0), "freed state carried into the next scene")

	# Retry restores the checkpoint's state (rust at that time).
	ws.set_state(&"region_rice_plain", &"rust")
	await flow.go_to(&"boss")          # checkpoint records rust
	ws.set_state(&"region_rice_plain", &"freed")
	await flow.retry()
	_check(ws.state(&"region_rice_plain") == &"rust", "retry restores the checkpoint's region state")

	await flow.go_to(&"menu")
	_check(ws.state(&"region_rice_plain") == &"rust", "menu starts a new run rusted")
	print("Rust state tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _frames(n: int) -> void:
	for i in n:
		await process_frame
