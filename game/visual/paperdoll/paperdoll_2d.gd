## WP-A.2s: the 2D paper doll (docs/wp/WP-A.2s-paper-doll-spike.md). One Skeleton2D rig per drawn view
## (s, se, e, ne, n) built from <art_root>/rig/<view>.json; the other three directions mirror se, e, ne.
## Every part PNG is a full 512×512 canvas drawn in place in the rest pose, so each Sprite2D sits on its
## bone with offset = -joint. Pieces: body/<view>/<bone>.png and pieces/<look>/<slot>/<view>/<bone>.png
## (+ _mask.png for dye). Weapon: weapons/<id>/<view>.png on hand_r. Mirrored views (sw, w, nw) use
## weapons/<id>/<sw|w|nw>.png when present, drawn on the base view's canvas at hand_l before the flip, so
## the sword stays in the same anatomical hand (WP-A.2s-r1). Missing files draw nothing.
## Clips are procedural poses (idle, walk, run, windup, active, recovery, dodge, hit) from
## data/defs/visual/paperdoll_anims.json; `clip` and `pose` are set by an AnimationPlayer track.
class_name PaperDoll2D
extends Node2D

const VIEWS: Array[StringName] = [&"s", &"se", &"e", &"ne", &"n"]
const CANVAS := 512
const CAPE_SHADER := preload("res://game/visual/paperdoll/cape_flow.gdshader")
const DYE_SHADER := preload("res://game/visual/paperdoll/paperdoll_dye.gdshader")
const LAYERS_PATH := "res://data/defs/visual/paperdoll_layers.json"
const ANIMS_PATH := "res://data/defs/visual/paperdoll_anims.json"
## C-03: key-pose attacks (anticipation -> strike -> follow) and the speed smear.
const MOVES_PATH := "res://data/defs/visual/paperdoll_moves.json"
const PIECE_SLOTS: Array[StringName] = [&"top", &"bottom", &"cape", &"head"]
## Weapon art name for a base view seen mirrored (WP-A.2s-r1).
const MIRROR_NAMES := {&"se": &"sw", &"e": &"w", &"ne": &"nw"}
const CHANNELS: Array[StringName] = [&"primary", &"secondary", &"accent"]
## C-17: swappable head layers drawn on the head bone from <art_root>/face/<id>/<view>/head.png.
const FACE_SLOTS: Array[StringName] = [&"face", &"eyes", &"mouth", &"hair"]
const APPEARANCE_PATH := "res://data/defs/visual/appearance.json"

@export var art_root := "res://assets/paperdoll/warrior"
@export var weapons_root := "res://assets/paperdoll/weapons"

## Set by the AnimationPlayer (see PaperDollModel): current clip and its progress 0..1.
var clip: StringName = &"idle"
var pose: float = 0.0
var speed: float = 0.0          # horizontal speed in m/s, for cloth sway
var view: StringName = &"s"
## C-03: which keyed attack the windup / active / recovery clips show (paperdoll_moves.json). &"" = the
## generic punch. Set from the action id by ActorVisual.
var move: StringName = &""
var _moves := {}
var _cloth_phase := 0.0
var _cloth_drag := 0.0
var _cloth_snap := 0.0
var _smear: Line2D
var _smear_points: Array[Vector2] = []
var mirrored := false

var _rigs := {}                 # view -> {"root": Node2D, "bones": {name: Bone2D}, "rest": {name: Vector2 rot}}
var _flip: Node2D
var _layers := {}               # view -> {"<slot>:<bone>": z}
var _anims := {}
var _pieces := {}               # slot -> look
var _weapon: StringName = &""
var _dye := {}                  # slot -> {channel: Color}
var _face := {}                 # C-17 face slot -> part id (only when <art_root>/face exists)
var _hair_cut_y := 175          # hats hide the hair above this canvas row (appearance.json)
var _sprites := {}              # view -> {"<slot>:<bone>": Sprite2D}
var _tex_cache := {}
var _time := 0.0
var _slots: Array[StringName] = []
var _feet := Vector2.INF


func _ready() -> void:
	_flip = Node2D.new()
	_flip.name = "Flip"
	add_child(_flip)
	_layers = _load_layers()
	_anims = _load_anims()
	_moves = _load_moves()
	_slots = _find_slots()
	_load_face_defaults()
	for v in VIEWS:
		_build_view(v)
	_build_smear()
	set_view(&"s", false)


func has_art() -> bool:
	return not _rigs.is_empty()


func views() -> Array:
	return _rigs.keys()


# --- Building ---------------------------------------------------------------------------------------

func _build_view(v: StringName) -> void:
	var rig: Variant = _json("%s/rig/%s.json" % [art_root, v])
	if not rig is Dictionary or rig.get("schema") != "paperdoll_rig@1" or not rig.get("bones") is Dictionary:
		return
	var root := Node2D.new()
	root.name = "View_" + String(v)
	root.visible = false
	_flip.add_child(root)
	var skel := Skeleton2D.new()
	skel.name = "Skeleton"
	root.add_child(skel)
	var bones := {}
	var joints := {}            # bone -> canvas position of its joint
	var pending: Array = rig.bones.keys()
	# Parents first (the file may list bones in any order).
	var guard := 0
	while not pending.is_empty() and guard < 1000:
		guard += 1
		var name: String = pending.pop_front()
		var row: Dictionary = rig.bones[name]
		var parent_name: String = row.get("parent", "root")
		if parent_name != "root" and not bones.has(parent_name):
			pending.push_back(name)
			continue
		var b := Bone2D.new()
		b.name = name
		b.set_autocalculate_length_and_angle(false)
		b.set_length(16.0)
		var at := Vector2(row.pos[0], row.pos[1])
		joints[name] = at
		var parent_at: Vector2 = joints.get(parent_name, Vector2.ZERO)
		b.position = at - parent_at
		(bones[parent_name] if bones.has(parent_name) else skel).add_child(b)
		b.rest = b.transform
		bones[name] = b
	var sockets := {}
	for s in rig.get("sockets", {}):
		var row: Dictionary = rig.sockets[s]
		if not bones.has(row.get("bone", "")):
			continue
		var m := Marker2D.new()
		m.name = s
		m.position = Vector2(row.pos[0], row.pos[1]) - joints[row.bone]
		m.rotation_degrees = float(row.get("rot_deg", 0.0))
		bones[row.bone].add_child(m)
		sockets[s] = m
	_rigs[v] = {"root": root, "bones": bones, "joints": joints, "sockets": sockets}
	_sprites[v] = {}
	for bone in bones:
		_sprite(v, &"body", bone, "%s/body/%s/%s" % [art_root, v, bone])
	_refresh_view(v)


func _sprite(v: StringName, slot: StringName, bone: String, base_path: String) -> void:
	var key := "%s:%s" % [slot, bone]
	var rig: Dictionary = _rigs[v]
	var spr: Sprite2D = _sprites[v].get(key)
	var part := _part(base_path + ".png")
	var tex: Texture2D = part.get("tex")
	if tex == null:
		if spr != null:
			spr.texture = null
			spr.visible = false
		return
	if spr == null:
		spr = Sprite2D.new()
		spr.name = key.replace(":", "__")
		spr.centered = false
		spr.z_as_relative = false
		var z_list: Dictionary = _layers.get(v, {})
		var below_hand := false
		if not z_list.has(key) and key == "weapon:hand_l" and z_list.has("body:hand_l"):
			# Not listed: same layer as the left hand, drawn just before it (as weapon:hand_r is before body:hand_r).
			spr.z_index = int(z_list["body:hand_l"])
			below_hand = true
		else:
			spr.z_index = int(z_list.get(key, 0))
		var mat := ShaderMaterial.new()
		mat.shader = DYE_SHADER
		spr.material = mat
		rig.bones[bone].add_child(spr)
		if below_hand:
			rig.bones[bone].move_child(spr, 0)
			var hand: Sprite2D = _sprites[v].get("body:hand_l")
			if hand != null:
				rig.bones[bone].move_child(hand, 1)
		_sprites[v][key] = spr
	spr.texture = tex
	# Trimmed part: its top-left on the canvas, relative to the bone's joint.
	spr.offset = Vector2(part.rect.position) - rig.joints[bone]
	spr.visible = true
	var mask: Texture2D = _part(base_path + "_mask.png", part.rect).get("tex")
	var m := spr.material as ShaderMaterial
	var shader := CAPE_SHADER if slot == &"cape" and _flow_sample() else DYE_SHADER
	if m.shader != shader: m.shader = shader
	m.set_shader_parameter("has_mask", mask != null)
	m.set_shader_parameter("mask_tex", mask)
	_apply_dye(slot, spr)


func _apply_dye(slot: StringName, spr: Sprite2D) -> void:
	var m := spr.material as ShaderMaterial
	var dye: Dictionary = _dye.get(slot, {})
	for ch in CHANNELS:
		m.set_shader_parameter(String(ch), dye.get(ch, Color(0, 0, 0, 0)))


## Re-attaches every piece and the weapon for one view after a change.
func _refresh_view(v: StringName) -> void:
	if not _rigs.has(v):
		return
	var bones: Dictionary = _rigs[v].bones
	for slot in _slots:
		var look: StringName = _pieces.get(slot, &"")
		for bone in bones:
			if look == &"":
				_sprite(v, slot, bone, "")
			else:
				_sprite(v, slot, bone, "%s/pieces/%s/%s/%s/%s" % [art_root, look, slot, v, bone])
	for slot in FACE_SLOTS:
		var id: StringName = _face.get(slot, &"")
		_sprite(v, slot, "head", "" if id == &"" else "%s/face/%s/%s/head" % [art_root, id, v])
	# A hat hides the hair above the brim (data: hat_hair_cut_y); the shaved sides of the undercut still show.
	var hair := sprite(v, &"hair", "head")
	if hair != null:
		var part := _part("%s/face/%s/%s/head.png" % [art_root, _face.get(&"hair", &""), v])
		var cut := maxi(0, _hair_cut_y - int(part.rect.position.y)) if sprite(v, &"head", "head") != null else 0
		hair.region_enabled = cut > 0
		hair.region_rect = Rect2(0, cut, hair.texture.get_width(), hair.texture.get_height() - cut)
		hair.offset = Vector2(part.rect.position) + Vector2(0, cut) - _rigs[v].joints.head
	_refresh_weapon(v)


## The sword on hand_r, or in a mirrored view with its own art, on hand_l (WP-A.2s-r1).
func _refresh_weapon(v: StringName) -> void:
	if not _rigs.has(v):
		return
	var bones: Dictionary = _rigs[v].bones
	var left := weapon_hand(v, mirrored and v == view) == "hand_l"
	if bones.has("hand_l"):
		_sprite(v, &"weapon", "hand_l", "%s/%s/%s" % [weapons_root, _weapon, MIRROR_NAMES[v]] if left else "")
	if bones.has("hand_r"):
		_sprite(v, &"weapon", "hand_r", "" if _weapon == &"" or left else "%s/%s/%s" % [weapons_root, _weapon, v])


## Which bone holds the weapon for a view shown mirrored or not: hand_l only when mirrored art exists.
func weapon_hand(v: StringName, mirror: bool) -> String:
	if mirror and _weapon != &"" and MIRROR_NAMES.has(v) and _rigs.has(v) and _rigs[v].bones.has("hand_l"):
		if _part("%s/%s/%s.png" % [weapons_root, _weapon, MIRROR_NAMES[v]]).tex != null:
			return "hand_l"
	return "hand_r"


## A part PNG trimmed to its drawn pixels: {"tex": Texture2D or null, "rect": Rect2i on the 512 canvas}.
## Full-canvas source art is ~1 MB of video memory per part; trimmed parts keep only what is drawn.
## `crop` forces the rect (masks use their base part's rect, so both line up).
func _part(path: String, crop: Variant = null) -> Dictionary:
	var none := {"tex": null, "rect": Rect2i()}
	if path.is_empty() or path.begins_with(".") or path.begins_with("_mask"):
		return none
	var key := path if crop == null else "%s@%s" % [path, crop]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img: Image = null
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		img = t.get_image() if t != null else null
	elif FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	var out := none
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var rect: Rect2i = crop if crop != null else img.get_used_rect()
		if rect.size.x > 0 and rect.size.y > 0:
			out = {"tex": ImageTexture.create_from_image(img.get_region(rect)), "rect": rect}
	_tex_cache[key] = out
	return out


## Video memory of the trimmed parts loaded so far, in bytes (RGBA8), for tests and budgets.
func loaded_texture_bytes() -> int:
	var total := 0
	for k in _tex_cache:
		var t: Texture2D = _tex_cache[k].tex
		if t != null:
			total += t.get_width() * t.get_height() * 4
	return total


# --- Any character (WP-A.2g) ----------------------------------------------------------------------
# A character is a folder: rig/<view>.json, body/, optional pieces/ and optional layers.json and
# anims.json next to them. The warrior uses the shared data/defs/visual files; other characters
# (enemies, NPCs, other classes) bring their own, so new art drops in without code changes.

func _load_layers() -> Dictionary:
	var out := {}
	var own := art_root.path_join("layers.json")
	var data: Variant = _json(own if FileAccess.file_exists(own) else LAYERS_PATH)
	if not data is Dictionary or not data.get("views") is Dictionary:
		return out
	for v in data.views:
		var z := {}
		var list: Array = data.views[v]
		for i in list.size():
			z[String(list[i])] = i - list.size()
		out[StringName(v)] = z
	return out


## Shared anim data with the character's own anims.json laid over it (defaults and per-clip values).
func _load_anims() -> Dictionary:
	var base: Variant = _json(ANIMS_PATH)
	var out: Dictionary = base.duplicate(true) if base is Dictionary else {}
	var own: Variant = _json(art_root.path_join("anims.json"))
	if own is Dictionary:
		var defaults: Dictionary = out.get("defaults", {})
		defaults.merge(own.get("defaults", {}), true)
		out["defaults"] = defaults
		var clips: Dictionary = out.get("clips", {})
		for c in own.get("clips", {}):
			var row: Dictionary = clips.get(c, {})
			row.merge(own.clips[c], true)
			clips[c] = row
		out["clips"] = clips
	return out


## Piece slots found in pieces/<look>/<slot>/: top, bottom, cape first, then any others by name.
func _find_slots() -> Array[StringName]:
	var found := {}
	var dir := art_root.path_join("pieces")
	if DirAccess.dir_exists_absolute(dir):
		for look in DirAccess.get_directories_at(dir):
			for slot in DirAccess.get_directories_at(dir.path_join(look)):
				found[StringName(slot)] = true
	var out: Array[StringName] = []
	for slot in PIECE_SLOTS:
		if found.has(slot):
			out.append(slot)
			found.erase(slot)
	var rest: Array = found.keys()
	rest.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a).naturalnocasecmp_to(String(b)) < 0)
	for slot in rest:
		out.append(slot)
	return out


## Canvas position of the feet (the rig's root), the same in every view; (256, 480) when not given.
func feet() -> Vector2:
	if _feet != Vector2.INF:
		return _feet
	_feet = Vector2(256, 480)
	var rig: Variant = _json("%s/rig/%s.json" % [art_root, _rigs.keys()[0] if not _rigs.is_empty() else "s"])
	if rig is Dictionary and rig.get("root") is Dictionary and rig.root.get("pos") is Array:
		_feet = Vector2(rig.root.pos[0], rig.root.pos[1])
	return _feet


## The drawn view to show for a wanted one: itself, else the nearest drawn view around n-ne-e-se-s
## (a character may be drawn in fewer than 5 views, e.g. a dummy only in s).
func drawn_view(v: StringName) -> StringName:
	if _rigs.has(v) or _rigs.is_empty():
		return v
	const ORDER: Array[StringName] = [&"n", &"ne", &"e", &"se", &"s"]
	var at := ORDER.find(v)
	for d in range(1, ORDER.size()):
		for i in [at + d, at - d]:
			if i >= 0 and i < ORDER.size() and _rigs.has(ORDER[i]):
				return ORDER[i]
	return _rigs.keys()[0]


static func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null


# --- Wardrobe ---------------------------------------------------------------------------------------

## Piece slots this renderer draws.
func piece_slots() -> Array[StringName]:
	return _slots.duplicate()


## Look ids that have at least one piece folder.
func looks() -> Array[StringName]:
	var out: Array[StringName] = []
	var dir := "%s/pieces" % art_root
	if DirAccess.dir_exists_absolute(dir):
		for d in DirAccess.get_directories_at(dir):
			out.append(StringName(d))
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a).naturalnocasecmp_to(String(b)) < 0)
	return out


func weapons() -> Array[StringName]:
	var out: Array[StringName] = []
	if DirAccess.dir_exists_absolute(weapons_root):
		for d in DirAccess.get_directories_at(weapons_root):
			out.append(StringName(d))
	out.sort()
	return out


func set_piece(slot: StringName, look: StringName) -> void:
	_pieces[slot] = look
	for v in _rigs:
		_refresh_view(v)


func piece(slot: StringName) -> StringName:
	return _pieces.get(slot, &"")


# --- C-17 head parts ----------------------------------------------------------------------------------

## Default head parts and hair colour from appearance.json, when this character has face art.
func _load_face_defaults() -> void:
	if not DirAccess.dir_exists_absolute(art_root.path_join("face")):
		return
	var row: Variant = _json(APPEARANCE_PATH)
	if not row is Dictionary or not row.get("default") is Dictionary:
		return
	for slot in FACE_SLOTS:
		var id: Variant = row.default.get(String(slot))
		if id is String and DirAccess.dir_exists_absolute(art_root.path_join("face").path_join(id)):
			_face[slot] = StringName(id)
	var hc: Variant = row.default.get("hair_color")
	if hc is String and Color.html_is_valid(hc):
		_dye[&"hair"] = {&"primary": Color.html(hc)}
	_hair_cut_y = int(row.get("hat_hair_cut_y", _hair_cut_y))


## Head part ids this character has for one face slot (face, eyes, mouth, hair).
func face_parts(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var row: Variant = _json(APPEARANCE_PATH)
	if row is Dictionary and row.get("parts") is Dictionary and row.parts.get(String(slot)) is Array:
		for id in row.parts[String(slot)]:
			if DirAccess.dir_exists_absolute(art_root.path_join("face").path_join(id)):
				out.append(StringName(id))
	return out


## Swaps one head part. False (no change) for an unknown slot or a part without art.
func set_face_part(slot: StringName, id: StringName) -> bool:
	if not FACE_SLOTS.has(slot) or not face_parts(slot).has(id):
		return false
	_face[slot] = id
	for v in _rigs:
		_refresh_view(v)
	return true


func face_part(slot: StringName) -> StringName:
	return _face.get(slot, &"")


## Any id is accepted: a weapon without art (e.g. hand wraps) or &"" draws no weapon layer.
func set_weapon(id: StringName) -> void:
	_weapon = id
	for v in _rigs:
		_refresh_view(v)


func weapon() -> StringName:
	return _weapon


func set_dye(slot: StringName, channel: StringName, color: Color) -> void:
	if not _dye.has(slot):
		_dye[slot] = {}
	_dye[slot][channel] = color
	for v in _sprites:
		for key in _sprites[v]:
			if String(key).begins_with(String(slot) + ":"):
				_apply_dye(slot, _sprites[v][key])


## The sprite drawing <slot>:<bone> in a view (tests), or null.
func sprite(v: StringName, slot: StringName, bone: String) -> Sprite2D:
	var s: Sprite2D = _sprites.get(v, {}).get("%s:%s" % [slot, bone])
	return s if s != null and s.visible and s.texture != null else null


# --- View -------------------------------------------------------------------------------------------

## Shows one drawn view, mirrored or not.
func set_view(v: StringName, mirror: bool) -> void:
	v = drawn_view(v)
	if not _rigs.has(v):
		return
	var changed := v != view or mirror != mirrored
	view = v
	mirrored = mirror
	if changed:
		_refresh_weapon(v)
	for k in _rigs:
		_rigs[k].root.visible = k == v
	_flip.position = Vector2(CANVAS, 0) if mirror else Vector2.ZERO
	_flip.scale = Vector2(-1, 1) if mirror else Vector2.ONE


## 8 directions from the facing relative to the camera. rel_deg = facing yaw − camera yaw (Godot yaw,
## counter-clockwise seen from above). 0 = facing away (n), 180 = facing the camera (s); +90 faces screen-left.
static func view_for(rel_deg: float) -> Array:
	return view_of_sector(sector_for(rel_deg))


const SECTOR_VIEWS := [[&"n", false], [&"ne", true], [&"e", true], [&"se", true], [&"s", false], [&"se", false], [&"e", false], [&"ne", false]]
## Degrees past a sector edge before the view changes (no flicker when facing sits on an edge).
const HYSTERESIS_DEG := 8.0


static func view_of_sector(sector: int) -> Array:
	return SECTOR_VIEWS[posmod(sector, 8)]


## Sector 0..7 (45° each, 0 = n). With `current` >= 0, keeps it until rel_deg is more than `margin` past its edge.
static func sector_for(rel_deg: float, current: int = -1, margin: float = HYSTERESIS_DEG) -> int:
	var a := wrapf(rel_deg, 0.0, 360.0)
	if current >= 0:
		var off := absf(wrapf(a - current * 45.0, -180.0, 180.0))
		if off <= 22.5 + margin:
			return current
	return int(round(a / 45.0)) % 8


# --- Pose ---------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if not _rigs.has(view):
		return
	var bones: Dictionary = _rigs[view].bones
	for b in bones.values():
		(b as Bone2D).transform = (b as Bone2D).rest
	_advance_stride(delta)
	_pose(bones)
	_flow_cloth(delta, bones)
	_update_smear()


func _p(key: String, fallback: float) -> float:
	var c: Dictionary = _anims.get("clips", {}).get(String(clip), {})
	return float(c.get(key, _anims.get("defaults", {}).get(key, fallback)))


func _rot(bones: Dictionary, bone: String, deg: float) -> void:
	if bones.has(bone):
		bones[bone].rotation += deg_to_rad(deg)


func _move(bones: Dictionary, bone: String, by: Vector2) -> void:
	if bones.has(bone):
		bones[bone].position += by


## Right-hand punch. In a side view the character faces screen-right (mirrored views flip the canvas), so a
## forward swing of the down-hanging arm is a negative rotation. Only bones rotate: the hand stays on the
## forearm. Front and back views use a smaller swing.
func _punch(bones: Dictionary, side: bool) -> void:
	# Strike with the arm that holds the weapon (hand_l in mirrored views with their own sword art).
	var arm := "_l" if weapon_hand(view, mirrored) == "hand_l" else "_r"
	var fwd := -1.0
	var amp := 1.0 if side else 0.3
	var back := _p("windup_arm", 45.0) * amp
	var reach := _p("punch_arm", 80.0) * amp
	var bend := _p("punch_bend", 60.0) * amp
	var twist := _p("windup_twist", 6.0) * amp
	match clip:
		&"windup":
			_rot(bones, "upper_arm" + arm, -fwd * back * pose)
			_rot(bones, "forearm" + arm, fwd * bend * pose)
			_rot(bones, "torso", -fwd * twist * pose)
		&"active":
			var k := minf(1.0, pose * 3.0)
			_rot(bones, "upper_arm" + arm, lerpf(-fwd * back, fwd * reach, k))
			_rot(bones, "forearm" + arm, lerpf(fwd * bend, 0.0, k))
			_rot(bones, "torso", lerpf(-fwd * twist, fwd * twist, k))
		&"recovery":
			_rot(bones, "upper_arm" + arm, fwd * reach * (1.0 - pose))
			_rot(bones, "torso", fwd * twist * (1.0 - pose))


## Dodge (WP-A.2s-r1): crouch, lean into the roll, bend the knees and raise both arms to cover, peaking
## mid-dodge. dodge_lean / dodge_bend in degrees, dodge_crouch in pixels, dodge_arms in degrees. Side views
## lean forward (screen-right before the mirror); front and back views crouch with knees apart instead.
func _dodge(bones: Dictionary, side: bool) -> void:
	var k := sin(pose * PI)
	var lean := _p("dodge_lean", 26.0) * k
	var crouch := _p("dodge_crouch", 24.0) * k
	var bend := _p("dodge_bend", 40.0) * k
	var arms := _p("dodge_arms", 60.0) * k
	_move(bones, "hips", Vector2(0, crouch))
	if side:
		_rot(bones, "torso", lean)
		_rot(bones, "head", -lean * 0.4)
		for s in ["_l", "_r"]:
			_rot(bones, "thigh" + s, -bend)
			_rot(bones, "shin" + s, bend * 1.6)
			_rot(bones, "foot" + s, -bend * 0.6)
			_rot(bones, "upper_arm" + s, -arms)
			_rot(bones, "forearm" + s, -arms * 0.8)
	else:
		_move(bones, "chest", Vector2(0, crouch * 0.15))
		_rot(bones, "thigh_l", -bend * 0.35)
		_rot(bones, "thigh_r", bend * 0.35)
		_rot(bones, "shin_l", bend * 0.5)
		_rot(bones, "shin_r", -bend * 0.5)
		# Front/back: forearms come up in front of the face.
		_rot(bones, "upper_arm_l", -arms * 0.5)
		_rot(bones, "upper_arm_r", arms * 0.5)
		_rot(bones, "forearm_l", arms * 1.2)
		_rot(bones, "forearm_r", -arms * 1.2)
	_plant_feet(bones)


## Keeps the feet on the ground while the hips drop: lifts each thigh by how far its foot sank.
func _plant_feet(bones: Dictionary) -> void:
	var rig: Dictionary = _rigs[view]
	var skel: Node2D = rig.root.get_node("Skeleton")
	for s in ["_l", "_r"]:
		var foot: Bone2D = bones.get("foot" + s)
		var thigh: Bone2D = bones.get("thigh" + s)
		if foot == null or thigh == null or not rig.joints.has("foot" + s):
			continue
		var sank: float = skel.to_local(foot.global_position).y - rig.joints["foot" + s].y
		thigh.position.y -= sank


# Advance at a bounded cadence in play. A paused AnimationPlayer can still scrub poses.
var _stride_phase := 0.0
var _tracking := false


func _advance_stride(delta: float) -> void:
	var model := get_node_or_null("../..") as PaperDollModel
	if model == null or clip not in [&"walk", &"run"]:
		_tracking = false
		_stride_phase = pose
		return
	var player := model.get_node("AnimationPlayer") as AnimationPlayer
	var live := player.is_playing() and speed > 0.0 and player.speed_scale != 0.0
	if live and _tracking:
		_stride_phase = fposmod(_stride_phase + delta * _cadence(speed), 1.0)
	elif live:
		_stride_phase = 0.0
	else:
		_stride_phase = pose
	_tracking = live


func _cadence(mps: float) -> float:
	return _p("cadence", 1.1) * clampf(mps / _p("reference_speed", 4.0), 0.0, 1.0)


# Solve the two links in a vertical plane, then project the knee and ankle into
# the painted view. Keep the boot level through support, including hip rotation.
func _step_leg(bones: Dictionary, suffix: String, phase: float, forward: Vector2) -> void:
	var thigh: Bone2D = bones.get("thigh" + suffix)
	var shin: Bone2D = bones.get("shin" + suffix)
	var foot: Bone2D = bones.get("foot" + suffix)
	if not thigh or not shin or not foot:
		return
	var rig: Dictionary = _rigs[view]
	var skel: Node2D = rig.root.get_node("Skeleton")
	var support := _p("support", 0.54)
	var stride := _p("stride", 132.0)
	var u := maxf(0.0, (phase - support) / (1.0 - support))
	# Cubic return matches the ground velocity at toe-off and touchdown.
	var travel := stride * (support * 0.5 - phase + smoothstep(0.0, 1.0, u))
	var lift := _p("clearance", 16.0) * pow(sin(PI * u), 2.0)
	var origin := skel.to_local(thigh.global_position)
	var rest: Vector2 = rig.joints["foot" + suffix]
	var end := rest + forward * travel - Vector2(0, lift)
	var span := Vector2(travel, rest.y - origin.y - lift)
	var a := shin.rest.origin.y
	var b := foot.rest.origin.y
	var length := maxf(span.length(), 0.001)
	var along := (a*a - b*b + length*length) / (2.0 * length)
	var bend := sqrt(maxf(0.0, a*a - along*along))
	var knee := origin.lerp(end, along / length)
	knee += (forward * span.y - Vector2.DOWN * span.x) * (bend / length)
	var hip: Bone2D = bones.hips
	thigh.rotation = shin.rest.origin.angle_to(knee - origin) - hip.rotation
	shin.position = (knee - origin).rotated(-thigh.rotation - hip.rotation)
	var calf := foot.rest.origin.angle_to(end - knee)
	shin.rotation = calf - thigh.rotation - hip.rotation
	foot.position = (end - knee).rotated(-calf)
	foot.rotation = -calf + deg_to_rad(_p("toe_roll", 14.0) * forward.x * sin(TAU * u))


func _gait(bones: Dictionary) -> void:
	var cycle := _stride_phase * TAU
	var swing := cos(cycle)
	var side := 1.0 if view == &"e" else (0.0 if view in [&"s", &"n"] else sqrt(0.5))
	var depth := 1.0 if view in [&"s", &"se"] else -1.0
	var forward := Vector2(side, depth * sqrt(1.0 - side*side) * _p("depth", 0.36))
	var twist := _p("twist", 1.5) * swing
	var drop := _p("compression", 9.0) - _p("bob", 6.0) * pow(sin(cycle), 2.0)
	_move(bones, "hips", Vector2.DOWN * drop)
	_rot(bones, "hips", twist)
	_rot(bones, "torso", -2.0 * twist)
	_rot(bones, "head", twist)
	_step_leg(bones, "_l", _stride_phase, forward)
	_step_leg(bones, "_r", fposmod(_stride_phase + 0.5, 1.0), forward)
	var arm := _p("arm_swing", 18.0) * cos(cycle - 0.15)
	_rot(bones, "upper_arm_l", arm * (0.25 + 0.75 * side))
	_rot(bones, "upper_arm_r", -arm * (0.25 + 0.75 * side))


## Talk (WP-A.4, NPCs and dialogue): small nods and one open-hand gesture, looping.
func _talk(bones: Dictionary, side: bool) -> void:
	var t := pose * TAU
	_rot(bones, "head", _p("talk_nod", 4.0) * sin(t * 2.0))
	var g := _p("talk_gesture", 30.0) * (0.5 + 0.5 * sin(t))
	var fwd := -1.0 if side else 0.5
	_rot(bones, "upper_arm_r", fwd * g)
	_rot(bones, "forearm_r", fwd * g * 1.3)
	var b := sin(_time * TAU / _p("idle_period", 2.0))
	_move(bones, "chest", Vector2(0, b * _p("idle_breath", 2.0)))


# --- C-03 keyed attacks -------------------------------------------------------------------------------

## Action id -> move name from paperdoll_moves.json (&"" when the action has none).
func move_for_action(action_id: StringName) -> StringName:
	return StringName(_moves.get("actions", {}).get(String(action_id), ""))


func has_move(m: StringName) -> bool:
	return m != &"" and _moves.get("moves", {}).has(String(m))


## The move's pose values at this clip and progress (bone -> degrees, hips_x / hips_y -> pixels).
func keyed_values(m: StringName, c: StringName, t: float) -> Dictionary:
	var row: Dictionary = _moves.get("moves", {}).get(String(m), {})
	var keys: Dictionary = row.get("keys", {})
	var a: Dictionary = keys.get("anticipation", {})
	var s: Dictionary = keys.get("strike", {})
	var f: Dictionary = keys.get("follow", s)
	t = clampf(t, 0.0, 1.0)
	match c:
		&"windup":
			return _mix({}, a, smoothstep(0.0, 1.0, t))
		&"active":
			return _mix(a, s, _ease_out_back(minf(1.0, t * 3.0), float(_moves.get("overshoot", 1.6))))
		&"recovery":
			if t < 0.4:
				return _mix(s, f, t / 0.4)
			return _mix(f, {}, smoothstep(0.0, 1.0, (t - 0.4) / 0.6))
	return {}


func _keyed(bones: Dictionary, side: bool) -> void:
	var row: Dictionary = _moves.moves[String(move)]
	var amp := 1.0 if side else float(row.get("front_amp", 0.6))
	var v := keyed_values(move, clip, pose)
	var hips := Vector2(float(v.get("hips_x", 0.0)) * (1.0 if side else 0.2), float(v.get("hips_y", 0.0)))
	_move(bones, "hips", hips)
	for key in v:
		if key == "hips_x" or key == "hips_y":
			continue
		var deg := float(v[key]) * amp
		if not side and (String(key).ends_with("_l")):
			deg = -deg          # front and back views: limbs open to their own side
		_rot(bones, key, deg)


static func _mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = lerpf(float(a[key]), float(b.get(key, 0.0)), k)
	for key in b:
		if not out.has(key):
			out[key] = lerpf(0.0, float(b[key]), k)
	return out


static func _ease_out_back(x: float, c: float) -> float:
	var c3 := c + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3) + c * pow(x - 1.0, 2)


func _build_smear() -> void:
	_smear = Line2D.new()
	_smear.name = "Smear"
	_smear.z_index = 50
	_smear.joint_mode = Line2D.LINE_JOINT_ROUND
	_smear.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_smear.end_cap_mode = Line2D.LINE_CAP_ROUND
	var cfg: Dictionary = _moves.get("smear", {})
	_smear.width = float(cfg.get("width", 30))
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(1, 1))
	_smear.width_curve = curve
	var g := Gradient.new()
	var col := Color(String(cfg.get("color", "#fff6dc")))
	g.set_color(0, Color(col, 0.0))
	g.set_color(1, Color(col, float(cfg.get("alpha", 0.85))))
	_smear.gradient = g
	_flip.add_child(_smear)


## Records the limb end while striking; the trail shrinks away in recovery.
func _update_smear() -> void:
	if _smear == null:
		return
	var row: Dictionary = _moves.get("moves", {}).get(String(move), {})
	var end := String(row.get("end", ""))
	var bones: Dictionary = _rigs[view].bones if _rigs.has(view) else {}
	var striking := (clip == &"active" or (clip == &"windup" and pose > 0.85)) and has_move(move) and bones.has(end)
	if striking:
		var b: Bone2D = bones[end]
		var tip := b.global_position     # the joint: wrist, ankle, knee or elbow
		_smear_points.append(_flip.to_local(tip))
		while _smear_points.size() > int(_moves.get("smear", {}).get("length", 9)):
			_smear_points.pop_front()
	elif not _smear_points.is_empty():
		_smear_points.pop_front()
	_smear.points = PackedVector2Array(_smear_points)


func smear_points() -> int:
	return _smear_points.size()


func _load_moves() -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOVES_PATH)) if FileAccess.file_exists(MOVES_PATH) else null
	return v if v is Dictionary and v.get("schema") == "paperdoll_moves@1" else {}


## Wai khru (C-05): three beats over the 3 s ritual. 1 พนมมือ: palms meet at the chest. 2 ย่อ: knees
## bend, the body bows and the joined hands rise to the brow. 3 รำ: half rise, the arms open in a slow
## alternating sweep. wai_arm / wai_fold / wai_bow / wai_sweep in degrees, wai_crouch in pixels.
func _wai_khru(bones: Dictionary, side: bool) -> void:
	var t := clampf(pose, 0.0, 1.0)
	var join := smoothstep(0.0, 0.25, t)                                  # beat 1
	var bow := smoothstep(0.30, 0.50, t) * (1.0 - smoothstep(0.66, 0.80, t) * 0.6)   # beat 2
	var dance := smoothstep(0.66, 0.80, t)                                 # beat 3
	var arm := _p("wai_arm", 35.0)
	var fold := _p("wai_fold", 110.0)
	var sweep := _p("wai_sweep", 50.0) * dance * sin((t - 0.66) / 0.34 * TAU)
	_move(bones, "hips", Vector2(0, _p("wai_crouch", 22.0) * bow))
	if side:
		_rot(bones, "torso", _p("wai_bow", 24.0) * bow)
		_rot(bones, "head", _p("wai_bow", 24.0) * 0.5 * bow)
		for s in ["_l", "_r"]:
			var sgn := 1.0 if s == "_l" else -1.0
			_rot(bones, "upper_arm" + s, -arm * join * (1.0 + 0.4 * bow) * (1.0 - dance) - (arm + sweep * sgn) * dance)
			_rot(bones, "forearm" + s, -fold * join * (1.0 - dance) - fold * 0.35 * dance)
			_rot(bones, "thigh" + s, -30.0 * bow)
			_rot(bones, "shin" + s, 48.0 * bow)
			_rot(bones, "foot" + s, -18.0 * bow)
	else:
		_move(bones, "chest", Vector2(0, 4.0 * bow))
		_rot(bones, "head", (_p("wai_bow", 24.0) * 0.25 if view == &"s" else 0.0) * bow)
		_rot(bones, "thigh_l", -14.0 * bow)
		_rot(bones, "thigh_r", 14.0 * bow)
		_rot(bones, "shin_l", 20.0 * bow)
		_rot(bones, "shin_r", -20.0 * bow)
		var open := arm * 1.6 * dance + sweep * 0.5
		_rot(bones, "upper_arm_l", -arm * join * (1.0 - dance) - open)
		_rot(bones, "upper_arm_r", arm * join * (1.0 - dance) + open)
		_rot(bones, "forearm_l", fold * 1.1 * join * (1.0 - dance) + fold * 0.5 * dance)
		_rot(bones, "forearm_r", -fold * 1.1 * join * (1.0 - dance) - fold * 0.5 * dance)
	_plant_feet(bones)


## Fall (WP-A.4, defeat): the body topples like a plank about the feet with the knees giving way, and
## slides so it lies centred on the canvas. Side views fall backwards; front and back views fall to the
## side. fall_angle and fall_knees in degrees, fall_rest in pixels. Holds the last frame.
func _fall(bones: Dictionary, side: bool) -> void:
	var k := ease(clampf(pose, 0.0, 1.0), 2.4)
	var hips: Bone2D = bones.get("hips")
	if hips == null:
		return
	var rig: Dictionary = _rigs[view]
	var dir := -1.0 if side else 1.0     # -1: head goes to screen-left (backwards in a side view)
	var pivot := Vector2(rig.joints.get("foot_l", Vector2(256, 480)).x, feet().y)
	var a := deg_to_rad(dir * _p("fall_angle", 80.0) * k)
	var hip_at: Vector2 = rig.joints["hips"]
	# Slide so the lying body ends centred on the canvas (feet to head midpoint at x = 256).
	var full := deg_to_rad(dir * _p("fall_angle", 80.0))
	var head_at: Vector2 = rig.joints.get("head", hip_at + Vector2(0, -150))
	var mid := pivot + (head_at - pivot).rotated(full) * 0.5
	# ...and rests on the ground line: the plank's middle sits fall_rest px above the feet line.
	var slide := Vector2(CANVAS / 2.0 - mid.x, pivot.y - _p("fall_rest", 90.0) - mid.y) * k
	hips.position = pivot + (hip_at - pivot).rotated(a) + slide - (hip_at - hips.rest.origin)
	hips.rotation += a
	var knees := _p("fall_knees", 25.0) * k
	_rot(bones, "thigh_l", -knees)
	_rot(bones, "shin_l", knees * 1.5)
	_rot(bones, "upper_arm_l", -dir * 60.0 * k)
	_rot(bones, "upper_arm_r", -dir * 40.0 * k)
	_keep_on_canvas(hips, 8.0)


## Moves the whole body (via the hips) so every drawn part stays inside the canvas with `margin` px.
func _keep_on_canvas(hips: Bone2D, margin: float) -> void:
	var skel: Node2D = _rigs[view].root.get_node("Skeleton")
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for spr in _sprites[view].values():
		var s2 := spr as Sprite2D
		if s2 == null or not s2.visible or s2.texture == null:
			continue
		var to_skel := skel.get_global_transform().affine_inverse() * s2.get_global_transform()
		var size := s2.texture.get_size()
		for c in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
			var q: Vector2 = to_skel * (s2.offset + c)
			lo = lo.min(q)
			hi = hi.max(q)
	if lo == Vector2.INF:
		return
	var shift := Vector2.ZERO
	if hi.x - lo.x > CANVAS - 2.0 * margin:
		shift.x = CANVAS / 2.0 - (lo.x + hi.x) / 2.0
	elif lo.x < margin:
		shift.x = margin - lo.x
	elif hi.x > CANVAS - margin:
		shift.x = CANVAS - margin - hi.x
	if hi.y > CANVAS - margin:
		shift.y = CANVAS - margin - hi.y
	hips.position += shift


func _pose(bones: Dictionary) -> void:
	var side := view != &"s" and view != &"n"
	match clip:
		&"walk", &"run":
			_gait(bones)
		&"windup", &"active", &"recovery":
			if has_move(move):
				_keyed(bones, side)
			else:
				_punch(bones, side)
		&"hit":
			_rot(bones, "torso", -_p("hit_lean", 10.0) * sin(pose * PI))
			_rot(bones, "head", -_p("hit_lean", 10.0) * 0.5 * sin(pose * PI))
		&"dodge":
			_dodge(bones, side)
		&"talk":
			_talk(bones, side)
		&"fall":
			_fall(bones, side)
		&"wai_khru":
			_wai_khru(bones, side)
		_:
			var b := sin(_time * TAU / _p("idle_period", 2.0))
			_move(bones, "chest", Vector2(0, b * _p("idle_breath", 2.0)))

func _flow_sample() -> bool:
	return String(piece(&"cape")) in _moves.get("cloth", {}).get("looks", [])


## A shared wave travels down all three overlapping pieces in rest-canvas space.
## Only the root rotates. This keeps their outlines and dye masks together.
func _flow_cloth(delta: float, bones: Dictionary) -> void:
	var c: Dictionary = _moves.get("cloth", {})
	if not _flow_sample() or not bones.has("cape_root") or not bones.has("cape_1"):
		var lateral := view != &"s" and view != &"n"
		# Cloth lags the body: the cape swings back with speed and keeps a little sway.
		var sway := sin(_time * 3.0) * _p("cape_sway", 3.0) + clampf(speed, 0.0, 8.0) * _p("cape_speed", 4.0)
		_rot(bones, "cape_root", sway * 0.3 * (1.0 if lateral else 0.0))
		_rot(bones, "cape_1", sway * 0.6)
		_rot(bones, "cape_2", sway)
		return
	var drive := clampf(speed / float(c.speed_ref), 0.0, 1.0)
	var impulse := 0.0
	if clip == &"windup": impulse = -pose * 0.35
	if clip == &"active": impulse = sin(PI * clampf(pose, 0.0, 1.0))
	if clip == &"dodge": impulse = 1.0
	_cloth_snap = lerpf(_cloth_snap, impulse, 1.0 - exp(-delta * float(c.response)))
	_cloth_drag = lerpf(_cloth_drag, drive, 1.0 - exp(-delta * float(c.release)))
	_cloth_phase = fposmod(_cloth_phase + delta * TAU / float(c.period) * (1.0 + float(c.flutter_rate) * _cloth_drag), TAU * 2.0)
	var side := view != &"n" and view != &"s"
	var pull := _cloth_drag * float(c.lift) + _cloth_snap * float(c.strike)
	if side:
		# The art is drawn flared. Let gravity bring it in as the wearer slows.
		var hang := float(c.get("idle_angle", {}).get(String(view), 0.0))
		var motion := clampf(_cloth_drag + maxf(_cloth_snap, 0.0), 0.0, 1.0)
		_rot(bones, "cape_root", pull + hang * (1.0 - motion))
	var wave := Vector4(_cloth_phase, c.travel, float(c.breeze) + float(c.gust) * (_cloth_drag + absf(_cloth_snap)), pull)
	var anchor: Vector2 = _rigs[view].joints.cape_root
	for key in ["cape_root", "cape_1", "cape_2"]:
		var cloth := sprite(view, &"cape", key)
		if cloth == null: continue
		var mat := cloth.material as ShaderMaterial
		var origin: Vector2 = cloth.offset + _rigs[view].joints[key] - anchor
		var segment := float(_rigs[view].joints[key].y - anchor.y)
		var step_y := float(_rigs[view].joints.cape_1.y - anchor.y)
		mat.set_shader_parameter("cloth_join", Vector3(segment, step_y, c.join_shift.get(String(view), 0.0)))
		mat.set_shader_parameter("cloth_origin", origin)
		mat.set_shader_parameter("cloth_wave", wave)
