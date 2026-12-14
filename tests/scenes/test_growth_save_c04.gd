## Headless C-04: in the camp step, a defeated soldier gives EXP once; quest rewards add EXP; a level
## up gives points; the Potential panel plans, previews and confirms a spend that raises the player's
## max HP; growth carries to the next step; save_now writes the checkpoint with growth, and Continue
## from the menu restores it. A broken save is ignored.
extends SceneTree

const DerivedStats = preload("res://core/attributes/derived_stats.gd")
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _growth() -> GrowthBinder:
	var p: Variant = current_scene.get("player") if current_scene != null else null
	return (p as Node).get_node_or_null("Growth") as GrowthBinder if p is Node else null


func _run() -> void:
	var flow := root.get_node("SceneFlow")
	flow.fade_sec = 0.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(flow.save_path))
	if flow.has_save(): _fail("a save left over")
	await flow.go_to(&"menu")
	await flow.go_to(&"camp")
	await _wait(0.2)
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		var e := current_scene.get_node_or_null(enemy_name)
		if e != null: e.set("test_disable_ai", true)
	var b := _growth()
	var panel := current_scene.get_node_or_null("AttributePanel") as AttributePanel
	if b == null or b.growth == null or panel == null:
		_fail("growth binder or attribute panel missing")
		_finish()
		return
	if not flow.has_save(): _fail("entering the camp checkpoint did not save")

	# Kills: the soldier gives its EXP once even if death and freed both fire.
	var bus := root.get_node("CombatBus")
	bus.actor_died.emit(&"soldier_spear")
	bus.actor_died.emit(&"soldier_spear")
	if b.growth.exp_points() != b.growth.exp_for(&"soldier_spear") or b.growth.exp_points() != 40:
		_fail("soldier EXP %d" % b.growth.exp_points())
	bus.actor_died.emit(&"player")
	if b.growth.exp_points() != 40: _fail("the player's own death gave EXP")
	await _wait(0.1)
	var director := current_scene.get_node("QuestDirector")
	(director.get("quests") as QuestRunner).completed.emit(&"test_quest", {"exp": 10})
	if b.growth.exp_points() != 50: _fail("quest reward EXP not added")

	# Level up -> points; the panel plans 5 END, previews +35 HP, confirm raises the actor's max HP.
	var lv_signal := [0]
	b.level_up.connect(func(lv: int) -> void: lv_signal[0] = lv)
	b.growth.add_exp(b.growth.exp_to_next() - b.growth.exp_points())
	if b.growth.level() != 2 or lv_signal[0] != 2: _fail("level up not announced")
	var actor := current_scene.get_node("Player/CombatActor") as CombatActor
	var hp_before: int = actor.resources.maximum(&"hp")
	panel.open()
	if not panel.is_open(): _fail("panel did not open")
	for _i in 5:
		if not panel.add_point("END"): _fail("could not plan END")
	if panel.add_point("END"): _fail("planned past the 5 points")
	if panel.preview_points() != 0: _fail("preview points")
	var prev: Dictionary = panel.preview_stats()
	if int(prev.after.max_hp) - int(prev.before.max_hp) != 35: _fail("preview HP delta %s" % [prev])
	if actor.resources.maximum(&"hp") != hp_before: _fail("planning changed the actor")
	if not panel.remove_point("END") or not panel.add_point("END"): _fail("remove / re-add")
	if not panel.confirm(): _fail("confirm refused")
	if b.growth.attrs.permanent("END") != 15 or actor.resources.maximum(&"hp") != hp_before + 35:
		_fail("confirm did not raise max HP (%d -> %d)" % [hp_before, actor.resources.maximum(&"hp")])
	if not panel.pending().is_empty() or panel.confirm(): _fail("plan not cleared")
	panel.close()

	# Save holds the growth; carry takes it to the next step.
	if not flow.save_now(): _fail("save_now failed")
	var save: Dictionary = flow.read_save()
	if save.get("step") != "camp" or int(save.carry.growth.progression.get("level", 0)) != 2:
		_fail("save content %s" % [save])
	await flow.go_to(&"field")
	await _wait(0.2)
	var b2 := _growth()
	if b2 == null or b2.growth.level() != 2 or b2.growth.attrs.permanent("END") != 15:
		_fail("growth did not carry to the field")
	var field_actor := (current_scene.get("player") as Node).get_node("CombatActor") as CombatActor
	if field_actor.resources.maximum(&"hp") != hp_before + 35: _fail("field max HP not refreshed %d vs %d, derived %s" % [field_actor.resources.maximum(&"hp"), hp_before + 35, DerivedStats.calculate(field_actor.snapshot_attrs())])
	if flow.read_save().get("step") != "field": _fail("field checkpoint not saved")

	# Menu clears the carry; Continue restores the saved checkpoint.
	await flow.go_to(&"menu")
	await _wait(0.1)
	var cont := current_scene.find_child("Continue", true, false) as Button
	if cont == null or not cont.visible: _fail("menu has no Continue with a save")
	if not await flow.continue_game(): _fail("continue refused")
	await _wait(0.2)
	if flow.current != &"field" or _growth() == null or _growth().growth.level() != 2:
		_fail("continue did not restore the field with level 2")

	# A broken save is ignored.
	var f := FileAccess.open(flow.save_path, FileAccess.WRITE)
	f.store_string("{\"schema\": \"m1_save@1\", \"step\": \"nowhere\"")
	f.close()
	if flow.has_save(): _fail("broken save accepted")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(flow.save_path))
	await flow.go_to(&"menu")
	await _wait(0.1)
	cont = current_scene.find_child("Continue", true, false) as Button
	if cont == null or cont.visible: _fail("Continue shown without a save")
	_finish()


func _finish() -> void:
	quit(1 if _failed else 0)


func _fail(msg: String) -> void:
	_failed = true
	push_error("test_growth_save_c04: " + msg)
