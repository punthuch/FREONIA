## WP-A.2s: paper-doll renderer. View choice for 8 directions and camera yaw, pieces from files (missing =
## nothing), dye mask, weapon, clips driven through the AnimationPlayer, and the WP-A.2c visuals API.
extends SceneTree

const Fixture = preload("res://tests/scenes/fixtures/paperdoll_fixture.gd")
const ROOT := "user://wpa2s_art/warrior"
const WEAPONS := "user://wpa2s_art/weapons"
const ROOT_SIMPLE := "user://wpa2s_art/dummy"
const Arena := preload("res://scenes/arena/arena_grey.gd")

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# 8 sectors: 0 = facing away (n), 180 = facing the camera (s), +90 = screen-left (mirrored e).
	var expect := {0: [&"n", false], 45: [&"ne", true], 90: [&"e", true], 135: [&"se", true], 180: [&"s", false],
		225: [&"se", false], 270: [&"e", false], 315: [&"ne", false], -90: [&"e", false], 359: [&"n", false], 22: [&"n", false], 23: [&"ne", true]}
	for deg in expect:
		_check(PaperDoll2D.view_for(deg) == expect[deg], "view for %d" % deg)

	var live := PaperDollModel.new()
	root.add_child(live)
	await process_frame
	var live_ev := live.get_node("EquipmentVisuals") as PaperDollEquipmentVisuals
	for tier in range(10, 101, 10):
		var look := StringName("warrior_%d" % tier)
		_check(live_ev.set_piece(&"head", look) and live_ev.get_piece(&"head") == look, "helmet tier")
		for hv in ["s", "se", "e", "ne", "n"]:
			_check(FileAccess.file_exists("res://assets/paperdoll/warrior/pieces/%s/head/%s/head_mask.png" % [look, hv]), "hat dye mask %s %s" % [look, hv])
		for v in [&"s", &"se", &"e", &"ne", &"n"]:
			live.doll.set_view(v, false)
			_check(live.doll.sprite(v, &"head", "head") != null and live.doll.sprite(v, &"hair", "head") != null and live.doll.sprite(v, &"hair", "head").region_enabled, "hat crops the hair %s" % v)
	live_ev.set_piece(&"head", &"")
	_check(not live.doll.sprite(&"s", &"hair", "head").region_enabled, "uncover hair")
	# C-17: the head is built from swappable parts, coloured by dye.
	for slot in [&"face", &"eyes", &"mouth", &"hair"]:
		_check(live.doll.face_parts(slot).size() >= 4 and live.doll.sprite(&"s", slot, "head") != null, "head part %s drawn" % slot)
	_check(live.doll.face_part(&"hair") == &"hair_undercut" and live.doll.face_part(&"face") == &"face_round", "default head is the reference look")
	_check(live.doll.set_face_part(&"hair", &"hair_long") and live.doll.face_part(&"hair") == &"hair_long", "hair style swaps")
	_check(not live.doll.set_face_part(&"hair", &"no_such_hair") and live.doll.face_part(&"hair") == &"hair_long", "unknown hair ignored")
	_check(live_ev.list_appearance(&"hair_style").size() == 5 and live_ev.set_appearance(&"hair_style", &"hair_undercut") and live.doll.face_part(&"hair") == &"hair_undercut", "appearance: hair style")
	_check(live_ev.set_appearance(&"eye_shape", &"eyes_sharp") and live.doll.face_part(&"eyes") == &"eyes_sharp", "appearance: eye shape")
	_check(live_ev.set_appearance(&"skin", &"skin_6") and live.doll.sprite(&"s", &"body", "torso").material != null, "appearance: skin tone dyes the body")
	_check(live_ev.set_appearance(&"hair_color", live_ev.list_appearance(&"hair_color")[3]), "appearance: hair colour")
	_check(live_ev.set_appearance(&"eyes", &"jade"), "appearance: eye colour")
	_check(not live_ev.set_appearance(&"hair_style", &"no_such_hair"), "appearance: unknown id refused")
	live.queue_free()
	Fixture.write(ROOT, WEAPONS)
	var model := PaperDollModel.new()
	model.art_root = ROOT
	model.weapons_root = WEAPONS
	root.add_child(model)
	await process_frame
	var doll := model.doll
	var ev := model.get_node("EquipmentVisuals")
	_check(doll.has_art() and doll.views().size() == 5, "5 drawn views loaded")
	_check(Array(ev.list_slots()) == [&"top", &"bottom", &"cape"], "spike slots")
	_check(Array(ev.list_looks()) == [&"warrior_10", &"warrior_100"] and Array(ev.list_weapons()) == [&"sword_single"], "looks and weapons from folders %s %s" % [ev.list_looks(), ev.list_weapons()])
	_check(doll.sprite(&"s", &"body", "head") != null and doll.sprite(&"s", &"top", "chest") == null, "bare body")

	# View follows facing relative to the camera yaw.
	model.camera_yaw_override = 0.0
	for deg in [0, 45, 90, 135, 180, 225, 270, 315]:
		model.rotation_degrees.y = deg
		await process_frame
		var want: Array = PaperDoll2D.view_for(deg)
		_check(doll.view == want[0] and doll.mirrored == want[1], "facing %d" % deg)
	model.rotation_degrees.y = 180
	model.camera_yaw_override = 90.0
	await process_frame
	_check(doll.view == &"e" and doll.mirrored, "camera turn changes the view")
	_check(doll.get_node("Flip").scale.x == -1.0, "mirror flips the canvas")

	# Pieces, missing files, weapon.
	var events: Array = []
	ev.visuals_changed.connect(func(slot: StringName, id: StringName) -> void: events.append([slot, id]))
	_check(ev.set_piece(&"top", &"warrior_100") and doll.sprite(&"e", &"top", "chest") != null, "top 100 drawn")
	_check(ev.set_piece(&"cape", &"warrior_10") and doll.sprite(&"e", &"cape", "cape_1") == null, "missing cape file draws nothing")
	_check(ev.set_piece(&"cape", &"warrior_100") and doll.sprite(&"s", &"cape", "cape_2") != null, "cape 100 drawn")
	_check(ev.set_piece(&"top", &"warrior_10") and doll.sprite(&"s", &"top", "chest").texture != null, "swap top tier")
	_check(not ev.set_piece(&"head_1", &"warrior_10") and not ev.set_piece(&"top", &"mystic_10") and not ev.set_piece(&"top", &"warrior"), "unknown slot or look refused")
	# Tiers without art show the nearest drawn tier at or below (else the lowest above), never the old piece.
	_check(ev.art_look(&"warrior_55") == &"warrior_10" and ev.art_look(&"warrior_100") == &"warrior_100" and ev.art_look(&"warrior_5") == &"warrior_10", "art tier fallback")
	ev.set_piece(&"top", &"warrior_100")
	_check(ev.set_piece(&"top", &"warrior_40") and ev.get_piece(&"top") == &"warrior_10", "tier 40 shows tier 10 art, not the previous 100")
	ev.set_piece(&"top", &"warrior_10")
	_check(ev.set_piece(&"top", &"") and doll.sprite(&"s", &"top", "chest") == null, "empty top")
	_check(ev.set_weapon(&"sword_single") and doll.sprite(&"s", &"weapon", "hand_r") != null, "weapon")
	_check(ev.set_weapon(&"hand_wraps_basic") and doll.sprite(&"s", &"weapon", "hand_r") == null and ev.get_weapon() == &"hand_wraps_basic", "a weapon without art clears the sword")
	_check(ev.set_weapon(&"sword_single") and ev.set_weapon(&"") and doll.sprite(&"e", &"weapon", "hand_r") == null, "empty hand clears the sword")
	_check(ev.set_weapon(&"sword_single"), "sword again")
	_check(ev.set_outfit(&"warrior_100") and ev.get_outfit() == &"warrior_100", "outfit")
	_check(events.has([&"top", &"warrior_100"]) and events.has([&"weapon", &"sword_single"]), "visuals_changed")
	var hand_r: Node = doll.sprite(&"s", &"weapon", "hand_r").get_parent()
	_check(hand_r.name == "hand_r", "weapon rides hand_r")

	# Dye: mask on top pieces; colour reaches the shader.
	var top_chest := doll.sprite(&"s", &"top", "chest")
	var mat := top_chest.material as ShaderMaterial
	_check(mat.get_shader_parameter("has_mask") == true, "top has a dye mask")
	_check(ev.set_dye(&"top", &"primary", Color(0.2, 0.6, 0.4)) and mat.get_shader_parameter("primary") == Color(0.2, 0.6, 0.4), "dye primary")
	_check(not ev.set_dye(&"top", &"glow", Color.RED) and not ev.set_dye(&"head_1", &"primary", Color.RED), "bad dye refused")
	var bottom_mat := doll.sprite(&"s", &"bottom", "hips").material as ShaderMaterial
	_check(bottom_mat.get_shader_parameter("has_mask") == false, "bottom without a mask")

	# Clips: the AnimationPlayer drives the doll and the pose moves bones.
	var player := model.get_node("AnimationPlayer") as AnimationPlayer
	for clip in ["idle", "walk", "run", "windup", "active", "recovery", "dodge", "hit"]:
		_check(player.has_animation(clip), "clip " + clip)
	model.camera_yaw_override = 0.0
	model.rotation_degrees.y = 270
	await process_frame
	player.play("walk")
	player.seek(0.2, true)
	await process_frame
	var thigh: Bone2D = doll.get_node("Flip/View_e/Skeleton/hips/thigh_l")
	_check(doll.clip == &"walk" and absf(thigh.rotation - thigh.rest.get_rotation()) > 0.1, "walk swings the legs")
	player.play("active")
	player.seek(0.29, true)
	await process_frame
	var arm: Bone2D = doll.get_node("Flip/View_e/Skeleton/hips/torso/chest/upper_arm_r")
	var hand: Bone2D = arm.get_node("forearm_r/hand_r")
	_check(doll.clip == &"active" and arm.rotation < arm.rest.get_rotation() - 0.5, "punch swings the arm forward (negative rotation)")
	var fist := hand.global_position
	var shoulder := arm.global_position
	_check(fist.x > shoulder.x + 30.0, "view e punches to screen-right")
	_check(hand.position == hand.rest.origin, "the hand stays on the forearm")
	player.play("windup")
	player.seek(0.29, true)
	await process_frame
	_check(arm.rotation > arm.rest.get_rotation() + 0.3, "windup pulls the arm back")

	# Hysteresis: the view holds until 8° past a sector edge.
	_check(PaperDoll2D.sector_for(25.0) == 1 and PaperDoll2D.sector_for(25.0, 0) == 0 and PaperDoll2D.sector_for(31.0, 0) == 1, "sector hysteresis")
	_check(PaperDoll2D.sector_for(-25.0, 0) == 0 and PaperDoll2D.sector_for(-31.0, 0) == 7 and PaperDoll2D.sector_for(200.0, 4) == 4, "hysteresis both ways")
	player.play("idle")
	model.camera_yaw_override = 0.0
	model.rotation_degrees.y = 10
	await process_frame
	_check(doll.view == &"n", "start n")
	for deg in [21, 24, 27, 29, 26, 23]:
		model.rotation_degrees.y = deg
		await process_frame
		_check(doll.view == &"n", "no flicker at %d" % deg)
	model.rotation_degrees.y = 32
	await process_frame
	_check(doll.view == &"ne" and doll.mirrored, "changes past the margin")
	model.rotation_degrees.y = 18
	await process_frame
	_check(doll.view == &"ne", "and holds on the way back")
	_check(model.sprite.texture == model.viewport.get_texture() and is_equal_approx(model.sprite.pixel_size, 1.0 / 256.0), "billboard shows the viewport")

	# Parts are trimmed to their drawn pixels; the offset keeps them in place on the canvas.
	var chest := doll.sprite(&"s", &"body", "chest")
	_check(chest.texture.get_width() < 100 and chest.texture.get_height() < 100, "trimmed part")
	_check(chest.offset == Vector2(256 - 56 / 2, 260) - Vector2(256, 260), "trimmed offset keeps the canvas position")
	_check(doll.loaded_texture_bytes() < 2 * 1024 * 1024, "parts use little video memory")

	# Blob shadow: an ellipse on the ground under the feet. Dye shader reads COLOR once (no double texture).
	var sh := model.shadow
	_check(sh != null and sh.visible and (sh.mesh as PlaneMesh).size.x > (sh.mesh as PlaneMesh).size.y, "elliptical shadow")
	_check(absf(sh.position.y) < 0.05 and sh.position.x == 0.0 and sh.position.z == 0.0, "shadow at the feet")
	var code := (load("res://game/visual/paperdoll/paperdoll_dye.gdshader") as Shader).code
	_check(code.find("vec4 c = COLOR;") >= 0 and code.find("texture(TEXTURE") < 0 and code.find("COLOR = c;") >= 0, "dye shader uses COLOR once")

	# WP-A.2s-r1: mirrored views with their own sword art hold it in hand_l (same anatomical hand), drawn
	# just before the hand; a mirrored view without art keeps hand_r. The strike uses the sword arm.
	player.play("idle")
	ev.set_weapon(&"sword_single")
	doll.set_view(&"se", true)
	_check(doll.weapon_hand(&"se", true) == "hand_l" and doll.sprite(&"se", &"weapon", "hand_l") != null and doll.sprite(&"se", &"weapon", "hand_r") == null, "mirrored se: sword in hand_l")
	var lw := doll.sprite(&"se", &"weapon", "hand_l")
	var lh := doll.sprite(&"se", &"body", "hand_l")
	_check(lw != null and lh != null and lw.z_index == lh.z_index and lw.get_index() < lh.get_index(), "left sword layered just under the left hand")
	_check(lw != null and lw.offset == Vector2(294, 220) - Vector2(298, 300), "left sword placed from pre-mirror canvas coords")
	doll.set_view(&"se", false)
	_check(doll.sprite(&"se", &"weapon", "hand_r") != null and doll.sprite(&"se", &"weapon", "hand_l") == null, "unmirrored se: sword back in hand_r")
	doll.set_view(&"ne", true)
	_check(doll.weapon_hand(&"ne", true) == "hand_r" and doll.sprite(&"ne", &"weapon", "hand_r") != null, "mirrored ne without art keeps hand_r")
	ev.set_weapon(&"")
	doll.set_view(&"e", true)
	_check(doll.sprite(&"e", &"weapon", "hand_l") == null and doll.sprite(&"e", &"weapon", "hand_r") == null, "no weapon: nothing in either hand")
	ev.set_weapon(&"sword_single")
	_check(doll.sprite(&"e", &"weapon", "hand_l") != null, "weapon change reaches the mirrored view")
	model.camera_yaw_override = 0.0
	model.rotation_degrees.y = 90
	player.play("active")
	player.seek(0.29, true)
	await process_frame
	var arm_l: Bone2D = doll.get_node("Flip/View_e/Skeleton/hips/torso/chest/upper_arm_l")
	var arm_r: Bone2D = doll.get_node("Flip/View_e/Skeleton/hips/torso/chest/upper_arm_r")
	_check(doll.view == &"e" and doll.mirrored and arm_l.rotation < arm_l.rest.get_rotation() - 0.5 and is_equal_approx(arm_r.rotation, arm_r.rest.get_rotation()), "mirrored strike with the sword arm")

	# Dodge pose (WP-A.2s-r1): crouch, lean, bent knees, arms up; feet stay on the ground.
	model.rotation_degrees.y = 270
	player.play("dodge")
	player.seek(player.current_animation_length * 0.5, true)
	await process_frame
	var hips: Bone2D = doll.get_node("Flip/View_e/Skeleton/hips")
	var torso: Bone2D = hips.get_node("torso")
	var th: Bone2D = hips.get_node("thigh_l")
	var foot: Bone2D = th.get_node("shin_l/foot_l")
	var skel: Node2D = doll.get_node("Flip/View_e/Skeleton")
	var ua: Bone2D = torso.get_node("chest/upper_arm_r")
	_check(doll.view == &"e" and absf(hips.position.y - hips.rest.origin.y - 24.0) < 0.5, "dodge crouches 24 px")
	_check(absf(rad_to_deg(torso.rotation - torso.rest.get_rotation()) - 26.0) < 0.5, "dodge leans 26 degrees")
	_check(absf(rad_to_deg(th.rotation - th.rest.get_rotation()) + 40.0) < 0.5, "dodge bends the knees 40 degrees")
	_check(ua.rotation < ua.rest.get_rotation() - 0.7, "dodge raises the arms")
	_check(absf(skel.to_local(foot.global_position).y - 446.0) < 0.5, "feet stay planted")
	model.rotation_degrees.y = 180
	await process_frame
	var hips_s: Bone2D = doll.get_node("Flip/View_s/Skeleton/hips")
	var foot_s: Bone2D = hips_s.get_node("thigh_r/shin_r/foot_r")
	_check(doll.view == &"s" and hips_s.position.y > hips_s.rest.origin.y + 20.0 and absf(doll.get_node("Flip/View_s/Skeleton").to_local(foot_s.global_position).y - 446.0) < 0.5, "front dodge crouches with feet planted")
	player.play("idle")

	player.pause()
	for gait in [&"walk", &"run"]:
		doll.clip = gait
		var cap := 1.1 if gait == &"walk" else 1.6
		var rate := 4.0 if gait == &"walk" else 6.5
		_check(is_equal_approx(doll._cadence(rate * 2), cap), "cadence cap")
		_check(is_equal_approx(doll._cadence(rate / 2), cap / 2), "cadence follows speed")
		for sector in 8:
			var pick := PaperDoll2D.view_of_sector(sector)
			doll.set_view(pick[0], pick[1])
			var rig: Dictionary = doll._rigs[doll.view]
			var skeleton: Node2D = rig.root.get_node("Skeleton")
			var contact := 0.0
			var airborne := false
			for frame in 100:
				doll.pose = frame / 100.0
				doll._process(0.0)
				var height: float = rig.bones.hips.position.y
				if frame == 0:
					contact = height
				_check(height <= contact + 0.001, "lowest hips at contact")
				if frame == 25:
					_check(height < contact - 1.0, "rise on passing")
				var raised := 0
				for suffix in ["_l", "_r"]:
					var ankle: Bone2D = rig.bones["foot" + suffix]
					var at := skeleton.to_local(ankle.global_position)
					var rest: Vector2 = rig.joints["foot" + suffix]
					var phase := fposmod(doll.pose + (0.5 if suffix == "_r" else 0.0), 1.0)
					# The floor projects along the direction of travel in oblique views.
					var support := doll._p("support", 0.54)
					var u := clampf((phase - support) / (1.0 - support), 0.0, 1.0)
					var offset := doll._p("stride", 132.0) * (support / 2 - phase + u*u*(3 - 2*u))
					var yaw := sector * PI / 4
					var ground := rest.y - cos(yaw) * doll._p("depth", 0.36) * offset
					if at.y < ground - 0.01:
						raised += 1
					if phase <= support:
						_check(absf(at.x - rest.x - absf(sin(yaw)) * offset) < 0.01, "steady support speed")
						_check(absf(at.y - ground) < 0.01, "stance foot planted")
				airborne = airborne or raised == 2
			_check(airborne == (gait == &"run"), "flight only in run")

	model.queue_free()
	await process_frame

	# WP-A.2g: any character by folder. Fewer views, its own feet, layers, anims and piece slots.
	Fixture.write_simple(ROOT_SIMPLE)
	var m2 := PaperDollModel.new()
	m2.art_root = ROOT_SIMPLE
	m2.weapons_root = WEAPONS
	root.add_child(m2)
	await process_frame
	var d2 := m2.doll
	_check(d2.views() == [&"s"] and d2.drawn_view(&"e") == &"s" and d2.drawn_view(&"n") == &"s", "one drawn view stands in for all")
	m2.camera_yaw_override = 0.0
	m2.rotation_degrees.y = 90
	await process_frame
	_check(d2.view == &"s" and d2.get_node("Flip/View_s").visible, "turning keeps the only view")
	_check(d2.feet() == Vector2(256, 460) and is_equal_approx(m2.sprite.position.y, (460.0 - 256.0) / 256.0), "feet from the rig root")
	_check(Array(d2.piece_slots()) == [&"sash"] and Array(m2.get_node("EquipmentVisuals").list_slots()) == [&"sash"], "piece slots found in the folders")
	_check(m2.get_node("EquipmentVisuals").set_piece(&"sash", &"dummy_red") and d2.sprite(&"s", &"sash", "torso") != null, "own slot drawn")
	var sash := d2.sprite(&"s", &"sash", "torso")
	var head2 := d2.sprite(&"s", &"body", "head")
	_check(sash != null and head2 != null and sash.z_index == -6 and head2.z_index == -1, "own layers.json")
	d2.clip = &"walk"
	_check(is_equal_approx(d2._p("idle_breath", 0.0), 7.0) and is_equal_approx(d2._p("arm_swing", 0.0), 3.0) and is_equal_approx(d2._p("cadence", 0.0), 1.1), "own anims.json over the shared one")
	d2.clip = &"idle"
	m2.queue_free()
	await process_frame
	_check(Arena.paper_doll_art(&"player") == "res://assets/paperdoll/warrior_tall" and Arena.paper_doll_art(&"soldier_spear_3") == "res://assets/paperdoll/soldier_spear" and Arena.paper_doll_art(&"nobody") == "", "art folder per actor id")
	print("WP-A.2s paper doll tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)
