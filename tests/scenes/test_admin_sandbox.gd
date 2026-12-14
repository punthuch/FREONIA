## Admin test room: the scene loads the arena with the 2D warrior and the panel; attacks, a combo, clip
## preview with frame step and 8 directions, cheats, hitbox view, effects and auto effects on hits.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	var sb := (load("res://scenes/admin/admin_sandbox.tscn") as PackedScene).instantiate() as AdminSandbox
	root.add_child(sb)
	await _frames(5)
	var panel: AdminPanel = sb.panel
	_check(sb.arena != null and sb.player != null and panel != null and panel.tabs.get_tab_count() == 4, "room, player and 4 tabs")
	_check(sb.visual().model is PaperDollModel, "real 2D warrior")
	_check(sb.arena.get_node("MenuLayer/EquipmentPanel").visible, "wardrobe open")
	_check(sb.combos.size() == 4 and sb.reactions.size() == 7 and sb.statuses.size() == 12, "data loaded")
	for name in ["Attack_atk_a", "Combo_muay_naga_tail", "Clip_walk", "Dir_4", "God", "Hitboxes", "FxParry", "Re_reaction_magma", "St_burn"]:
		_check(panel.find_child(name, true, false) != null, "button " + name)

	# Attacks and a combo through the real player.
	var a := sb.actor(sb.player)
	_check(sb.attack(&"atk_a") and a.get_current_action_id() == &"muay_punch_jab", "jab starts")
	await _frames(90)
	var combo_ok: bool = await sb.play_combo("muay_naga_tail")
	_check(combo_ok, "combo sequence plays")
	await _frames(90)

	# Cheats: stamina refills, god mode keeps HP, time scale.
	a.resources.spend(&"sta", 30)
	sb.endless_sta = true
	await _frames(2)
	_check(a.resources.current(&"sta") == a.resources.maximum(&"sta"), "endless stamina")
	sb.god_mode = true
	a.resources.take_damage(50)
	await _frames(2)
	_check(a.resources.current(&"hp") == a.resources.maximum(&"hp"), "god mode")
	sb.set_time_scale(0.25)
	_check(is_equal_approx(Engine.time_scale, 0.25), "slow motion")
	sb.set_time_scale(1.0)

	# Animation preview: clip, frame step, loop, 8 directions, back to auto.
	_check(sb.preview_clip(&"active", 0.5, true), "preview strike")
	var player := sb.visual().model.get_node("AnimationPlayer") as AnimationPlayer
	_check(player.current_animation == &"active" and is_equal_approx(player.speed_scale, 0.5), "clip at half speed")
	var t1 := sb.preview_step(3)
	var t2 := sb.preview_step(-1)
	_check(is_equal_approx(t1, 3.0 / 60.0) and is_equal_approx(t2, 2.0 / 60.0) and player.speed_scale == 0.0, "frame step")
	var doll := (sb.visual().model as PaperDollModel).doll
	for sector in 8:
		sb.face(sector)
		await _frames(40)
		var want: Array = PaperDoll2D.view_of_sector(sector)
		_check(doll.view == want[0] and doll.mirrored == want[1], "direction %d shows %s" % [sector, want])
	sb.face(-1)
	sb.end_preview()
	_check(not sb.visual().preview, "auto clips again")

	# Overlays.
	sb.set_hitboxes(true)
	await _frames(2)
	_check(sb.arena.find_children("HitboxView", "MeshInstance3D", true, false).size() >= 3, "hitbox views drawn")
	sb.set_hitboxes(false)

	# Effects: each button fires its effect; reactions add their status marker.
	sb.fx.fired.clear()
	for name in ["FxHit", "FxCrit", "FxParry", "FxShake", "FxHitStop", "El_fire", "Re_reaction_magma", "St_burn"]:
		(panel.find_child(name, true, false) as Button).pressed.emit()
	var kinds: Array = sb.fx.fired.map(func(f: Array) -> StringName: return f[0])
	for k in [&"hit", &"parry", &"shake", &"hit_stop", &"element", &"reaction", &"status"]:
		_check(kinds.has(k), "effect " + String(k))
	_check(sb.dummy.find_child("Status_armor_break", true, false) != null and sb.dummy.find_child("Status_burn", true, false) != null, "status markers on the dummy")

	# Auto effects when a real hit lands.
	sb.fx.fired.clear()
	sb.revive_all()
	sb.face(-1)
	sb.player.global_position = sb.dummy.global_position + Vector3(0, 0, 1.0)
	sb.player.set("test_aim_point", sb.dummy.global_position)
	await _frames(10)
	sb.attack(&"atk_a")
	await _frames(60)
	_check(sb.fx.fired.any(func(f: Array) -> bool: return f[0] in [&"hit", &"parry"]), "auto effect on a real hit")

	# Defeat plays the held fall clip; revive gives the clip back.
	sb.god_mode = false
	a.resources.take_damage(100000)
	await _frames(3)
	var anim := sb.visual().model.get_node("AnimationPlayer") as AnimationPlayer
	_check(a.resources.dead and sb.visual().fallen and anim.current_animation == &"fall", "defeat plays fall")
	sb.revive_all()
	await _frames(3)
	_check(not sb.visual().fallen and anim.current_animation != &"fall", "revive stands back up (dead %s fallen %s clip %s action %s)" % [a.resources.dead, sb.visual().fallen, anim.current_animation, sb.visual()._action_clip])
	sb.visual().talk(true)
	await _frames(3)
	_check(anim.current_animation == &"talk", "talk clip")
	sb.visual().talk(false)

	var spawned := sb.spawn_soldier()
	_check(spawned != null and sb.actor(spawned).actor_id == &"soldier_spear_1", "spawned soldier")
	sb.queue_free()
	await _frames(2)
	print("Admin sandbox tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)
