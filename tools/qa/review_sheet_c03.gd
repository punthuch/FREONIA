## C-03 step 1 helper: renders the warrior paper doll exactly as the game draws it (one 512×512
## SubViewport, like PaperDollModel) for idle / walk / run / punch / kick in the views s, se, e, n, and
## writes one PNG per cell to the --out folder for the owner's art review sheet.
## xvfb-run godot --path . --rendering-method gl_compatibility --script tools/qa/review_sheet_c03.gd -- --out=/tmp/c03
extends SceneTree

const VIEWS := [&"s", &"se", &"e", &"n"]
const ROWS := [["idle", &"idle", 0.0], ["walk", &"walk", 0.3], ["run", &"run", 0.3],
	["windup", &"windup", 1.0], ["punch", &"active", 0.34], ["kick", &"active", 0.34]]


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
	for r in ROWS:
		for v in VIEWS:
			d.set_view(v, false)
			d.clip = r[1]
			d.pose = r[2]
			for _i in 3: await process_frame
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, r[0], v])
	print("saved ", out)
	quit(0)
