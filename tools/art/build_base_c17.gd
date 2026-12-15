## C-17 (owner reference 2026-12-15, docs/art/reference/start-look-undercut-loincloth.png): redraws the
## warrior's base look as original vector art on the existing 512px rig canvas. Head: black slick-back
## undercut, thick brows, amber eyes, small smile. Body: knotted deep-red loincloth, bare forearms, bare feet.
## Run: godot --headless --path . --script tools/art/build_base_c17.gd
## Deterministic: the same SVG always gives the same PNG.
extends SceneTree

const ROOT := "res://assets/paperdoll/warrior/body"
const VIEWS := ["s", "se", "e", "ne", "n"]
const LINE := "#3c1a23"
const SKIN := "#ffc18b"
const SKIN_SH := "#ed905f"
const SKIN_HI := "#ffe0bf"
const HAIR := "#1d1820"
const HAIR_HI := "#4b4458"
const STUBBLE := "#9c8580"
const CLOTH := "#8e1f27"
const CLOTH_SH := "#5e1219"
const CLOTH_HI := "#b8343a"
const IRIS := "#c27a22"
const IRIS_DK := "#6b3510"


func _initialize() -> void:
	for v in VIEWS:
		_save(head_svg(v), "%s/%s/head.png" % [ROOT, v])
	quit()


func _save(svg: String, path: String) -> void:
	var img := Image.new()
	assert(img.load_svg_from_string(svg, 2.0) == OK, path)
	img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	assert(img.save_png(path) == OK, path)


static func _doc(body: String) -> String:
	return """<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">
<defs>
<radialGradient id="skin" cx=".42" cy=".38" r=".75"><stop offset="0" stop-color="%s"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>
<linearGradient id="hair" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3a3444"/><stop offset=".5" stop-color="%s"/><stop offset="1" stop-color="#0e0b10"/></linearGradient>
<radialGradient id="iris" cx=".5" cy=".62" r=".6"><stop offset="0" stop-color="#f4c060"/><stop offset=".55" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>
</defs>
<g stroke="%s" stroke-linejoin="round" stroke-linecap="round">%s</g></svg>""" % [SKIN_HI, SKIN, SKIN_SH, HAIR, IRIS, IRIS_DK, LINE, body]


## One eye: sclera, iris, pupil, two highlights, a heavy upper lash. w < 1 squeezes it for turned views.
static func _eye(x: float, y: float, w: float = 1.0, look: float = 0.0) -> String:
	var s := ""
	s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="15" fill="#fffaf2" stroke-width="1.5"/>' % [x, y, 13.5 * w]
	s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="12" fill="url(#iris)" stroke="none"/>' % [x + look, y + 2, 9.8 * w]
	s += '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="6.2" fill="#2a1208" stroke="none"/>' % [x + look, y + 3, 5 * w]
	s += '<circle cx="%.1f" cy="%.1f" r="3.8" fill="#fff" stroke="none"/>' % [x + look - 3.5 * w, y - 3]
	s += '<circle cx="%.1f" cy="%.1f" r="1.4" fill="#fff" stroke="none"/>' % [x + look + 3.0 * w, y + 5.5]
	s += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" fill="none" stroke-width="4"/>' % [x - 15 * w, y - 4, x, y - 20, x + 15 * w, y - 6]
	return s


static func _brow(x: float, y: float, w: float = 1.0, flip: bool = false) -> String:
	var d := -1.0 if flip else 1.0
	return '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f L%.1f %.1f Q%.1f %.1f %.1f %.1fZ" fill="#2a1c22" stroke-width="1.2"/>' % [
		x - 14 * w * d, y + 5, x, y - 6, x + 13 * w * d, y - 1, x + 13 * w * d, y + 4, x, y - 1, x - 14 * w * d, y + 10]


static func _ear(x: float, y: float, flip: bool = false) -> String:
	var d := -1.0 if flip else 1.0
	return '<path d="M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1fZ" fill="%s" stroke-width="2.5"/><path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width="2.5"/>' % [
		x, y - 15, x - 14 * d, y - 18, x - 16 * d, y + 12, x - 2 * d, y + 16, x + 4 * d, y + 8, x + 4 * d, y - 8, x, y - 15, SKIN,
		x - 4 * d, y - 6, x - 9 * d, y + 1, x - 3 * d, y + 8, SKIN_SH]


static func _strands(paths: Array) -> String:
	var s := ""
	for p in paths:
		s += '<path d="%s" fill="none" stroke="%s" stroke-width="2.2"/>' % [p, HAIR_HI]
	return s


func head_svg(v: String) -> String:
	var b := ""
	match v:
		"s":
			b += _ear(196, 236) + _ear(316, 236, true)
			b += '<path d="M190 206 C190 254 218 284 256 287 C294 284 322 254 322 206 C322 166 294 140 256 140 C218 140 190 166 190 206Z" fill="url(#skin)" stroke-width="3"/>'
			# shaved sides of the undercut
			b += '<path d="M192 232 C189 206 193 186 207 172 L216 198 C211 210 209 222 208 236Z" fill="%s" fill-opacity=".75" stroke="none"/>' % STUBBLE
			b += '<path d="M320 232 C323 206 319 186 305 172 L296 198 C301 210 303 222 304 236Z" fill="%s" fill-opacity=".75" stroke="none"/>' % STUBBLE
			# slick-back top
			b += '<path d="M204 202 C194 170 204 136 232 122 C252 110 288 110 306 128 C322 146 322 176 310 200 C300 188 284 180 266 181 C246 181 226 188 204 202Z" fill="url(#hair)" stroke-width="3"/><path d="M222 168 C236 140 268 128 298 140 C280 136 254 142 236 166Z" fill="#6a6380" fill-opacity=".7" stroke="none"/>'
			b += _strands(["M222 186 C224 160 236 140 256 132", "M246 180 C248 156 262 138 282 134", "M270 180 C278 160 290 146 300 146", "M232 182 C228 166 230 150 240 140"])
			b += _brow(234, 210) + _brow(278, 210, 1.0, true)
			b += _eye(234, 238) + _eye(278, 238)
			b += '<path d="M255 252 L258 256" fill="none" stroke="%s" stroke-width="2"/>' % SKIN_SH
			b += '<path d="M247 268 Q256 274 265 267" fill="none" stroke="#7a3428" stroke-width="2.4"/>'
			b += '<ellipse cx="222" cy="258" rx="8" ry="4" fill="#ff8f7a" fill-opacity=".35" stroke="none"/><ellipse cx="290" cy="258" rx="8" ry="4" fill="#ff8f7a" fill-opacity=".35" stroke="none"/>'
		"se":
			b += _ear(200, 240)
			b += '<path d="M194 206 C194 252 222 284 262 287 C296 284 318 256 320 212 L322 224 C324 172 298 140 258 140 C220 140 194 166 194 206Z" fill="url(#skin)" stroke-width="3"/>'
			b += '<path d="M197 232 C194 206 198 186 212 172 L224 200 C218 212 216 224 214 238Z" fill="%s" fill-opacity=".75" stroke="none"/>' % STUBBLE
			b += '<path d="M206 204 C194 168 208 132 238 120 C262 110 298 114 314 134 C326 152 324 178 314 198 C304 186 288 178 270 180 C250 180 230 188 206 204Z" fill="url(#hair)" stroke-width="3"/><path d="M228 166 C244 140 276 128 306 142 C286 136 260 142 242 164Z" fill="#6a6380" fill-opacity=".7" stroke="none"/>'
			b += _strands(["M228 188 C228 160 240 140 262 132", "M254 180 C256 156 270 140 290 136", "M278 180 C286 162 298 150 306 150"])
			b += _brow(250, 212) + _brow(292, 212, 0.75, true)
			b += _eye(248, 238) + _eye(294, 238, 0.72, 1.5)
			b += '<path d="M276 266 Q285 271 293 264" fill="none" stroke="#7a3428" stroke-width="2.4"/>'
			b += '<ellipse cx="236" cy="258" rx="8" ry="4" fill="#ff8f7a" fill-opacity=".35" stroke="none"/>'
		"e":
			b += '<path d="M186 206 C186 162 216 138 254 138 C294 138 318 170 318 210 L326 238 L318 244 C316 262 306 278 290 285 C274 291 260 288 250 280 C216 270 186 248 186 206Z" fill="url(#skin)" stroke-width="3"/>'
			b += '<path d="M206 236 C200 210 206 188 222 176 L262 184 C258 200 256 220 258 238 C240 246 220 246 206 236Z" fill="%s" fill-opacity=".75" stroke="none"/>' % STUBBLE
			b += _ear(244, 240)
			b += '<path d="M316 198 C326 164 312 128 276 118 C236 108 196 124 180 152 C172 170 176 192 190 206 C208 190 236 182 258 184 C282 184 302 190 316 198Z" fill="url(#hair)" stroke-width="3"/><path d="M300 150 C280 128 236 124 206 142 C232 134 266 136 296 160Z" fill="#6a6380" fill-opacity=".7" stroke="none"/>'
			b += _strands(["M300 186 C298 160 284 140 260 132", "M276 182 C270 160 252 146 230 144", "M250 184 C240 168 222 160 202 166"])
			b += _brow(300, 212, 0.7)
			b += _eye(300, 238, 0.6, 2.5)
			b += '<path d="M298 268 Q306 271 311 265" fill="none" stroke="#7a3428" stroke-width="2.4"/>'
			b += '<ellipse cx="284" cy="258" rx="7" ry="4" fill="#ff8f7a" fill-opacity=".35" stroke="none"/>'
		"ne":
			b += '<path d="M192 208 C192 166 220 140 258 140 C296 140 322 168 322 208 C322 250 300 278 266 284 C230 286 192 252 192 208Z" fill="url(#skin)" stroke-width="3"/>'
			b += '<path d="M196 192 C192 250 222 278 260 280 C294 276 320 250 318 192 C300 202 280 206 258 206 C236 206 214 202 196 192Z" fill="%s" fill-opacity=".75" stroke="none"/>' % STUBBLE
			b += _ear(300, 240, true)
			b += '<path d="M196 188 C186 152 214 120 258 116 C302 114 326 146 318 184 C310 192 300 198 286 202 C262 206 230 204 196 188Z" fill="url(#hair)" stroke-width="3"/>'
			b += _strands(["M296 136 C276 150 262 172 260 200", "M270 124 C244 142 232 170 230 196", "M310 156 C298 170 290 186 288 198"])
		"n":
			b += _ear(194, 240) + _ear(318, 240, true)
			b += '<path d="M190 208 C190 166 218 140 256 140 C294 140 322 166 322 208 C322 250 296 280 256 282 C216 280 190 250 190 208Z" fill="url(#skin)" stroke-width="3"/>'
			b += '<path d="M194 190 C190 252 222 278 256 280 C290 278 322 252 318 190 C300 198 280 202 256 202 C232 202 212 198 194 190Z" fill="%s" fill-opacity=".75" stroke="none"/>' % STUBBLE
			b += '<path d="M196 186 C186 150 214 118 256 116 C298 118 326 150 316 186 C300 196 280 199 256 199 C232 199 212 196 196 186Z" fill="url(#hair)" stroke-width="3"/>'
			b += _strands(["M256 122 C254 150 254 176 256 196", "M232 126 C222 152 220 176 224 194", "M280 126 C290 152 292 176 288 194", "M212 146 C204 164 204 178 210 188", "M300 146 C308 164 308 178 302 188"])
	return _doc(b)
