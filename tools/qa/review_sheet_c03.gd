## C-03 step 1 helper: renders the warrior paper doll exactly as the game draws it (one 512×512
## SubViewport, like PaperDollModel) for idle / walk / run / punch / kick in the views s, se, e, n, and
## writes one PNG per cell to the --out folder for the owner's art review sheet.
## xvfb-run godot --path . --rendering-method gl_compatibility --script tools/qa/review_sheet_c03.gd -- --out=/tmp/c03
extends SceneTree

const VIEWS := [&"s", &"se", &"e", &"n"]
## [label, clip, pose, move]. --moves renders the C-03 key poses (anticipation, strike, follow) per move.
const ROWS := [["idle", &"idle", 0.0, &""], ["walk", &"walk", 0.3, &""], ["run", &"run", 0.3, &""],
	["windup", &"windup", 1.0, &""], ["punch", &"active", 0.34, &""], ["kick", &"active", 0.34, &""]]
const MOVES := [&"jab", &"cross", &"teep", &"knee", &"elbow", &"flying_knee", &"trunk_elbow", &"back_kick", &"burst"]
const KEYS := [["a", &"windup", 1.0], ["s", &"active", 0.34], ["f", &"recovery", 0.4]]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/c03"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(PaperDoll2D.CANVAS, PaperDoll2D.CANVAS)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var d := PaperDoll2D.new()
	vp.add_child(d)
	await process_frame
	for slot in d.piece_slots():
		d.set_piece(slot, &"warrior_10")
	var rows: Array = ROWS
	if "--moves" in OS.get_cmdline_user_args():
		rows = []
		for m in MOVES:
			for k in KEYS:
				rows.append(["%s_%s" % [m, k[0]], k[1], k[2], m])
	for r in rows:
		for v in VIEWS:
			d.set_view(v, false)
			d.move = r[3]
			d.clip = r[1]
			d.pose = r[2]
			for _i in 3: await process_frame
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, r[0], v])
	print("saved ", out)
	quit(0)
