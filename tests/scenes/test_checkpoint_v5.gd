## WP-V.5: entering a checkpoint step records the carried state; a player defeat offers Retry and Menu;
## Retry returns to the checkpoint with the state it had on entry in under 3 s; state carries from step
## to step; the menu clears the checkpoint; deaths of other actors do nothing.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _eq() -> Node:
	return current_scene.get_node_or_null("Player/PlayerEquipment") if current_scene != null else null

func _run() -> void:
	var flow := root.get_node("SceneFlow")
	flow.fade_sec = 0.0
	flow.retry_delay_sec = 0.1
	_check(flow.step(&"camp").get("checkpoint", false) and flow.step(&"boss").get("checkpoint", false), "camp and boss are checkpoints")
	_check(not await flow.retry(), "retry with nowhere to go refused")
	await flow.go_to(&"menu")
	await flow.go_to(&"camp")
	await _frames(4)
	_check(flow.checkpoint_step == &"camp" and flow.checkpoint_state.has("player_equipment"), "camp recorded a checkpoint")
	var eq := _eq()
	_check(eq != null and eq.equipped(&"hands") == &"hand_wraps_basic", "starts with the default weapon")

	# Carry: change the weapon, re-enter the camp, the new arena keeps it.
	_check(eq != null and eq.equip(&"sword_single"), "equip sword")
	await flow.go_to(&"camp")
	await _frames(4)
	_check(_eq() != null and _eq().equipped(&"hands") == &"sword_single", "weapon carried to the next step")
	_check(flow.checkpoint_state.player_equipment.inventory.equipped.get("hands") == "sword_single", "checkpoint took the carried state")

	# After the checkpoint, change again, then fall.
	_eq().equip(&"staff")
	var offered := [false]
	flow.retry_offered.connect(func() -> void: offered[0] = true)
	var bus := root.get_node("CombatBus")
	bus.actor_died.emit(&"training_dummy")
	await _wait(0.3)
	_check(not offered[0] and not flow.retry_panel.visible, "other actors falling offers nothing")
	var player: Node = current_scene.get("player")
	player.get_node("CombatActor").resources.take_damage(1_000_000)
	await _wait(0.4)
	_check(offered[0] and flow.retry_panel.visible, "defeat offers retry")
	_check(flow.retry_panel.find_child("Retry", true, false) is Button and flow.retry_panel.find_child("Menu", true, false) is Button, "Retry and Menu buttons")

	var t0 := Time.get_ticks_msec()
	flow.fade_sec = 0.4
	flow.retry_fade_sec = 0.25
	(flow.retry_panel.find_child("Retry", true, false) as Button).pressed.emit()
	await flow.step_changed
	await _wait(0.3)
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	_check(took < 3.0, "retry back at the checkpoint in %.2f s (< 3)" % took)
	_check(flow.current == &"camp" and not flow.retry_panel.visible, "retry -> camp, panel gone")
	player = current_scene.get("player")
	_check(player != null and not player.get_node("CombatActor").resources.dead, "player standing again")
	_check(_eq() != null and _eq().equipped(&"hands") == &"sword_single", "state from the checkpoint, not from the fall (%s)" % (_eq().equipped(&"hands") if _eq() else &"?"))

	# Menu clears the run.
	flow.fade_sec = 0.0
	flow.retry_fade_sec = 0.0
	await flow.go_to(&"menu")
	_check(flow.checkpoint_step == &"" and flow.carry.is_empty(), "menu clears checkpoint and carry")
	bus.actor_died.emit(&"player")
	await _wait(0.3)
	_check(not flow.retry_panel.visible, "no retry on the menu")
	print("Checkpoint tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait(sec: float) -> void:
	await create_timer(sec).timeout
