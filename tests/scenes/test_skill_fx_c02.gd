## Headless C-02: skill/combo/burst presentation in the arena. Cues fire from data on skill_started,
## combos and hits; hit sounds are positional on the SFX bus; Thai exclamations on big hits; the
## burst cut-in pauses then resumes; comfort settings (cut-in off, slow motion off, reduce flash)
## are honoured; settings volume sliders drive the bus volume.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		arena.get_node(enemy_name).set("test_disable_ai", true)
	var fx: SkillFxPlayer = arena.get_node_or_null("SkillFx") as SkillFxPlayer
	var settings: GameSettings = root.get_node("Settings") as GameSettings
	if fx == null:
		_fail("SkillFx missing")
		_finish(arena)
		return
	var player: Node3D = arena.get_node("Player")
	var actor: CombatActor = player.get_node("CombatActor") as CombatActor
	var caster: SkillCaster = player.get_node("SkillCaster") as SkillCaster
	var bus: Node = root.get_node("CombatBus")
	var dummy: Node3D = arena.get_node("TrainingDummy")
	dummy.global_position = player.global_position + Vector3(0.0, 0.0, 1.0)
	settings.cut_in = true
	settings.slow_motion = true
	settings.reduce_flash = false

	# Basic attack: whoosh on windup, trail on active.
	fx.fired.clear()
	player.call("request_attack", &"atk_a")
	await physics_frame
	if not fx.fired.has([&"sfx", &"muay_punch_jab"]): _fail("jab windup played no whoosh: %s" % [fx.fired])
	await _wait_idle(actor)
	if not fx.fired.has([&"trail", &"muay_punch_jab"]): _fail("jab active drew no trail")

	# Skill: banner + zoom at windup; hit cues, positional hit sound on the SFX bus.
	fx.fired.clear()
	if caster.request_skill(1) != &"ok": _fail("skill 1 refused")
	await physics_frame
	for cue in [&"name_banner", &"camera_zoom"]:
		if not fx.fired.has([cue, &"warrior_swap_teeth"]): _fail("skill windup missing %s" % cue)
	var sounds: Array = []
	var watcher := func(n: Node) -> void:
		if n is AudioStreamPlayer3D: sounds.append(String((n as AudioStreamPlayer3D).bus))
	arena.get_tree().node_added.connect(watcher)
	await _wait_idle(actor)
	if not fx.fired.has([&"ring", &"warrior_swap_teeth"]): _fail("skill hit cues did not fire: %s" % [fx.fired])
	if sounds.is_empty(): _fail("no positional hit sound")
	elif sounds.any(func(b: String) -> bool: return b != "SFX"): _fail("hit sound not on the SFX bus: %s" % [sounds])

	# Exclamation on a big hit (forced critical through the event path).
	var ev := CombatEvent.new()
	ev.context = CombatContext.new()
	ev.context.attacker_id = &"player"
	ev.context.defender_id = &"training_dummy"
	ev.result = CombatResult.new()
	ev.result.hit = true
	ev.result.damage = 10
	ev.result.quality = &"critical"
	fx.fired.clear()
	bus.combat_event.emit(ev)
	var exclaimed := fx.fired.filter(func(f: Array) -> bool: return f[0] == &"exclaim")
	if exclaimed.is_empty(): _fail("no Thai exclamation on a critical hit")

	# Combo finisher cues.
	fx.fired.clear()
	bus.combo_triggered.emit(&"player", &"muay_monkey_sky")
	if not fx.fired.has([&"name_banner", &"muay_monkey_sky"]): _fail("combo banner missing")

	# Burst: cut-in pauses the tree, then the game resumes; gong is flat (not positional).
	var spirit: ClassResource = player.get_node("ClassResource").get("resource")
	spirit.restore(spirit.maximum)
	fx.fired.clear()
	if caster.request_burst() != &"ok": _fail("burst refused")
	await process_frame
	if not fx.fired.has([&"cut_in", &"warrior_burst_unbound"]): _fail("burst cut-in did not play")
	if not paused: _fail("cut-in did not pause the game")
	var waited := 0
	while paused and waited < 300:
		await process_frame
		waited += 1
	if paused: _fail("cut-in never resumed the game")
	await _wait_idle(actor)
	if not fx.fired.has([&"screen_flash", &"warrior_burst_unbound"]): _fail("burst active flash missing")
	if Engine.time_scale != 1.0:
		for _i in 30: await process_frame
	if Engine.time_scale != 1.0: _fail("time scale not restored (%f)" % Engine.time_scale)

	# Comfort settings: cut-in off -> banner instead, no pause; slow motion off -> no time_scale.
	settings.cut_in = false
	settings.slow_motion = false
	spirit.restore(spirit.maximum)
	fx.fired.clear()
	if caster.request_burst() != &"ok": _fail("burst refused (second)")
	await process_frame
	if paused: _fail("cut-in paused although disabled")
	if not fx.fired.has([&"cut_in_skipped", &"warrior_burst_unbound"]): _fail("disabled cut-in did not fall back")
	await _wait_idle(actor)
	if fx.fired.has([&"time_scale", &"warrior_burst_unbound"]): _fail("slow motion ran although disabled")

	# Reduce flash: the flash still fires but is far dimmer.
	settings.reduce_flash = true
	fx.play(&"warrior_burst_unbound", "active", player)
	var flash: ColorRect = null
	for n in fx.find_children("Flash", "ColorRect", true, false):
		flash = n
	if flash == null or flash.color.a > 0.1: _fail("reduce_flash did not dim the flash (%s)" % [flash.color.a if flash else "none"])

	# Volume slider -> bus volume.
	var menu := SettingsMenu.new()
	root.add_child(menu)
	menu.bind(settings)
	var slider: HSlider = menu.volume_sliders.get("SFX")
	if slider == null: _fail("no SFX volume slider")
	else:
		slider.value = 0.5
		var db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))
		if absf(db - linear_to_db(0.5)) > 0.01: _fail("SFX slider did not set bus volume (%f dB)" % db)
		if absf(settings.volume("SFX") - 0.5) > 0.001: _fail("settings did not keep SFX volume")
	menu.queue_free()
	settings.reset_to_defaults()
	settings.apply()
	_finish(arena)


func _wait_idle(actor: CombatActor) -> void:
	for _i in 400:
		if actor.get_action_phase() == &"idle":
			return
		await physics_frame
	_fail("actor never returned to idle")


func _finish(arena: Node) -> void:
	arena.queue_free()
	await process_frame
	if _failed:
		print("C-02 skill fx scene tests FAILED")
		quit(1)
	else:
		print("C-02 skill fx scene tests passed")
		quit(0)


func _fail(msg: String) -> void:
	_failed = true
	push_error(msg)
	print("FAIL: " + msg)
