## WP-A.2s test fixture: writes placeholder paper-doll art (rects per bone) to a folder, in the layout of
## docs/wp/WP-A.2s-paper-doll-spike.md. Tier warrior_10 has top and bottom; warrior_100 has top, bottom
## and cape; top pieces have a dye mask (primary over the whole piece). Weapon sword_single (plus sw/w mirrored art at hand_l).
extends RefCounted

const BONES := {
	"hips": ["root", 256, 330, 44, 24], "torso": ["hips", 256, 300, 48, 34], "chest": ["torso", 256, 260, 56, 44],
	"neck": ["chest", 256, 214, 16, 12], "head": ["neck", 256, 200, 96, 92],
	"upper_arm_l": ["chest", 292, 228, 16, 40], "forearm_l": ["upper_arm_l", 296, 268, 14, 32], "hand_l": ["forearm_l", 298, 300, 16, 16],
	"upper_arm_r": ["chest", 220, 228, 16, 40], "forearm_r": ["upper_arm_r", 216, 268, 14, 32], "hand_r": ["forearm_r", 214, 300, 16, 16],
	"cape_root": ["chest", 256, 222, 60, 30], "cape_1": ["cape_root", 256, 252, 64, 40], "cape_2": ["cape_1", 256, 292, 68, 40],
	"thigh_l": ["hips", 274, 344, 20, 50], "shin_l": ["thigh_l", 274, 394, 18, 50], "foot_l": ["shin_l", 278, 446, 24, 34],
	"thigh_r": ["hips", 238, 344, 20, 50], "shin_r": ["thigh_r", 238, 394, 18, 50], "foot_r": ["shin_r", 234, 446, 24, 34],
}
const PIECES := {"top": ["chest", "torso", "upper_arm_l", "upper_arm_r"], "bottom": ["hips", "thigh_l", "thigh_r", "shin_l", "shin_r"],
	"cape": ["cape_root", "cape_1", "cape_2"]}
const VIEWS := ["s", "se", "e", "ne", "n"]

static func write(root: String, weapons_root: String) -> void:
	for v in VIEWS:
		var bones := {}
		for b in BONES:
			bones[b] = {"parent": BONES[b][0], "pos": [BONES[b][1], BONES[b][2]]}
		_save_json("%s/rig/%s.json" % [root, v], {"schema": "paperdoll_rig@1", "view": v, "bones": bones,
			"sockets": {"hand_r_socket": {"bone": "hand_r", "pos": [214, 306], "rot_deg": 0}}})
		for b in BONES:
			_rect("%s/body/%s/%s.png" % [root, v, b], b, Color(0.93, 0.7, 0.55), 0)
		for look in ["warrior_10", "warrior_100"]:
			for slot in PIECES:
				if look == "warrior_10" and slot == "cape":
					continue
				var colour := Color(0.55, 0.15, 0.15) if look == "warrior_10" else Color(0.85, 0.65, 0.2)
				for b in PIECES[slot]:
					var base := "%s/pieces/%s/%s/%s/%s" % [root, look, slot, v, b]
					_rect(base + ".png", b, colour, 3)
					if slot == "top":
						_rect(base + "_mask.png", b, Color(1, 0, 0), 3)
		var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
		img.fill_rect(Rect2i(210, 220, 8, 90), Color(0.8, 0.8, 0.85))
		_save_png("%s/sword_single/%s.png" % [weapons_root, v], img)
		# WP-A.2s-r1: mirrored-view sword at hand_l (pre-mirror canvas) for se -> sw and e -> w; ne has none.
		var mirror_name: String = {"se": "sw", "e": "w"}.get(v, "")
		if mirror_name != "":
			var left := Image.create(512, 512, false, Image.FORMAT_RGBA8)
			left.fill_rect(Rect2i(294, 220, 8, 90), Color(0.8, 0.8, 0.85))
			_save_png("%s/sword_single/%s.png" % [weapons_root, mirror_name], left)

## WP-A.2g: a second character drawn only from the front (s), feet at (256, 460), its own layers.json and
## anims.json, and one piece slot (sash) in look dummy_red.
static func write_simple(root: String) -> void:
	var bones := {}
	for b in ["hips", "torso", "chest", "neck", "head"]:
		bones[b] = {"parent": BONES[b][0], "pos": [BONES[b][1], BONES[b][2]]}
	_save_json("%s/rig/s.json" % root, {"schema": "paperdoll_rig@1", "view": "s", "root": {"pos": [256, 460]}, "bones": bones})
	for b in bones:
		_rect("%s/body/s/%s.png" % [root, b], b, Color(0.6, 0.45, 0.3), 0)
	_rect("%s/pieces/dummy_red/sash/s/torso.png" % root, "torso", Color(0.8, 0.1, 0.1), 2)
	_save_json("%s/layers.json" % root, {"schema": "paperdoll_layers@1", "views": {"s": ["sash:torso", "body:hips", "body:torso", "body:chest", "body:neck", "body:head"]}})
	_save_json("%s/anims.json" % root, {"schema": "paperdoll_anim@1", "defaults": {"idle_breath": 7}, "clips": {"walk": {"arm_swing": 3}}})


static func _rect(path: String, bone: String, colour: Color, grow: int) -> void:
	var row: Array = BONES[bone]
	var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var top: int = row[2] - row[4] if bone == "head" else row[2]
	img.fill_rect(Rect2i(row[1] - row[3] / 2 - grow, top - grow, row[3] + grow * 2, row[4] + grow * 2), colour)
	_save_png(path, img)

static func _save_png(path: String, img: Image) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)

static func _save_json(path: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
