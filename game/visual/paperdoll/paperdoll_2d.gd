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
const DYE_SHADER := preload("res://game/visual/paperdoll/paperdoll_dye.gdshader")
const LAYERS_PATH := "res://data/defs/visual/paperdoll_layers.json"
const ANIMS_PATH := "res://data/defs/visual/paperdoll_anims.json"
const PIECE_SLOTS: Array[StringName] = [&"top", &"bottom", &"cape"]
## Weapon art name for a base view seen mirrored (WP-A.2s-r1).
const MIRROR_NAMES := {&"se": &"sw", &"e": &"w", &"ne": &"nw"}
const CHANNELS: Array[StringName] = [&"primary", &"secondary", &"accent"]

@export var art_root := "res://assets/paperdoll/warrior"
@export var weapons_root := "res://assets/paperdoll/weapons"

## Set by the AnimationPlayer (see PaperDollModel): current clip and its progress 0..1.
var clip: StringName = &"idle"
var pose: float = 0.0
var speed: float = 0.0          # horizontal speed in m/s, for cloth sway
var view: StringName = &"s"
var mirrored := false

var _rigs := {}                 # view -> {"root": Node2D, "bones": {name: Bone2D}, "rest": {name: Vector2 rot}}
var _flip: Node2D
var _layers := {}               # view -> {"<slot>:<bone>": z}
var _anims := {}
var _pieces := {}               # slot -> look
var _weapon: StringName = &""
var _dye := {}                  # slot -> {channel: Color}
var _sprites := {}              # view -> {"<slot>:<bone>": Sprite2D}
var _tex_cache := {}
var _atlas := {}
var _sheets := {}
var _time := 0.0


func _ready() -> void:
	_flip = Node2D.new()
	_flip.name = "Flip"
	add_child(_flip)
	_layers = _load_layers()
	var layout: Variant = _json(art_root + "/atlas/layout.json")
	_atlas = layout if layout is Dictionary else {}
	var a: Variant = _json(ANIMS_PATH)
	_anims = a if a is Dictionary else {}
	for v in VIEWS:
		_build_view(v)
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
	_rigs[v] = {"root": root, "bones": bones, "joints": joints, "sockets": sockets, "cape_dx": rig.get("cape_edge_dx"), "trim": rig.get("cape_trim", [])}
	_sprites[v] = {}
	for bone in bones:
		_sprite(v, &"body", bone, "%s/body/%s/%s" % [art_root, v, bone])
	_refresh_view(v)


# Read the authored cell once. Both feet share the same trimmed texture.
func _atlas_piece(v: StringName, slot: StringName, look: StringName, bone: String) -> Dictionary:
	var name := bone.trim_suffix("_l").trim_suffix("_r")
	var extra: Dictionary = _atlas.get("parts", {}).get(name, {})
	if look == &"warrior_100" and extra.get("slot") == slot:
		var r: Array = extra.rect
		var size: Array = extra.size
		var offset: Array = extra.offset
		var key := "part:" + name
		if not _tex_cache.has(key):
			var part := _part(art_root + "/atlas/parts.png", Rect2i(r[0], r[1], r[2], r[3]))
			if not part.tex:
				return {}
			var img: Image = part.tex.get_image()
			img.resize(size[0], size[1], Image.INTERPOLATE_LANCZOS)
			_tex_cache[key] = {"tex": ImageTexture.create_from_image(img), "offset": Vector2(offset[0], offset[1])}
		return _tex_cache[key]
	if not _atlas.has(slot) or not _atlas[slot].rows.has(look):
		return {}
	if not ((slot == &"feet" and bone in ["foot_l", "foot_r"]) or (slot == &"top" and bone == "chest")):
		return {}
	var spec: Dictionary = _atlas[slot]
	var col := VIEWS.find(v)
	var row := int(spec.rows[look])
	var path := "%s/atlas/%s.png" % [art_root, slot]
	var key := "%s:%s:%d" % [path, v, row]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var sheet: Image = _sheets.get(path)
	if sheet == null:
		if not FileAccess.file_exists(path) and not ResourceLoader.exists(path):
			return {}
		var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
		sheet = texture.get_image() if texture else Image.load_from_file(path)
		if not sheet:
			return {}
		if sheet.is_compressed():
			sheet.decompress()
		_sheets[path] = sheet
	var rect: Array = spec.rects[row * VIEWS.size() + col]
	var img := sheet.get_region(Rect2i(rect[0], rect[1], rect[2], rect[3]))
	var size := Vector2i(spec.size[col][0], spec.size[col][1])
	img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var entry := {"tex": ImageTexture.create_from_image(img), "offset": Vector2(-size.x * float(spec.anchor[col]), float(spec.sole) - size.y)}
	_tex_cache[key] = entry
	return entry



func look_is_single_cape() -> bool:
	return _atlas.has("parts") and piece(&"cape") == &"warrior_100"


func _sprite(v: StringName, slot: StringName, bone: String, base_path: String) -> void:
	var key := "%s:%s" % [slot, bone]
	var rig: Dictionary = _rigs[v]
	var spr: Sprite2D = _sprites[v].get(key)
	var part := _atlas_piece(v, slot, piece(slot), bone)
	var from_sheet := not part.is_empty()
	if slot == &"cape" and look_is_single_cape() and bone != "cape_root":
		part = {"tex": null}
	elif not from_sheet:
		part = _part(base_path + ".png")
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
			spr.z_index = int(z_list.get("body:" + bone if slot == &"feet" or bone.begins_with("forearm") else key, 0))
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
	spr.offset = part.offset if from_sheet else Vector2(part.rect.position) - rig.joints[bone]
	spr.visible = true
	if slot == &"top" and bone.begins_with("upper_arm"):
		spr.flip_h = from_sheet and rig.joints[bone].x > rig.joints.chest.x
	var mask: Texture2D = null if from_sheet else _part(base_path + "_mask.png", part.rect).get("tex")
	var m := spr.material as ShaderMaterial
	m.set_shader_parameter("has_mask", mask != null)
	m.set_shader_parameter("mask_tex", mask)
	_apply_dye(slot, spr)
	if slot == &"cape" and bone == "cape_root":
		var cloth := spr.get_node_or_null("Silk")
		if cloth:
			cloth.visible = from_sheet
		spr.self_modulate.a = 0.0 if from_sheet else 1.0
	if slot == &"cape" and from_sheet:
		spr.region_enabled = false
		spr.transform = Transform2D.IDENTITY
		(m as ShaderMaterial).set_shader_parameter("panel_edge", Vector3.ZERO)
		if v in [&"s", &"n"]:
			spr.offset.x = -spr.texture.get_width() * float(_atlas.cloth.anchor)
		if not spr.has_node("Silk"):
			var silk := preload("res://game/visual/paperdoll/cape_cloth.gd").new()
			silk.name = "Silk"
			spr.add_child(silk)
			silk.bind(spr, _atlas.cloth)
	elif slot == &"cape" and rig.cape_dx != null:
		_align_panel(float(rig.cape_dx), bone, spr, rig.joints, rig.trim)


# Match painted edge offsets in the warrior atlas. Keep the UVs of the
# original cropped texture so the dye mask follows the same border.
func _align_panel(drift: float, bone: String, spr: Sprite2D, joints: Dictionary, trim: Array) -> void:
	if not joints.has("cape_1") or not joints.has("cape_root"):
		return
	var span: float = joints.cape_1.y - joints.cape_root.y
	if span <= 0.0:
		return
	var basis := Transform2D.IDENTITY
	basis.y.x = drift / span
	spr.transform = basis
	var size := spr.texture.get_size()
	# Ignore backing tabs outside the painted outline at the lower joint.
	if trim.size() == 3 and bone != "cape_2":
		var origin: Vector2 = joints[bone] + spr.offset
		var edge := float(trim[0 if bone == "cape_root" else 1])
		var y: float = joints[bone].y + span - 7.0 - origin.y
		(spr.material as ShaderMaterial).set_shader_parameter("panel_edge", Vector3(edge - origin.x, y, trim[2]))
	var start := 0.0 if bone == "cape_root" else maxf(0.0, -spr.offset.y)
	if bone != "cape_2":
		size.y = minf(size.y, span - spr.offset.y + 1.0)
	if size.y <= start:
		spr.region_enabled = false
		return
	spr.region_rect = Rect2(0, start, size.x, size.y - start)
	spr.offset.y += start
	spr.region_enabled = true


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
	for slot in piece_slots():
		var look: StringName = _pieces.get(slot, &"")
		for bone in bones:
			if look == &"":
				_sprite(v, slot, bone, "")
			else:
				_sprite(v, slot, bone, "%s/pieces/%s/%s/%s/%s" % [art_root, look, slot, v, bone])
	var rig: Dictionary = _rigs[v]
	for arm: String in ["forearm_r", "forearm_l"]:
		var guard := sprite(v, &"top", arm)
		var hand := arm.replace("forearm", "hand")
		if guard and rig.joints.has(hand):
			var delta: Vector2 = rig.joints[hand] - rig.joints[arm]
			guard.rotation = Vector2.DOWN.angle_to(delta)
			guard.scale.y = delta.length() / (guard.texture.get_height() + guard.offset.y)
		var wrap: Sprite2D = _sprites[v].get("body:" + arm)
		if wrap:
			wrap.visible = guard == null
	for foot in ["foot_l", "foot_r"]:
		var base: Sprite2D = _sprites[v].get("body:" + foot)
		if base:
			base.visible = sprite(v, &"feet", foot) == null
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


func _load_layers() -> Dictionary:
	var out := {}
	var data: Variant = _json(LAYERS_PATH)
	if not data is Dictionary or not data.get("views") is Dictionary:
		return out
	for v in data.views:
		var z := {}
		var list: Array = data.views[v]
		for i in list.size():
			z[String(list[i])] = i - list.size()
		out[StringName(v)] = z
	return out


static func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null


# --- Wardrobe ---------------------------------------------------------------------------------------

## Piece slots this renderer draws.
func piece_slots() -> Array[StringName]:
	var slots := PIECE_SLOTS.duplicate()
	if _atlas.has("feet"):
		slots.append(&"feet")
	return slots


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
	if not _rigs.has(v):
		return
	var changed := v != view or mirror != mirrored
	if v != view and look_is_single_cape():
		var old := sprite(view, &"cape", "cape_root")
		var next := sprite(v, &"cape", "cape_root")
		if old and next and old.has_node("Silk") and next.has_node("Silk"):
			var source := old.get_node("Silk")
			var target := next.get_node("Silk")
			target.clock = source.clock
			target.angles = source.angles.duplicate()
			target.rates = source.rates.duplicate()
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
	if look_is_single_cape():
		var panel := sprite(view, &"cape", "cape_root")
		if panel and panel.has_node("Silk"):
			panel.get_node("Silk").advance(delta, speed, view not in [&"s", &"n"])
	for suffix in ["_l", "_r"]:
		_fit_link("thigh" + suffix, bones.get("shin" + suffix))
		_fit_link("shin" + suffix, bones.get("foot" + suffix))


# The projected stride changes the distance between joints. Match both
# painted layers to the new endpoint without scaling the child bones.
func _fit_link(link: String, end: Bone2D) -> void:
	if end == null or is_zero_approx(end.rest.origin.y):
		return
	var fit := Transform2D.IDENTITY
	fit.y += (end.position - end.rest.origin) / end.rest.origin.y
	for slot in [&"body", &"bottom"]:
		var layer := sprite(view, slot, link)
		if layer:
			layer.transform = fit


func _p(key: String, fallback: float) -> float:
	var clips: Dictionary = _anims.get("clips", {})
	if _tracking and clip in [&"walk", &"run", &"idle"]:
		var base := float(_anims.get("defaults", {}).get(key, fallback))
		return lerpf(float(clips.get("walk", {}).get(key, base)), float(clips.get("run", {}).get(key, base)), _run_mix)
	var c: Dictionary = clips.get(String(clip), {})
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
var _motion := 0.0
var _run_mix := 0.0
var _weight := 1.0


func _advance_stride(delta: float) -> void:
	var model := get_node_or_null("../..") as PaperDollModel
	var moving := clip in [&"walk", &"run"]
	var player := model.get_node("AnimationPlayer") as AnimationPlayer if model else null
	var scrub := delta <= 0.0 or (player != null and (not player.is_playing() or player.speed_scale == 0.0))
	if scrub or (not moving and clip != &"idle") or (moving and speed <= 0.0 and not _tracking and player != null):
		_tracking = false
		_motion = 0.0
		_weight = 1.0
		_stride_phase = pose
		return
	var live := moving and speed > 0.0
	var fade := _p("start_time", 0.16) if live else _p("stop_time", 0.20)
	_motion = move_toward(_motion, 1.0 if live else 0.0, delta / maxf(fade, 0.001))
	_weight = smoothstep(0.0, 1.0, _motion)
	if live and not _tracking:
		_stride_phase = 0.0
		_run_mix = float(clip == &"run")
	_tracking = live or _motion > 0.0
	if live:
		_run_mix = move_toward(_run_mix, float(clip == &"run"), delta / maxf(_p("transition_time", 0.18), 0.001))
		_stride_phase = fposmod(_stride_phase + delta * _cadence(speed), 1.0)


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
	var travel := _weight * stride * (support * 0.5 - phase + smoothstep(0.0, 1.0, u))
	var lift := _weight * _p("clearance", 16.0) * pow(sin(PI * u), 2.0)
	var origin := skel.to_local(thigh.global_position)
	var rest: Vector2 = rig.joints["foot" + suffix]
	var end := rest + forward * travel - Vector2(0, lift)
	var span := Vector2(travel, rest.y - origin.y - lift)
	var a := shin.rest.origin.y
	var b := foot.rest.origin.y
	var length := maxf(span.length(), 0.001)
	var along := (a*a - b*b + length*length) / (2.0 * length)
	# Smooth the fully extended knee instead of snapping into a straight leg.
	var bend_sq := a*a - along*along
	var softness := pow(_p("knee_softness", 5.0), 2.0)
	var bend := sqrt(maxf(0.0, 0.5 * (bend_sq + sqrt(bend_sq*bend_sq + softness*softness))))
	var knee := origin.lerp(end, along / length)
	knee += (forward * span.y - Vector2.DOWN * span.x) * (bend / length)
	var rest_knee: Vector2 = rig.joints["shin" + suffix]
	knee = rest_knee.lerp(knee, _weight)
	var hip: Bone2D = bones.hips
	thigh.rotation = shin.rest.origin.angle_to(knee - origin) - hip.rotation
	shin.position = (knee - origin).rotated(-thigh.rotation - hip.rotation)
	var calf := foot.rest.origin.angle_to(end - knee)
	shin.rotation = calf - thigh.rotation - hip.rotation
	foot.position = (end - knee).rotated(-calf)
	foot.rotation = -calf + deg_to_rad(_weight * _p("toe_roll", 14.0) * forward.x * sin(TAU * u) * sin(PI * u))


func _gait(bones: Dictionary) -> void:
	# Mirroring swaps the anatomical legs, never the clock.
	var local_phase := fposmod(_stride_phase + (0.5 if mirrored else 0.0), 1.0)
	var cycle := local_phase * TAU
	var swing := cos(cycle)
	var side := 1.0 if view == &"e" else (0.0 if view in [&"s", &"n"] else sqrt(0.5))
	var depth := 1.0 if view in [&"s", &"se"] else -1.0
	var forward := Vector2(side, depth * sqrt(1.0 - side*side) * _p("depth", 0.36))
	var twist := _weight * _p("twist", 1.5) * swing
	var drop := _p("compression", 9.0) - _p("bob", 6.0) * pow(sin(cycle), 2.0)
	_move(bones, "hips", Vector2.DOWN * drop * _weight)
	_rot(bones, "hips", twist)
	_rot(bones, "torso", -2.0 * twist)
	_rot(bones, "head", twist)
	_step_leg(bones, "_l", local_phase, forward)
	_step_leg(bones, "_r", fposmod(local_phase + 0.5, 1.0), forward)
	var arm := _weight * _p("arm_swing", 18.0) * cos(cycle - 0.15)
	_rot(bones, "upper_arm_l", arm * (0.25 + 0.75 * side))
	_rot(bones, "upper_arm_r", -arm * (0.25 + 0.75 * side))


func _pose(bones: Dictionary) -> void:
	var side := view != &"s" and view != &"n"
	match clip:
		&"walk", &"run":
			_gait(bones)
		&"windup", &"active", &"recovery":
			_punch(bones, side)
		&"hit":
			_rot(bones, "torso", -_p("hit_lean", 10.0) * sin(pose * PI))
			_rot(bones, "head", -_p("hit_lean", 10.0) * 0.5 * sin(pose * PI))
		&"dodge":
			_dodge(bones, side)
		_:
			if _tracking:
				_gait(bones)
			var b := (1.0 - _weight if _tracking else 1.0) * sin(_time * TAU / _p("idle_period", 2.0))
			_move(bones, "chest", Vector2(0, b * _p("idle_breath", 2.0)))
	# The three overlapping panels share one canvas. Rotate around the collar
	# so their common borders stay registered throughout the stride.
	if look_is_single_cape():
		return
	var breeze := sin(_time * 3.0) * _p("cape_sway", 3.0)
	var trail := clampf(speed, 0.0, 8.0) * _p("cape_speed", 4.0)
	_rot(bones, "cape_root", breeze + (trail if side else 0.0))
