## C-21 (owner 2026-12-15: "change the whole look to match the reference", taller build chosen over chibi;
## 2026-12-17 "finish it"): a taller, athletic warrior body in all five drawn views. About four heads tall, as in
## docs/art/reference/start-look-undercut-loincloth.png, drawn as original vector art with thick outlines and
## painted gradient shading. Same bone names as the warrior, so animation, gear slots and dye work unchanged.
##   warrior_tall/rig/s.json                       new joint positions
##   warrior_tall/body/s/<bone>.png (+ _mask.png)  bare body, red loincloth (mask red = skin)
##   warrior_tall/face/<id>/<v>/head.png (+ mask)  the C-17 head parts, scaled to the new head size
##   warrior_tall/pieces/<look>/<slot>/<v>/...     the warrior's gear ported: hats scaled like the head, other
##                                                 pieces stretched with the body (same y map as the joints)
## The front view is hand-placed; the other four views take the warrior's joints through the same height map.
## Run: godot --headless --path . --script tools/art/build_tall_c21.gd   (then --import)
## Deterministic: the same SVG always gives the same PNG.
extends SceneTree

const ROOT := "res://assets/paperdoll/warrior_tall"
const FACE_SRC := "res://assets/paperdoll/warrior/face"
const LINE := "#3c1a23"
const SKIN := "#ffc79a"
const SKIN_SH := "#e08a5c"
const SKIN_HI := "#fff1e2"
const CLOTH := "#8e1f27"
const CLOTH_SH := "#5a1118"
const CLOTH_HI := "#c0434a"
const STROKE := 3.6
## The C-17 head parts are drawn around the old head joint (256, 266); they shrink to HEAD_SCALE around the new one.
const OLD_HEAD := Vector2(256, 266)
const HEAD_SCALE := 0.68

const BONES := {
	"hips": ["root", [256, 262]], "torso": ["hips", [256, 240]], "chest": ["torso", [256, 205]],
	"neck": ["chest", [256, 166]], "head": ["neck", [256, 152]],
	"cape_root": ["chest", [256, 182]], "cape_1": ["cape_root", [256, 240]], "cape_2": ["cape_1", [256, 300]],
	"upper_arm_r": ["chest", [210, 184]], "forearm_r": ["upper_arm_r", [190, 236]], "hand_r": ["forearm_r", [186, 280]],
	"upper_arm_l": ["chest", [302, 184]], "forearm_l": ["upper_arm_l", [322, 236]], "hand_l": ["forearm_l", [326, 280]],
	"thigh_r": ["hips", [240, 270]], "shin_r": ["thigh_r", [219, 352]], "foot_r": ["shin_r", [205, 436]],
	"thigh_l": ["hips", [272, 270]], "shin_l": ["thigh_l", [293, 352]], "foot_l": ["shin_l", [307, 436]],
}
const ROOT_POS := [256, 474]


const OLD_ROOT := "res://assets/paperdoll/warrior"
const VIEWS := ["s", "se", "e", "ne", "n"]
## Old canvas y -> tall canvas y at the warrior's joints (head, neck, chest, torso, hips, knee, ankle, ground).
const Y_MAP := [[0.0, -29.0], [266.0, 152.0], [276.0, 166.0], [308.0, 205.0], [341.0, 240.0], [365.0, 262.0],
	[417.0, 352.0], [460.0, 436.0], [480.0, 474.0], [512.0, 520.0]]
## The tall arms are longer than the map gives: the forearm and hand drop by this much more.
const ARM_DROP := 10.0
## Per view: trunk centre shift, shoulder half-width, which side faces the camera (front / side / back).
const TRUNK := {"se": [4, 40, "front3"], "e": [3, 25, "side"], "ne": [-4, 40, "back3"], "n": [0, 46, "back"]}
## Toe direction per view (x, y) and length; the front view's feet are hand-drawn.
const FEET := {"se": [Vector2(0.85, 0.35), 20.0], "e": [Vector2(1.0, 0.12), 24.0], "ne": [Vector2(0.7, -0.05), 12.0], "n": [Vector2(0, 1), 6.0]}

var _rig_cache := {}


func _init() -> void:
	for v in VIEWS:
		DirAccess.make_dir_recursive_absolute("%s/body/%s" % [ROOT, v])
		_write_rig(v)
		var parts := _parts() if v == "s" else _view_parts(v)
		for bone in parts:
			_save(_doc(parts[bone], false), "%s/body/%s/%s.png" % [ROOT, v, bone])
			_save(_doc(parts[bone], true), "%s/body/%s/%s_mask.png" % [ROOT, v, bone])
	_scale_faces()
	_port_pieces()
	var f := FileAccess.open(ROOT + "/look.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema": "paperdoll_look@1", "hat_hair_cut_y": int(round(_head_y(175.0)))}, " ") + "\n")
	print("C-21 tall body: 5 views")
	quit()


static func map_y(y: float) -> float:
	for i in range(1, Y_MAP.size()):
		if y <= Y_MAP[i][0]:
			var a: Array = Y_MAP[i - 1]
			var b: Array = Y_MAP[i]
			return lerpf(a[1], b[1], (y - a[0]) / (b[0] - a[0]))
	return Y_MAP[-1][1]


## Inverse of map_y (the map only increases).
static func unmap_y(y: float) -> float:
	for i in range(1, Y_MAP.size()):
		if y <= Y_MAP[i][1]:
			var a: Array = Y_MAP[i - 1]
			var b: Array = Y_MAP[i]
			return lerpf(a[0], b[0], (y - a[1]) / (b[1] - a[1]))
	return Y_MAP[-1][0]


static func _drop(bone: String) -> float:
	return ARM_DROP if bone.begins_with("forearm") or bone.begins_with("hand") else 0.0


static func _head_y(old_y: float) -> float:
	return _j("head").y + (old_y - OLD_HEAD.y) * HEAD_SCALE


## Tall joints for a view: the front view as placed by hand, the others mapped from the warrior's rig.
func _joints(v: String) -> Dictionary:
	if _rig_cache.has(v):
		return _rig_cache[v]
	var out := {"root": Vector2(ROOT_POS[0], ROOT_POS[1])}
	if v == "s":
		for b in BONES:
			out[b] = _j(b)
	else:
		var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/rig/%s.json" % [OLD_ROOT, v]))
		for b in old.bones:
			var p: Array = old.bones[b].pos
			out[b] = Vector2(p[0], round(map_y(p[1]) + _drop(b)))
		out["head"] = _j("head")
		out["neck"] = _j("neck")
	_rig_cache[v] = out
	return out


func _write_rig(v: String) -> void:
	var j := _joints(v)
	var bones := {}
	for b in BONES:
		bones[b] = {"parent": BONES[b][0], "pos": [int(j[b].x), int(j[b].y)]}
	var rig := {"schema": "paperdoll_rig@1", "root": {"pos": ROOT_POS}, "view": v, "bones": bones}
	var f := FileAccess.open("%s/rig/%s.json" % [ROOT, v], FileAccess.WRITE)
	f.store_string(JSON.stringify(rig, " ") + "\n")


# --- The other four views: trunk shapes from a few numbers, limbs as tapered capsules between joints ------

func _view_parts(v: String) -> Dictionary:
	var j := _joints(v)
	var cx: float = 256.0 + TRUNK[v][0]
	var hw := float(TRUNK[v][1])
	var face: String = TRUNK[v][2]
	var out := {}
	var nw := 14.0 if face != "side" else 12.0
	out["neck"] = [["fill", "M%s 150 L%s 150 L%s 184 C%s 189 %s 189 %s 184 Z" % [_f(cx - nw), _f(cx + nw), _f(cx + nw + 4), _f(cx + 8), _f(cx - 8), _f(cx - nw - 4)]],
		["edge", "M%s 150 L%s 184" % [_f(cx - nw), _f(cx - nw - 4)]], ["edge", "M%s 150 L%s 184" % [_f(cx + nw), _f(cx + nw + 4)]]]
	var ch := "M%s 180 C%s 171 %s 169 %s 172 C%s 169 %s 171 %s 180 C%s 189 %s 207 %s 223 C%s 231 %s 233 %s 231 C%s 233 %s 231 %s 223 C%s 207 %s 189 %s 180 Z" % [
		_f(cx - hw + 2), _f(cx - hw * 0.6), _f(cx - hw * 0.25), _f(cx), _f(cx + hw * 0.25), _f(cx + hw * 0.6), _f(cx + hw - 2),
		_f(cx + hw + 7), _f(cx + hw + 5), _f(cx + hw - 4), _f(cx + hw * 0.6), _f(cx + hw * 0.25), _f(cx),
		_f(cx - hw * 0.25), _f(cx - hw * 0.6), _f(cx - hw + 4), _f(cx - hw - 5), _f(cx - hw - 7), _f(cx - hw + 2)]
	var tw := hw * 0.8
	var ww := hw * 0.6
	var to := "M%s 217 C%s 227 %s 227 %s 217 C%s 236 %s 250 %s 263 C%s 268 %s 268 %s 263 C%s 250 %s 236 %s 217 Z" % [
		_f(cx - tw), _f(cx - tw * 0.5), _f(cx + tw * 0.5), _f(cx + tw), _f(cx + tw - 2), _f(cx + ww + 3), _f(cx + ww),
		_f(cx + ww * 0.5), _f(cx - ww * 0.5), _f(cx - ww), _f(cx - ww - 3), _f(cx - tw + 2), _f(cx - tw)]
	var hp := hw * 0.7
	var hips_skin := "M%s 254 C%s 258 %s 258 %s 254 L%s 281 C%s 294 %s 301 %s 303 C%s 301 %s 294 %s 281 Z" % [
		_f(cx - hp), _f(cx - hp * 0.5), _f(cx + hp * 0.5), _f(cx + hp), _f(cx + hp + 3), _f(cx + hp * 0.5), _f(cx + hp * 0.2), _f(cx),
		_f(cx - hp * 0.2), _f(cx - hp * 0.5), _f(cx - hp - 3)]
	var band := "M%s 251 C%s 258 %s 258 %s 251 L%s 271 C%s 277 %s 277 %s 271 Z" % [
		_f(cx - hp - 4), _f(cx - hp * 0.5), _f(cx + hp * 0.5), _f(cx + hp + 4), _f(cx + hp + 5), _f(cx + hp * 0.5), _f(cx - hp * 0.5), _f(cx - hp - 5)]
	out["chest"] = [["skin", ch]]
	out["torso"] = [["skin", to]]
	out["hips"] = [["skin", hips_skin], ["cloth", band], ["line", "M%s 262 C%s 267 %s 267 %s 262" % [_f(cx - hp - 2), _f(cx - hp * 0.4), _f(cx + hp * 0.4), _f(cx + hp + 2)]]]
	match face:
		"front3":
			var px: float = cx + hw * 0.12
			out["chest"] += [["line", "M%s 213 C%s 224 %s 222 %s 211" % [_f(px - hw * 0.7), _f(px - hw * 0.45), _f(px - hw * 0.15), _f(px - 2)]],
				["line", "M%s 213 C%s 224 %s 222 %s 211" % [_f(px + hw * 0.62), _f(px + hw * 0.4), _f(px + hw * 0.12), _f(px + 2)]],
				["line", "M%s 191 L%s 213" % [_f(px), _f(px)]]]
			out["torso"] += [["line", "M%s 229 L%s 257" % [_f(px), _f(px)]], ["line", "M%s 237 Q%s 241 %s 237" % [_f(px - 11), _f(px), _f(px + 11)]],
				["line", "M%s 248 Q%s 251 %s 248" % [_f(px - 10), _f(px), _f(px + 10)]]]
			out["hips"] += [["cloth", "M%s 270 L%s 270 C%s 286 %s 300 %s 310 L%s 310 C%s 300 %s 286 %s 270 Z" % [
				_f(px - 13), _f(px + 13), _f(px + 19), _f(px + 17), _f(px + 10), _f(px - 10), _f(px - 17), _f(px - 19), _f(px - 13)]],
				["cloth_hi", "M%s 268 C%s 258 %s 258 %s 268 C%s 279 %s 279 %s 268 Z" % [_f(px - 13), _f(px - 13), _f(px + 13), _f(px + 13), _f(px + 13), _f(px - 13), _f(px - 13)]]]
		"side":
			out["chest"] += [["line", "M%s 198 C%s 212 %s 222 %s 222" % [_f(cx + hw - 3), _f(cx + hw + 2), _f(cx + hw - 4), _f(cx + hw - 14)]]]
			out["torso"] += [["line", "M%s 232 C%s 242 %s 252 %s 260" % [_f(cx + tw - 6), _f(cx + tw - 7), _f(cx + ww - 4), _f(cx + ww - 4)]]]
			out["hips"] += [["cloth", "M%s 266 L%s 266 C%s 284 %s 298 %s 306 L%s 300 C%s 290 %s 280 %s 266 Z" % [
				_f(cx + hp - 6), _f(cx + hp + 6), _f(cx + hp + 10), _f(cx + hp + 9), _f(cx + hp + 4), _f(cx + hp - 4), _f(cx + hp - 6), _f(cx + hp - 8), _f(cx + hp - 6)]]]
		"back3", "back":
			var sx: float = cx - (hw * 0.18 if face == "back3" else 0.0)
			out["chest"] += [["line", "M%s 182 L%s 228" % [_f(sx), _f(sx)]],
				["line", "M%s 192 C%s 204 %s 214 %s 220" % [_f(sx - hw * 0.62), _f(sx - hw * 0.66), _f(sx - hw * 0.5), _f(sx - hw * 0.3)]],
				["line", "M%s 192 C%s 204 %s 214 %s 220" % [_f(sx + hw * 0.62), _f(sx + hw * 0.66), _f(sx + hw * 0.5), _f(sx + hw * 0.3)]]]
			out["torso"] += [["line", "M%s 222 L%s 262" % [_f(sx), _f(sx)]]]
			out["hips"] += [["line", "M%s 272 L%s 298" % [_f(sx), _f(sx)]], ["cloth_hi", "M%s 256 C%s 252 %s 252 %s 256 C%s 264 %s 264 %s 256 Z" % [_f(sx - 8), _f(sx - 8), _f(sx + 8), _f(sx + 8), _f(sx + 8), _f(sx - 8), _f(sx - 8)]]]
	for side in ["r", "l"]:
		var ua: String = "upper_arm_" + side
		out[ua] = [["skin", _limb(j[ua], j["forearm_" + side], 30, 20, 5)]]
		out["forearm_" + side] = _limb_at(j["forearm_" + side], j["hand_" + side], 21, 16, 4)
		var hc: Vector2 = j["hand_" + side] + Vector2(0, 12)
		out["hand_" + side] = [["skin", "M%s A14 14 0 1 1 %s A14 14 0 1 1 %s Z" % [_p(hc + Vector2(-14, 0)), _p(hc + Vector2(14, 0)), _p(hc + Vector2(-14, 0))]],
			["line", "M%s L%s" % [_p(hc + Vector2(-10, -3)), _p(hc + Vector2(10, -3))]]]
		out["thigh_" + side] = _limb_at(j["thigh_" + side], j["shin_" + side], 46 if face != "side" else 42, 28, 7)
		out["shin_" + side] = _limb_at(j["shin_" + side], j["foot_" + side], 27, 17, 7)
		var a: Vector2 = j["foot_" + side]
		var dir: Vector2 = FEET[v][0]
		var toe: Vector2 = a + Vector2(0, 18) + dir.normalized() * float(FEET[v][1])
		out["foot_" + side] = [["skin", _limb(a + Vector2(0, -6), toe, 18, 17, 2)]]
	return out


func _limb_at(a: Vector2, b: Vector2, w0: float, w1: float, bulge: float) -> Array:
	return [["fill", _limb(a, b, w0, w1, bulge)], ["edge", _limb_edge(a, b, w0, w1, bulge)]]


# --- Shapes ------------------------------------------------------------------------------------------
# A part is a list of [kind, svg path]: skin (shaded skin, in the mask), cloth / cloth_sh / cloth_hi (loincloth,
# masked out), line (inner detail stroke), hi (soft highlight). Left limbs mirror the right ones about x = 256.

static func _limb(a: Vector2, b: Vector2, w0: float, w1: float, bulge: float) -> String:
	var dir := (b - a).normalized()
	var n := Vector2(-dir.y, dir.x)  # screen-left of the bone when it points down
	var a0 := a + n * w0 * 0.5
	var a1 := a - n * w0 * 0.5
	var b0 := b + n * w1 * 0.5
	var b1 := b - n * w1 * 0.5
	var mid := (a + b) * 0.5
	var c0 := mid + n * ((w0 + w1) * 0.25 + bulge)
	var c1 := mid - n * ((w0 + w1) * 0.25 + bulge * 0.35)
	return "M%s Q%s %s A%s %s 0 0 0 %s Q%s %s A%s %s 0 0 0 %s Z" % [
		_p(a0), _p(c0), _p(b0), _f(w1 * 0.5), _f(w1 * 0.5), _p(b1), _p(c1), _p(a1), _f(w0 * 0.5), _f(w0 * 0.5), _p(a0)]


## The outline of a limb without its top cap: the joint above hides the seam instead of showing a ring.
static func _limb_edge(a: Vector2, b: Vector2, w0: float, w1: float, bulge: float) -> String:
	var dir := (b - a).normalized()
	var n := Vector2(-dir.y, dir.x)
	var mid := (a + b) * 0.5
	return "M%s Q%s %s A%s %s 0 0 0 %s Q%s %s" % [
		_p(a + n * w0 * 0.5), _p(mid + n * ((w0 + w1) * 0.25 + bulge)), _p(b + n * w1 * 0.5), _f(w1 * 0.5), _f(w1 * 0.5),
		_p(b - n * w1 * 0.5), _p(mid - n * ((w0 + w1) * 0.25 + bulge * 0.35)), _p(a - n * w0 * 0.5)]


static func _limb_shapes(top: String, bottom: String, w0: float, w1: float, bulge: float) -> Array:
	return [["fill", _limb(_j(top), _j(bottom), w0, w1, bulge)], ["edge", _limb_edge(_j(top), _j(bottom), w0, w1, bulge)]]


static func _p(v: Vector2) -> String:
	return "%s %s" % [_f(v.x), _f(v.y)]


static func _f(x: float) -> String:
	return str(snappedf(x, 0.1))


static func _j(bone: String) -> Vector2:
	return Vector2(BONES[bone][1][0], BONES[bone][1][1])


func _parts() -> Dictionary:
	var out := {}
	out["neck"] = [["fill", "M241 150 L271 150 L276 184 C264 189 248 189 236 184 Z"],
		["edge", "M241 150 L236 184"], ["edge", "M271 150 L276 184"], ["line", "M246 174 C252 179 260 179 266 174"]]
	out["chest"] = [
		["skin", "M214 180 C228 171 244 169 256 172 C268 169 284 171 298 180 C307 189 305 207 296 223 C284 231 268 233 256 231 C244 233 228 231 216 223 C207 207 205 189 214 180 Z"],
		["line", "M224 213 C236 224 249 222 254 211"], ["line", "M288 213 C276 224 263 222 258 211"],
		["line", "M256 191 L256 213"], ["line", "M233 182 C242 186 249 186 253 184"], ["line", "M279 182 C270 186 263 186 259 184"],
		["hi", "M228 196 C234 190 244 190 248 196 C244 202 234 202 228 196 Z"]]
	out["torso"] = [
		["skin", "M219 217 C231 227 281 227 293 217 C291 236 287 250 285 263 C272 268 240 268 227 263 C225 250 221 236 219 217 Z"],
		["line", "M256 229 L256 257"], ["line", "M243 237 Q256 241 269 237"], ["line", "M245 248 Q256 251 267 248"],
		["line", "M254 258 Q256 261 258 258"], ["line", "M229 235 C232 245 233 254 236 262"], ["line", "M283 235 C280 245 279 254 276 262"]]
	out["hips"] = [
		["skin", "M224 254 C240 258 272 258 288 254 L291 281 C279 294 267 301 256 303 C245 301 233 294 221 281 Z"],
		["cloth", "M223 251 C239 258 273 258 289 251 L290 271 C273 277 239 277 222 271 Z"],
		["cloth_sh", "M268 256 C276 257 283 255 289 251 L290 271 C283 274 276 275 268 275 Z"],
		["line", "M226 262 C242 267 270 267 286 262"],
		["cloth", "M241 270 L271 270 C278 286 276 300 268 310 L244 310 C236 300 234 286 241 270 Z"],
		["line", "M250 280 C247 290 248 300 251 308"], ["line", "M262 280 C265 290 264 300 261 308"], ["line", "M256 282 L256 308"],
		["cloth_hi", "M241 268 C241 258 271 258 271 268 C271 279 241 279 241 268 Z"],
		["line", "M250 264 C252 270 260 270 262 264"]]
	var right := {
		"upper_arm_r": [["skin", _limb(_j("upper_arm_r"), _j("forearm_r"), 32, 20, 6)]] + [["hi", "M203 192 C205 186 214 184 216 190 C214 198 205 200 203 192 Z"]],
		"forearm_r": _limb_shapes("forearm_r", "hand_r", 21, 16, 4) + [["line", "M184 246 C182 256 182 264 184 272"]],
		"hand_r": [["skin", "M173 281 C172 274 198 273 199 281 C203 286 203 296 199 300 C196 308 176 309 172 301 C168 295 169 286 173 281 Z"],
			["line", "M175 289 C183 291 191 291 198 289"], ["line", "M181 290 L181 297"], ["line", "M188 291 L188 298"], ["line", "M194 290 L194 297"]],
		"thigh_r": _limb_shapes("thigh_r", "shin_r", 48, 29, 8) + [["line", "M224 336 C228 344 234 346 238 342"]],
		"shin_r": _limb_shapes("shin_r", "foot_r", 28, 17, 8) + [["line", "M212 368 C210 382 210 396 212 410"]],
		"foot_r": [["skin", "M196 428 L214 428 L215 451 C215 462 205 470 189 470 C177 470 173 463 178 457 C186 451 193 446 196 428 Z"],
			["line", "M183 462 L183 468"], ["line", "M190 462 L190 469"], ["line", "M197 461 L197 468"]],
	}
	for bone in right:
		out[bone] = right[bone]
		out[bone.replace("_r", "_l")] = _mirror(right[bone])
	return out


## The same shapes flipped about x = 256 (drawn inside a mirrored group).
static func _mirror(shapes: Array) -> Array:
	var out := []
	for s in shapes:
		out.append([s[0], s[1], true])
	return out


static func _doc(shapes: Array, mask: bool) -> String:
	var body := ""
	for s in shapes:
		var kind: String = s[0]
		var d: String = s[1]
		var el := ""
		match kind:
			"fill":
				el = '<path d="%s" fill="%s" stroke="none"/>' % [d, "#ff0000" if mask else "url(#skin)"]
			"edge":
				if mask: continue
				el = '<path d="%s" fill="none" stroke="%s" stroke-width="%s"/>' % [d, LINE, STROKE]
			"skin":
				el = '<path d="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % [d, "#ff0000" if mask else "url(#skin)", "none" if mask else LINE, STROKE]
			"cloth", "cloth_sh", "cloth_hi":
				var c: String = {"cloth": "url(#cloth)", "cloth_sh": CLOTH_SH, "cloth_hi": CLOTH_HI}[kind]
				var op: String = {"cloth": "1", "cloth_sh": ".7", "cloth_hi": "1"}[kind]
				el = '<path d="%s" fill="%s" fill-opacity="%s" stroke="%s" stroke-width="%s"/>' % [d, "#000000" if mask else c, "1" if mask else op, "none" if mask or kind == "cloth_sh" else LINE, STROKE]
			"line":
				if mask: continue
				el = '<path d="%s" fill="none" stroke="%s" stroke-width="2" stroke-opacity=".55"/>' % [d, LINE]
			"hi":
				if mask: continue
				el = '<path d="%s" fill="%s" fill-opacity=".45" stroke="none"/>' % [d, SKIN_HI]
		if s.size() > 2 and s[2]:
			el = '<g transform="translate(512 0) scale(-1 1)">%s</g>' % el
		body += el
	return """<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">
<defs>
<linearGradient id="skin" x1="0" y1="0" x2="1" y2=".25"><stop offset="0" stop-color="%s"/><stop offset=".35" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>
<linearGradient id="cloth" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>
</defs>
<g stroke-linejoin="round" stroke-linecap="round">%s</g></svg>""" % [SKIN_HI, SKIN, SKIN_SH, CLOTH_HI, CLOTH, body]


func _save(svg: String, path: String) -> void:
	var img := Image.new()
	assert(img.load_svg_from_string(svg, 2.0) == OK, path)
	img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	assert(img.save_png(path) == OK, path)


## Every C-17 head part (front view), shrunk around the head joint and moved to the new one.
func _scale_faces() -> void:
	var head := _j("head")
	for id in DirAccess.get_directories_at(FACE_SRC):
		for v in VIEWS:
			var dst := "%s/face/%s/%s" % [ROOT, id, v]
			for f in ["head.png", "head_mask.png"]:
				var src := "%s/%s/%s/%s" % [FACE_SRC, id, v, f]
				if FileAccess.file_exists(src):
					DirAccess.make_dir_recursive_absolute(dst)
					_scale_head(src, dst + "/" + f)


## One head-bone image shrunk to HEAD_SCALE around the old head joint and moved to the new one.
func _scale_head(src: String, dst: String) -> void:
	var head := _j("head")
	var img := Image.load_from_file(ProjectSettings.globalize_path(src))
	img.convert(Image.FORMAT_RGBA8)
	var size := int(round(512 * HEAD_SCALE))
	img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	var at := Vector2i((head - OLD_HEAD * HEAD_SCALE).round())
	var out := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var src_rect := Rect2i(maxi(0, -at.x), maxi(0, -at.y), size, size)
	out.blit_rect(img, src_rect, Vector2i(maxi(0, at.x), maxi(0, at.y)))
	out.save_png(dst)


## The warrior's gear on the tall body: hats scale like the head; every other piece is stretched down the
## canvas with the same height map as the joints (plus the arm drop), so it stays on its bone. Plain starter
## clothes and sandals are rebuilt from the tall body by tools/art/starter_clothes_c18.py --root warrior_tall.
func _port_pieces() -> void:
	var base := OLD_ROOT + "/pieces"
	for look in DirAccess.get_directories_at(base):
		if look in ["starter_plain", "sandals_plain"]:
			continue
		for slot in DirAccess.get_directories_at(base.path_join(look)):
			for v in DirAccess.get_directories_at("%s/%s/%s" % [base, look, slot]):
				var dir := "%s/%s/%s/%s" % [base, look, slot, v]
				var dst := "%s/pieces/%s/%s/%s" % [ROOT, look, slot, v]
				DirAccess.make_dir_recursive_absolute(dst)
				for f in DirAccess.get_files_at(dir):
					if not f.ends_with(".png"):
						continue
					if slot == "head":
						_scale_head(dir.path_join(f), dst.path_join(f))
					else:
						_stretch(dir.path_join(f), dst.path_join(f), _drop(f.get_basename().trim_suffix("_mask")))


func _stretch(src: String, dst: String, drop: float) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(src))
	img.convert(Image.FORMAT_RGBA8)
	var out := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	for y in 512:
		var sy := unmap_y(float(y) - drop)
		var y0 := int(floor(sy))
		if y0 < 0 or y0 >= 511:
			continue
		var t := sy - y0
		for x in 512:
			var c := img.get_pixel(x, y0).lerp(img.get_pixel(x, y0 + 1), t)
			if c.a > 0.0:
				out.set_pixel(x, y, c)
	out.save_png(dst)
