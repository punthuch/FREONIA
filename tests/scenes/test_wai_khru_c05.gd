## Headless C-05: wai khru in the arena. Holding for ritual_sec gives the buff (HUD chips, aura, poise
## bonus, +damage on outgoing hits) and starts the cooldown; letting go, moving or a hit cancels it with
## no buff and no cooldown; the paper doll plays the wai_khru clip; toggle mode needs only one press.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _run() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	current_scene = arena
	await process_frame
	await physics_frame
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		arena.get_node(enemy_name).set("test_disable_ai", true)
	var player: Node = arena.get_node("Player")
	player.set("test_move_vector", Vector2.ZERO)
	var w := player.get_node_or_null("WaiKhru") as WaiKhruPerformer
	var hud: Node = arena.get_node("CombatHud")
	var actor := player.get_node("CombatActor") as CombatActor
	var bus: Node = root.get_node("CombatBus")
	if w == null or w.wai == null:
		_fail("WaiKhru performer missing")
		_finish(arena)
		return
	var visual: Node = player.get_node_or_null("MeshInstance3D/Visual")
	if visual == null or not visual.has_method("ritual"): _fail("player visual has no ritual clip")

	# Letting go early: cancelled, no buff, no cooldown.
	w.test_hold = true
	await _wait(0.5)
	if not w.wai.in_ritual(): _fail("holding did not start the ritual")
	if not hud.ritual_shown(): _fail("HUD hold bar not shown")
	if not w.is_aura_on(): _fail("aura not on during the ritual")
	if visual != null and (not visual.get("performing") or visual.current_clip() != &"wai_khru"):
		_fail("paper doll is not dancing (clip %s)" % visual.current_clip())
	w.test_hold = false
	await physics_frame
	await physics_frame
	if w.wai.in_ritual() or w.last_cancel != &"released" or w.wai.cooldown_left() > 0.0:
		_fail("release did not cancel cleanly (%s)" % w.last_cancel)
	if visual != null and visual.get("performing"): _fail("doll still dancing after cancel")

	# A hit cancels.
	w.test_hold = true
	await _wait(0.5)
	var ev := CombatEvent.new()
	ev.context = CombatContext.new()
	ev.context.attacker_id = &"soldier_spear"
	ev.context.defender_id = actor.actor_id
	ev.result = CombatResult.new()
	ev.result.hit = true
	bus.combat_event.emit(ev)
	if w.wai.in_ritual() or w.last_cancel != &"hit" or w.wai.buff_active(): _fail("hit did not cancel")
	w.test_hold = false
	await physics_frame

	# Moving cancels.
	w.test_hold = true
	await _wait(0.4)
	player.set("test_move_vector", Vector2(1, 0))
	await physics_frame
	await physics_frame
	if w.wai.in_ritual() or w.last_cancel != &"released": _fail("moving did not cancel")
	player.set("test_move_vector", Vector2.ZERO)
	w.test_hold = false
	await physics_frame

	# Full hold: buff, chips, poise bonus, damage on outgoing hits, cooldown.
	w.test_hold = true
	await _wait(w.wai.ritual_sec + 0.3)
	if not w.wai.buff_active(): _fail("full hold gave no buff")
	if absf(w.wai.buff_left() - w.wai.duration_sec) > 1.0: _fail("buff length %.1f" % w.wai.buff_left())
	if w.wai.cooldown_left() <= 0.0: _fail("cooldown did not start")
	if not (&"khwan" in hud.buff_ids() and &"samadhi" in hud.buff_ids()): _fail("buff chips missing: %s" % [hud.buff_ids()])
	if not hud.buff_text(&"khwan").contains("5"): _fail("khwan chip text %s" % hud.buff_text(&"khwan"))
	if not w.is_aura_on(): _fail("aura off while buffed")
	if hud.ritual_shown(): _fail("hold bar still shown")
	var ctx := CombatContext.new()
	actor.context_hook.call(ctx)
	if absf(ctx.attacker_damage_mult - (1.0 + w.wai.damage_pct)) > 1e-6: _fail("damage mult %f" % ctx.attacker_damage_mult)
	if (actor.poise as PoiseTracker).get("bonus") != null and int(actor.poise.get("bonus")) != w.wai.poise_bonus:
		_fail("poise bonus not applied")
	# Holding again during cooldown does nothing.
	await physics_frame
	if w.wai.in_ritual(): _fail("started again during the buff / cooldown")
	w.test_hold = false
	await physics_frame
	w.wai.tick(w.wai.duration_sec + 0.1)
	await physics_frame
	if w.wai.buff_active() or &"khwan" in hud.buff_ids(): _fail("buff chips not cleared at the end")
	if not &"wai_cooldown" in hud.buff_ids(): _fail("cooldown chip missing")
	var ctx2 := CombatContext.new()
	actor.context_hook.call(ctx2)
	if ctx2.attacker_damage_mult != 1.0: _fail("damage bonus after the buff")
	w.wai.tick(w.wai.cooldown_sec)
	await physics_frame
	if &"wai_cooldown" in hud.buff_ids() or not w.wai.can_start(): _fail("cooldown did not end")

	# Toggle mode: one press starts it and it runs without holding.
	var settings: Node = root.get_node("Settings")
	var ht: HoldToggle = settings.get("hold_toggle")
	ht.set_mode(&"wai_khru", true)
	w.test_hold = true
	await physics_frame
	w.test_hold = false
	await _wait(1.0)
	if not w.wai.in_ritual(): _fail("toggle mode: ritual stopped after letting go")
	await _wait(w.wai.ritual_sec)
	if not w.wai.buff_active(): _fail("toggle mode: no buff")
	ht.set_mode(&"wai_khru", false)
	_finish(arena)


func _finish(arena: Node) -> void:
	arena.queue_free()
	await process_frame
	quit(1 if _failed else 0)


func _fail(msg: String) -> void:
	_failed = true
	push_error("test_wai_khru_c05: " + msg)
