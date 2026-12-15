## C-17 (owner reference 2026-12-15, docs/art/reference/start-look-undercut-loincloth.png): the warrior's head
## as swappable layers, drawn as original vector art on the existing 512px rig canvas (head bone).
##   face/<id>/<view>/head.png   face shape, ears and nose (mask red = skin)
##   eyes/<id>/<view>/head.png   eyes and brows (mask red = iris); none in the back views
##   mouth/<id>/<view>/head.png  mouth and blush; none in the back views
##   hair/<id>/<view>/head.png   hair (grey ramp, coloured by dye; mask red = hair)
## Ids and colours live in data/defs/visual/appearance.json. Run:
##   godot --headless --path . --script tools/art/build_base_c17.gd
## Deterministic: the same SVG always gives the same PNG.
extends SceneTree

const ROOT := "res://assets/paperdoll/warrior/face"
const VIEWS := ["s", "se", "e", "ne", "n"]
const LINE := "#3c1a23"
const SKIN := "#ffc18b"
const SKIN_SH := "#ed905f"
const SKIN_HI := "#ffe0bf"
const HAIR_HI := "#d4d4dc"
const HAIR_LINE := "#241c22"
const STUBBLE := "#9c8580"
const FACES := ["face_round", "face_oval", "face_square", "face_sharp"]
const EYES := ["eyes_bold", "eyes_round", "eyes_narrow", "eyes_sharp", "eyes_calm", "eyes_wide"]
const MOUTHS := ["mouth_smile", "mouth_grin", "mouth_neutral", "mouth_smirk", "mouth_shout", "mouth_serious"]
const HAIRS := ["hair_undercut", "hair_topknot", "hair_short", "hair_long", "hair_shaved"]
## Where the eyes and mouth sit per view: [eye1 x, eye2 x, eye2 width, mouth x, blush x list].
const FEATURES := {
	"s": {"eyes": [[234, 1.0, 0.0], [278, 1.0, 0.0]], "brows": [[234, 1.0, false], [278, 1.0, true]], "mouth": 256, "blush": [222, 290]},
	"se": {"eyes": [[248, 1.0, 0.0], [294, 0.72, 1.5]], "brows": [[248, 1.0, false], [294, 0.75, true]], "mouth": 284, "blush": [236]},
	"e": {"eyes": [[300, 0.6, 2.5]], "brows": [[300, 0.7, false]], "mouth": 305, "blush": [284]},
}


func _initialize() -> void:
	for v in VIEWS:
		for id in FACES:
			_layer(face_svg(id, v), ["url(#skin)", SKIN], "%s/%s/%s" % [ROOT, id, v])
		for id in HAIRS:
			_layer(hair_svg(id, v), ["url(#hair)", HAIR_HI], "%s/%s/%s" % [ROOT, id, v])
		if FEATURES.has(v):
			for id in EYES:
				_layer(eyes_svg(id, v), ["url(#iris)"], "%s/%s/%s" % [ROOT, id, v])
			for id in MOUTHS:
				_layer(mouth_svg(id, v), [], "%s/%s/%s" % [ROOT, id, v])
	quit()


## Saves head.png and, when `red` names fills, head_mask.png (those fills red, everything else clear).
func _layer(body: String, red: Array, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_save(_doc(body), dir + "/head.png")
	if red.is_empty():
		return
	var m := body
	for f in red:
		m = m.replace('fill="%s"' % f, 'fill="#MASK"')
	var re := RegEx.new()
	re.compile('fill="(#[0-9a-fA-F]{3,6}|url\\(#[a-z]+\\)|white)"')
	m = re.sub(m, 'fill="none"', true)
	m = m.replace('fill="#MASK"', 'fill="#ff0000"')
	re.compile('stroke="[^"]*"')
	m = re.sub(m, 'stroke="none"', true)
	m = m.replace('<g stroke-linejoin', '<g stroke="none" stroke-linejoin')
	_save(_doc(m, true), dir + "/head_mask.png")


func _save(svg: String, path: String) -> void:
	var img := Image.new()
	assert(img.load_svg_from_string(svg, 2.0) == OK, path)
	img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	assert(img.save_png(path) == OK, path)


static func _doc(body: String, mask: bool = false) -> String:
	return """<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">
<defs>
<radialGradient id="skin" cx=".42" cy=".38" r=".75"><stop offset="0" stop-color="%s"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>
<linearGradient id="hair" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b4b4be"/><stop offset=".5" stop-color="#7c7c86"/><stop offset="1" stop-color="#4a4a52"/></linearGradient>
<radialGradient id="iris" cx=".5" cy=".62" r=".6"><stop offset="0" stop-color="#f4c060"/><stop offset=".55" stop-color="#c27a22"/><stop offset="1" stop-color="#6b3510"/></radialGradient>
</defs>
<g %sstroke-linejoin="round" stroke-linecap="round">%s</g></svg>""" % [SKIN_HI, SKIN, SKIN_SH, "" if mask else 'stroke="%s" ' % LINE, body]


static func _ear(x: float, y: float, flip: bool = false) -> String:
	var d := -1.0 if flip else 1.0
	return '<path d="M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1fZ" fill="%s" stroke-width="2.5"/><path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width="2.5"/>' % [
		x, y - 15, x - 14 * d, y - 18, x - 16 * d, y + 12, x - 2 * d, y + 16, x + 4 * d, y + 8, x + 4 * d, y - 8, x, y - 15, SKIN,
		x - 4 * d, y - 6, x - 9 * d, y + 1, x - 3 * d, y + 8, SKIN_SH]


# --- Face shape ---------------------------------------------------------------------------------------

func face_svg(id: String, v: String) -> String:
	var b := ""
	match v:
		"s":
			b += _ear(196, 236) + _ear(316, 236, true)
			var path: String = {
				"face_round": "M190 206 C190 254 218 284 256 287 C294 284 322 254 322 206 C322 166 294 140 256 140 C218 140 190 166 190 206Z",
				"face_oval": "M196 206 C196 258 224 290 256 294 C288 290 316 258 316 206 C316 166 290 140 256 140 C222 140 196 166 196 206Z",
				"face_square": "M190 206 C190 248 202 276 232 285 L280 285 C310 276 322 248 322 206 C322 166 294 140 256 140 C218 140 190 166 190 206Z",
				"face_sharp": "M192 206 C194 246 226 278 256 293 C286 278 318 246 320 206 C320 166 294 140 256 140 C218 140 192 166 192 206Z",
			}[id]
			b += '<path d="%s" fill="url(#skin)" stroke-width="3"/>' % path
			b += '<path d="M255 252 L258 256" fill="none" stroke="%s" stroke-width="2"/>' % SKIN_SH
		"se":
			b += _ear(200, 240)
			var chin: String = {"face_round": "222 284 262 287 C296 284", "face_oval": "226 290 262 293 C294 288",
				"face_square": "206 276 240 285 L282 284 C304 276", "face_sharp": "228 278 264 293 C292 280"}[id]
			b += '<path d="M194 206 C194 252 %s 318 256 320 212 L322 224 C324 172 298 140 258 140 C220 140 194 166 194 206Z" fill="url(#skin)" stroke-width="3"/>' % chin
		"e":
			var jaw: String = {"face_round": "C316 262 306 278 290 285 C274 291 260 288 250 280", "face_oval": "C316 266 306 284 292 291 C276 296 260 292 250 282",
				"face_square": "C316 262 310 280 296 286 L262 288 C256 286 252 284 250 280", "face_sharp": "C314 262 304 280 294 292 C280 292 262 288 250 280"}[id]
			b += '<path d="M186 206 C186 162 216 138 254 138 C294 138 318 170 318 210 L326 238 L318 244 %s C216 270 186 248 186 206Z" fill="url(#skin)" stroke-width="3"/>' % jaw
			b += _ear(244, 240)
		"ne":
			b += '<path d="M192 208 C192 166 220 140 258 140 C296 140 322 168 322 208 C322 250 300 278 266 284 C230 286 192 252 192 208Z" fill="url(#skin)" stroke-width="3"/>'
			b += _ear(300, 240, true)
		"n":
			b += _ear(194, 240) + _ear(318, 240, true)
			b += '<path d="M190 208 C190 166 218 140 256 140 C294 140 322 166 322 208 C322 250 296 280 256 282 C216 280 190 250 190 208Z" fill="url(#skin)" stroke-width="3"/>'
	return b


# --- Eyes and brows -----------------------------------------------------------------------------------

## Per style: sclera size, iris size, lash weight and tilt, brow weight and tilt, lid cover.
const EYE_STYLE := {
	"eyes_bold": {"rx": 13.5, "ry": 15.0, "iris": 1.0, "lash": 4.0, "tilt": 0.0, "brow": 1.0, "brow_tilt": 0.0, "lid": 0.0},
	"eyes_round": {"rx": 14.0, "ry": 17.0, "iris": 1.05, "lash": 3.0, "tilt": 0.0, "brow": 0.7, "brow_tilt": -2.0, "lid": 0.0},
	"eyes_narrow": {"rx": 13.0, "ry": 10.0, "iris": 0.8, "lash": 4.5, "tilt": 0.0, "brow": 1.1, "brow_tilt": 2.0, "lid": 0.0},
	"eyes_sharp": {"rx": 13.5, "ry": 13.0, "iris": 0.9, "lash": 4.5, "tilt": 5.0, "brow": 1.2, "brow_tilt": 5.0, "lid": 0.0},
	"eyes_calm": {"rx": 13.5, "ry": 14.0, "iris": 0.95, "lash": 3.5, "tilt": 0.0, "brow": 0.9, "brow_tilt": -1.0, "lid": 0.45},
	"eyes_wide": {"rx": 15.0, "ry": 16.0, "iris": 0.8, "lash": 3.0, "tilt": 0.0, "brow": 0.8, "brow_tilt": -3.0, "lid": 0.0},
}


func eyes_svg(id: String, v: String) -> String:
	var st: Dictionary = EYE_STYLE[id]
	var f: Dictionary = FEATURES[v]
	var b := ""
	for e in f.brows:
		b += _brow(e[0], 210, e[1], e[2], st)
	for i in f.eyes.size():
		var e: Array = f.eyes[i]
		var outer := 1.0 if (v == "s" and i == 1) or v != "s" else -1.0
		b += _eye(e[0], 238, e[1], e[2], st, outer)
	return b


static func _eye(x: float, y: float, w: float, look: float, st: Dictionary, outer: float) -> String:
	var rx: float = st.rx * w
	var ry: float = st.ry
	var ir: float = st.iris
	var s := ""
	s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#fffaf2" stroke-width="1.5"/>' % [x, y, rx, ry]
	s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="url(#iris)" stroke="none"/>' % [x + look, y + 2, 9.8 * w * ir, minf(12.0 * ir, ry - 1.0)]
	s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#2a1208" stroke="none"/>' % [x + look, y + 3, 5 * w * ir, minf(6.2 * ir, ry - 4.0)]
	s += '<circle cx="%.1f" cy="%.1f" r="3.8" fill="white" stroke="none"/>' % [x + look - 3.5 * w, y - 3]
	s += '<circle cx="%.1f" cy="%.1f" r="1.4" fill="white" stroke="none"/>' % [x + look + 3.0 * w, y + 5.5]
	if st.lid > 0.0:
		var lid_y: float = y - ry + 2.0 * ry * st.lid
		s += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f L%.1f %.1f Q%.1f %.1f %.1f %.1fZ" fill="%s" stroke="none"/>' % [
			x - rx - 1, y - ry - 2, x, y - ry - 6, x + rx + 1, y - ry - 2, x + rx + 1, lid_y, x, lid_y + 3, x - rx - 1, lid_y, SKIN]
		s += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" fill="none" stroke-width="%.1f"/>' % [x - rx - 1, lid_y, x, lid_y + 3, x + rx + 1, lid_y, st.lash]
	else:
		var t: float = st.tilt
		s += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" fill="none" stroke-width="%.1f"/>' % [
			x - (rx + 1.5) * 1.0, y - ry * 0.27 + (t if outer < 0 else 0.0), x, y - ry * 1.33, x + rx + 1.5, y - ry * 0.4 - (t if outer > 0 else 0.0), st.lash]
	return s


static func _brow(x: float, y: float, w: float, flip: bool, st: Dictionary) -> String:
	var d := -1.0 if flip else 1.0
	var k: float = st.brow
	var t: float = st.brow_tilt
	return '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f L%.1f %.1f Q%.1f %.1f %.1f %.1fZ" fill="#2a1c22" stroke-width="1.2"/>' % [
		x - 14 * w * d, y + 5 - t, x, y - 6, x + 13 * w * d, y - 1 + t, x + 13 * w * d, y - 1 + t + 5 * k, x, y - 6 + 5 * k, x - 14 * w * d, y + 5 - t + 5 * k]


# --- Mouth ----------------------------------------------------------------------------------------------

func mouth_svg(id: String, v: String) -> String:
	var f: Dictionary = FEATURES[v]
	var x: float = f.mouth
	var y := 267.0
	var w := 1.0 if v == "s" else (0.85 if v == "se" else 0.6)
	var b := ""
	for bx in f.blush:
		b += '<ellipse cx="%.1f" cy="258" rx="8" ry="4" fill="#ff8f7a" fill-opacity=".35" stroke="none"/>' % bx
	var lip := 'fill="none" stroke="#7a3428" stroke-width="2.4"'
	match id:
		"mouth_smile":
			b += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" %s/>' % [x - 9 * w, y, x, y + 6, x + 9 * w, y - 1, lip]
		"mouth_grin":
			b += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f Q%.1f %.1f %.1f %.1fZ" fill="#6b1f1f" stroke="#7a3428" stroke-width="2"/>' % [x - 10 * w, y - 2, x, y + 12, x + 10 * w, y - 3, x, y + 1, x - 10 * w, y - 2]
			b += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f L%.1f %.1f Q%.1f %.1f %.1f %.1fZ" fill="white" stroke="none"/>' % [x - 8 * w, y - 1, x, y + 1.5, x + 8 * w, y - 2, x + 7 * w, y + 2, x, y + 4, x - 7 * w, y + 2]
		"mouth_neutral":
			b += '<path d="M%.1f %.1f L%.1f %.1f" %s/>' % [x - 7 * w, y + 1, x + 7 * w, y + 1, lip]
		"mouth_smirk":
			b += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" %s/>' % [x - 8 * w, y + 2, x + 2 * w, y + 3, x + 9 * w, y - 3, lip]
		"mouth_shout":
			b += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="7" fill="#6b1f1f" stroke="#7a3428" stroke-width="2"/>' % [x, y + 2, 7 * w]
			b += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="2.5" fill="#d9605a" stroke="none"/>' % [x, y + 6, 4 * w]
		"mouth_serious":
			b += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" %s/>' % [x - 8 * w, y + 3, x, y - 1, x + 8 * w, y + 3, lip]
	return b


# --- Hair -----------------------------------------------------------------------------------------------

static func _strands(paths: Array) -> String:
	var s := ""
	for p in paths:
		s += '<path d="%s" fill="none" stroke="%s" stroke-width="2.2"/>' % [p, HAIR_HI]
	return s


static func _hair(path: String) -> String:
	return '<path d="%s" fill="url(#hair)" stroke="%s" stroke-width="3"/>' % [path, HAIR_LINE]


static func _stubble(path: String, opacity: float = 0.75) -> String:
	return '<path d="%s" fill="%s" fill-opacity="%.2f" stroke="none"/>' % [path, STUBBLE, opacity]


## A close cap of hair over the skull (short, topknot and long styles start from it).
static func _cap(v: String) -> String:
	return {
		"s": "M192 214 C186 168 212 132 256 130 C300 132 326 168 320 214 C312 200 300 192 286 190 C270 186 242 186 226 190 C212 192 200 200 192 214Z",
		"se": "M196 214 C190 168 216 132 260 130 C304 132 328 170 320 212 C312 198 300 192 288 190 C272 186 246 186 230 190 C216 194 204 202 196 214Z",
		"e": "M186 214 C180 168 210 132 254 130 C292 130 318 156 318 196 C306 190 290 186 270 188 C256 190 250 200 248 214 C240 236 224 244 208 240 C196 236 188 226 186 214Z",
		"ne": "M192 212 C186 166 214 128 258 126 C302 126 326 160 322 206 C318 236 300 254 272 256 C234 256 198 240 192 212Z",
		"n": "M190 212 C186 166 214 128 256 126 C298 128 326 166 322 212 C318 240 292 256 256 256 C220 256 194 240 190 212Z",
	}[v]


func hair_svg(id: String, v: String) -> String:
	var b := ""
	match id:
		"hair_undercut":
			b += _undercut(v)
		"hair_shaved":
			var top: String = {"s": "M192 214 C186 168 212 136 256 134 C300 136 326 168 320 214 C300 196 280 190 256 190 C232 190 212 196 192 214Z",
				"se": "M196 214 C190 168 216 136 260 134 C304 136 328 170 320 212 C302 196 282 190 260 190 C236 190 216 198 196 214Z",
				"e": _cap("e"), "ne": _cap("ne"), "n": _cap("n")}[v]
			b += _stubble(top, 0.7)
		"hair_short":
			b += _hair(_cap(v))
			b += _strands(["M226 176 L230 160", "M246 172 L250 154", "M268 172 L270 154", "M288 176 L290 160"] if v in ["s", "se"] else ["M230 170 L236 154", "M256 160 L262 146", "M280 166 L284 150"])
		"hair_topknot":
			b += _hair(_cap(v))
			var k: Vector2 = {"s": Vector2(256, 116), "se": Vector2(254, 116), "e": Vector2(236, 120), "ne": Vector2(250, 118), "n": Vector2(256, 118)}[v]
			b += '<circle cx="%.1f" cy="%.1f" r="20" fill="url(#hair)" stroke="%s" stroke-width="3"/>' % [k.x, k.y, HAIR_LINE]
			b += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" fill="none" stroke="#c9a24a" stroke-width="5"/>' % [k.x - 16, k.y + 14, k.x, k.y + 20, k.x + 16, k.y + 14]
			b += _strands(["M%.1f %.1f Q%.1f %.1f %.1f %.1f" % [k.x - 10, k.y - 6, k.x, k.y - 14, k.x + 10, k.y - 6]])
		"hair_long":
			var tail: String = {
				"s": "M300 196 C318 214 324 250 316 290 C312 300 304 300 302 290 C306 256 300 226 290 206Z",
				"se": "M208 200 C190 226 188 262 196 298 C200 308 208 306 208 296 C204 262 208 232 222 210Z",
				"e": "M200 204 C176 226 170 270 180 312 C184 322 194 320 194 310 C190 272 196 240 214 218Z",
				"ne": "M240 230 C232 260 232 300 240 330 C246 340 258 340 260 330 C266 300 266 262 262 232Z",
				"n": "M244 232 C236 262 236 302 244 334 C250 344 262 344 266 334 C274 302 274 264 268 232Z",
			}[v]
			if v == "s":
				b += _hair(tail)
			b += _hair(_cap(v))
			if v != "s":
				b += _hair(tail)
			b += '<circle cx="%s" r="5" fill="#c9a24a" stroke="%s" stroke-width="2"/>' % [{"s": '304" cy="206', "se": '214" cy="210', "e": '206" cy="214', "ne": '252" cy="236', "n": '256" cy="238'}[v], HAIR_LINE]
	return b


func _undercut(v: String) -> String:
	var b := ""
	match v:
		"s":
			b += _stubble("M192 232 C189 206 193 186 207 172 L216 198 C211 210 209 222 208 236Z")
			b += _stubble("M320 232 C323 206 319 186 305 172 L296 198 C301 210 303 222 304 236Z")
			b += _hair("M204 202 C194 170 204 136 232 122 C252 110 288 110 306 128 C322 146 322 176 310 200 C300 188 284 180 266 181 C246 181 226 188 204 202Z")
			b += '<path d="M222 168 C236 140 268 128 298 140 C280 136 254 142 236 166Z" fill="%s" fill-opacity=".7" stroke="none"/>' % HAIR_HI
			b += _strands(["M222 186 C224 160 236 140 256 132", "M246 180 C248 156 262 138 282 134", "M270 180 C278 160 290 146 300 146", "M232 182 C228 166 230 150 240 140"])
		"se":
			b += _stubble("M197 232 C194 206 198 186 212 172 L224 200 C218 212 216 224 214 238Z")
			b += _hair("M206 204 C194 168 208 132 238 120 C262 110 298 114 314 134 C326 152 324 178 314 198 C304 186 288 178 270 180 C250 180 230 188 206 204Z")
			b += '<path d="M228 166 C244 140 276 128 306 142 C286 136 260 142 242 164Z" fill="%s" fill-opacity=".7" stroke="none"/>' % HAIR_HI
			b += _strands(["M228 188 C228 160 240 140 262 132", "M254 180 C256 156 270 140 290 136", "M278 180 C286 162 298 150 306 150"])
		"e":
			b += _stubble("M206 236 C200 210 206 188 222 176 L262 184 C258 200 256 220 258 238 C240 246 220 246 206 236Z")
			b += _hair("M316 198 C326 164 312 128 276 118 C236 108 196 124 180 152 C172 170 176 192 190 206 C208 190 236 182 258 184 C282 184 302 190 316 198Z")
			b += '<path d="M300 150 C280 128 236 124 206 142 C232 134 266 136 296 160Z" fill="%s" fill-opacity=".7" stroke="none"/>' % HAIR_HI
			b += _strands(["M300 186 C298 160 284 140 260 132", "M276 182 C270 160 252 146 230 144", "M250 184 C240 168 222 160 202 166"])
		"ne":
			b += _stubble("M196 192 C192 250 222 278 260 280 C294 276 320 250 318 192 C300 202 280 206 258 206 C236 206 214 202 196 192Z", 0.4)
			b += _hair("M196 188 C186 152 214 120 258 116 C302 114 326 146 318 184 C310 192 300 198 286 202 C262 206 230 204 196 188Z")
			b += _strands(["M296 136 C276 150 262 172 260 200", "M270 124 C244 142 232 170 230 196", "M310 156 C298 170 290 186 288 198"])
		"n":
			b += _stubble("M194 190 C190 252 222 278 256 280 C290 278 322 252 318 190 C300 198 280 202 256 202 C232 202 212 198 194 190Z", 0.4)
			b += _hair("M196 186 C186 150 214 118 256 116 C298 118 326 150 316 186 C300 196 280 199 256 199 C232 199 212 196 196 186Z")
			b += _strands(["M256 122 C254 150 254 176 256 196", "M232 126 C222 152 220 176 224 194", "M280 126 C290 152 292 176 288 194", "M212 146 C204 164 204 178 210 188", "M300 146 C308 164 308 178 302 188"])
	return b
