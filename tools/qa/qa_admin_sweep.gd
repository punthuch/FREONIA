## QA sweep of the admin test room (not a unit test; run by hand, prints a report).
##   godot --path . --fixed-fps 60 --script res://tools/qa/qa_admin_sweep.gd          (headless works too)
## Drives every wardrobe slot/tier/dye/fashion/hide/appearance/outfit, every attack/combo/dodge/guard
## against the spear soldier, every clip in 8 directions with frame steps, a slow 360° turn (flicker),
## every effect button (and leftovers), and samples FPS / memory. Lines starting "ISSUE" are findings.
extends SceneTree

var sb: AdminSandbox
var issues := 0
var events := []

func issue(text: String) -> void:
	issues += 1
	print("ISSUE ", text)

func note(text: String) -> void:
	print("  ", text)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	sb = (load("res://scenes/admin/admin_sandbox.tscn") as PackedScene).instantiate() as AdminSandbox
	root.add_child(sb)
	await _frames(10)
	var bus := root.get_node_or_null("CombatBus")
	bus.combat_event.connect(func(e: Object) -> void: events.append(e))
	await _wardrobe()
	await _combat()
	await _animation()
	await _effects()
	await _perf()
	print("QA sweep done, issues: ", issues)
	quit(0)

# --- Wardrobe -------------------------------------------------------------------------------------

func _wardrobe() -> void:
	print("== Wardrobe")
	var eq: PlayerEquipment = sb.player.get_node("PlayerEquipment")
	var panel: EquipmentPanel = sb.arena.get_node("MenuLayer/EquipmentPanel")
	var ev: Node = sb.visual().equipment_visuals()
	var shown: Array = ev.call("list_slots")
	note("renderer draws slots %s" % [shown])
	var count := 0
	for slot in PlayerEquipment.GEAR_SLOTS:
		for id in eq.items_for(slot):
			count += 1
			if not panel.choose(slot, id) or eq.equipped(slot) != id:
				issue("wardrobe: cannot wear %s in %s" % [id, slot])
			elif shown.has(slot) and ev.call("get_piece", slot) != ev.call("art_look", eq.inventory.look_of(id)):
				issue("wardrobe: %s shows %s for %s (drawn tier %s)" % [slot, ev.call("get_piece", slot), eq.inventory.look_of(id), ev.call("art_look", eq.inventory.look_of(id))])
		if not panel.choose(slot, &"") or eq.equipped(slot) != &"":
			issue("wardrobe: cannot empty " + slot)
	note("%d gear items worn one by one" % count)
	for id in eq.items_for(&"hands"):
		if not panel.choose(&"hands", id):
			issue("weapon: cannot hold " + id)
		elif ev.call("get_weapon") != id:
			issue("weapon: renderer shows %s for %s" % [ev.call("get_weapon"), id])
	for main in eq.items_for(&"hands"):
		panel.choose(&"hands", main)
		for off in eq.items_for(&"offhand"):
			var ok := panel.choose(&"offhand", off)
			var two := eq.inventory.is_two_handed(main)
			if ok == two:
				issue("off-hand: %s with %s gave %s" % [off, main, ok])
		panel.choose(&"offhand", &"")
	# Looks
	var w := eq.wardrobe
	panel.wear_set_index(9)
	for slot in w.slots:
		for look in eq.set_ids():
			if not panel.choose_fashion(slot, look):
				issue("fashion: %s %s refused" % [slot, look])
		if shown.has(slot) and ev.call("get_piece", slot) != ev.call("art_look", eq.set_ids()[-1]):
			issue("fashion: %s shows %s" % [slot, ev.call("get_piece", slot)])
		panel.choose_fashion(slot, &"")
		panel.set_hidden(slot, true)
		if shown.has(slot) and ev.call("get_piece", slot) != &"":
			issue("hide: %s still shows %s" % [slot, ev.call("get_piece", slot)])
		panel.set_hidden(slot, false)
		for ch in w.channels:
			panel.set_dye_channel(ch)
			for col in w.palette:
				if not panel.choose_dye(slot, StringName(col)):
					issue("dye: %s %s %s refused" % [slot, ch, col])
			panel.choose_dye(slot, &"")
	for key in w.options:
		for id in w.options[key]:
			if not panel.choose_appearance(key, StringName(id)):
				issue("appearance: %s %s refused" % [key, id])
	note("appearance ids are not drawn by the 2D renderer yet (set_appearance returns false)")
	for i in w.max_outfits:
		panel.wear_set_index(i)
		panel.choose_dye(&"top", &"jade")
		if not panel.save_outfit(i):
			issue("outfit %d: save failed" % i)
	for i in w.max_outfits:
		if not panel.wear_outfit(i) or eq.equipped(&"top") != eq.items_for(&"top")[i]:
			issue("outfit %d: wear gave top %s" % [i, eq.equipped(&"top")])
	# Change clothes during an attack.
	sb.attack(&"atk_b")
	await _frames(4)
	panel.wear_set_index(2)
	await _frames(60)
	if eq.equipped(&"top") != &"warrior_30_top":
		issue("change during an attack failed")
	panel.wear_set_index(9)
	panel.choose(&"hands", &"sword_single")

# --- Combat ---------------------------------------------------------------------------------------

func _combat() -> void:
	print("== Combat")
	sb.revive_all()
	var a := sb.actor(sb.player)
	sb.endless_sta = true
	sb.god_mode = true
	for family in AdminSandbox.FAMILIES:
		await _frames(60)
		if not sb.attack(family):
			issue("attack %s did not start from idle" % family)
	for id in sb.combos:
		await _frames(90)
		var ok: bool = await sb.play_combo(id)
		if not ok:
			issue("combo %s: sequence stalled or the game did not report the combo" % id)
		else:
			note("combo %s reported by the game" % id)
		await _frames(30)
	await _frames(60)
	if not sb.dodge():
		issue("dodge did not start")
	await _frames(60)
	# Guard against the spear soldier for 10 s: count blocks and parries.
	var soldier := sb.arena.get_node_or_null("SoldierSpear") as Node3D
	if soldier == null:
		issue("no spear soldier in the room")
		return
	sb.face(-1)
	sb.player.global_position = soldier.global_position + Vector3(0, 0, 1.4)
	sb.player.set("test_aim_point", soldier.global_position)
	events.clear()
	sb.set_guard(true)
	await _frames(600)
	sb.set_guard(false)
	var on_player := events.filter(func(e: Object) -> bool: return e.context.defender_id == &"player")
	var parried := on_player.filter(func(e: Object) -> bool: return e.result.parried).size()
	note("10 s guarding next to the soldier: %d hits on the player, %d parried" % [on_player.size(), parried])
	if on_player.is_empty():
		issue("spear soldier never attacked the guarding player in 10 s")
	# Timed parry: release guard when the soldier winds up, press it again 5 frames before the
	# strike (windup length from the action row), inside the parry window.
	events.clear()
	sb.set_guard(false)
	var sa := sb.actor(soldier)
	var timed := func(_id: StringName, action: StringName, phase: StringName) -> void:
		if phase != &"windup":
			return
		sb.set_guard(false)
		var row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/actions/%s.json" % action))
		var wait := maxi(1, roundi(float(row.windup) * 60.0) - 5)
		for _i in wait:
			await physics_frame
		sb.set_guard(true)
		await physics_frame
		if not sb.actor(sb.player).in_parry_window():
			note("guard press refused: player %s %s" % [sb.actor(sb.player).get_current_action_id(), sb.actor(sb.player).get_action_phase()])
	sa.action_phase_changed.connect(timed)
	await _frames(600)
	sa.action_phase_changed.disconnect(timed)
	sb.set_guard(false)
	# Only the soldier's strikes count (the training dummy also hits back; the first strike may already
	# be winding up before the timing hook is connected).
	on_player = events.filter(func(e: Object) -> bool: return e.context.defender_id == &"player" and e.context.attacker_id == &"soldier_spear").slice(1)
	parried = on_player.filter(func(e: Object) -> bool: return e.result.parried).size()
	for e in on_player:
		if not e.result.parried:
			note("not parried: state %s" % e.context.defense_state)
	note("10 s timed guard presses: %d hits on the player, %d parried" % [on_player.size(), parried])
	if parried < on_player.size():
		issue("timed guard presses missed %d parries" % (on_player.size() - parried))
	if parried == 0:
		issue("no parry from a guard press timed to the spear strike")
	sb.player.set("test_aim_point", null)
	sb.god_mode = false
	if a.resources.dead:
		issue("player died with god mode on")

# --- Animation ------------------------------------------------------------------------------------

func _animation() -> void:
	print("== Animation")
	var doll := (sb.visual().model as PaperDollModel).doll
	for clip in AdminSandbox.CLIPS:
		for sector in 8:
			sb.face(sector)
			await _frames(30)
			if not sb.preview_clip(clip, 0.1, true):
				issue("clip %s missing" % clip)
				continue
			var want: Array = PaperDoll2D.view_of_sector(sector)
			if doll.view != want[0] or doll.mirrored != want[1]:
				issue("%s dir %d shows %s%s" % [clip, sector, doll.view, " mirrored" if doll.mirrored else ""])
			var player := sb.visual().model.get_node("AnimationPlayer") as AnimationPlayer
			var frames := int(player.current_animation_length * 60.0)
			for f in frames:
				sb.preview_step(1)
				await process_frame
				for bone in doll.find_children("*", "Bone2D", true, false):
					var b := bone as Bone2D
					if not b.global_position.is_finite() or b.global_position.distance_to(Vector2(256, 256)) > 600.0:
						issue("%s dir %d frame %d: bone %s off canvas %s" % [clip, sector, f, b.name, b.global_position])
						break
	sb.end_preview()
	# Slow 360° turn: count view changes (8 expected) and back-and-forth flips (0 expected).
	var changes := 0
	var flips := 0
	var history: Array = []
	sb.face(-1)
	var cam_yaw := PaperDollModel.yaw_of(sb.camera.global_basis)
	for deg in 721:
		var yaw := deg_to_rad(cam_yaw + deg * 0.5)
		sb.player.set("test_aim_point", sb.player.global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * 5.0)
		await physics_frame
		await process_frame
		var key := "%s%s" % [doll.view, doll.mirrored]
		if history.is_empty() or history[-1] != key:
			if history.size() >= 2 and history[-2] == key:
				flips += 1
			history.append(key)
			changes += 1
	note("slow full turn: %d view changes, %d flip-backs" % [changes - 1, flips])
	if flips > 0:
		issue("view flickers back and forth during a slow turn (%d)" % flips)
	sb.player.set("test_aim_point", null)

# --- Effects --------------------------------------------------------------------------------------

func _effects() -> void:
	print("== Effects")
	var panel := sb.panel
	var before := sb.fx.get_child_count()
	var buttons := panel.find_children("*", "Button", true, false).filter(func(b: Node) -> bool:
		return String(b.name).begins_with("Fx") or String(b.name).begins_with("El_") or String(b.name).begins_with("Re_") or String(b.name).begins_with("St_"))
	note("%d effect buttons" % buttons.size())
	for b in buttons:
		(b as Button).pressed.emit()
		await process_frame
	var fired := sb.fx.fired.size()
	if fired < buttons.size():
		issue("only %d effects logged for %d buttons" % [fired, buttons.size()])
	# Quiet the room so only the buttons' effects are measured (combat hits add their own sparks/shake).
	var held := []
	for e in sb.arena.get_tree().get_nodes_in_group(&"enemy"):
		if "test_disable_ai" in e and not e.test_disable_ai:
			e.test_disable_ai = true
			held.append(e)
	await _frames(60 * 11)
	for e in held:
		if is_instance_valid(e):
			e.test_disable_ai = false
	var after := sb.fx.get_child_count()
	var markers := sb.dummy.find_children("Status_*", "", true, false).size()
	note("effect nodes before %d, 11 s after %d; status markers left %d" % [before, after, markers])
	if after > before or markers > 0:
		issue("effects not cleaned up after 11 s (%d nodes, %d markers)" % [after - before, markers])
	if sb.camera.h_offset != 0.0 or sb.camera.v_offset != 0.0:
		issue("camera left shaken")
	var hs := sb.arena.get_node_or_null("HitStop")
	if hs != null and hs.call("is_active"):
		issue("hit-stop stuck on")

# --- Performance ----------------------------------------------------------------------------------

func _perf() -> void:
	print("== Performance")
	sb.set_hitboxes(true)
	sb.spawn_soldier()
	sb.spawn_soldier()
	var t0 := Time.get_ticks_usec()
	var n := 0
	while Time.get_ticks_usec() - t0 < 3_000_000:
		if n % 20 == 0:
			sb.fx.hit(sb.target_point(), &"fire", true)
		await process_frame
		n += 1
	var secs := (Time.get_ticks_usec() - t0) / 1_000_000.0
	note("frames %d in %.1f s = %.0f FPS (hitboxes, 3 soldiers, effects; uncapped)" % [n, secs, n / secs])
	note("objects %d, static memory %.1f MB, video memory %.1f MB" % [Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	sb.set_hitboxes(false)
