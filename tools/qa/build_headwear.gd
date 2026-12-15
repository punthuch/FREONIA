extends SceneTree

# Original designs on the warrior's 512px rig canvas.
const DYES := ["ac2329","623c26","27506b","9a5232","657080","283955","a31c30","24304b","412658","991327"]
const CENTER := {"s":256,"se":258,"e":254,"ne":257,"n":256}
const CREST := {"s":0,"se":35,"e":63,"ne":-47,"n":0}

func _initialize() -> void:
	for tier in range(1, 11):
		for v in CENTER:
			var dir := "res://assets/paperdoll/warrior/pieces/warrior_%d/head/%s" % [tier*10,v]
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
			var img := Image.new()
			assert(img.load_svg_from_string(draw_hat(tier,v), 3.0) == OK)
			img.resize(512,512,Image.INTERPOLATE_LANCZOS)
			assert(img.save_png(dir + "/head.png") == OK)
			var mask := Image.new()
			assert(mask.load_svg_from_string(mask_svg(draw_hat(tier,v)), 3.0) == OK)
			mask.resize(512,512,Image.INTERPOLATE_LANCZOS)
			assert(mask.save_png(dir + "/head_mask.png") == OK)
	quit()

## Dye mask (paperdoll_dye.gdshader): silk = red (primary), gold = green (secondary), gem = blue (accent).
## Outlines, ribs and highlights stay undyed.
func mask_svg(svg: String) -> String:
	var silk_fills := []
	for d in DYES: silk_fills.append('fill="#%s"' % d)
	for f in silk_fills: svg = svg.replace(f, 'fill="#ff0000"')
	svg = svg.replace('fill="url(#c)"', 'fill="#ff0000"').replace('fill="url(#g)"', 'fill="#00ff00"')
	svg = svg.replace('fill="#bb1230"', 'fill="#0000ff"').replace('fill="white"', 'fill="none"')
	for stroke in ['stroke="#361322"', 'stroke="#853711"', 'stroke="#5b1723"']:
		svg = svg.replace(stroke, 'stroke="none"')
	return svg

func draw_hat(t: int, v: String) -> String:
	var silk: String = DYES[t-1]
	var gold := "ffc048" if t >= 6 else "e4aa57"
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">
	<defs><linearGradient id="g" x2="0" y2="1"><stop stop-color="#fff4bc"/><stop offset=".35" stop-color="#%s"/><stop offset=".7" stop-color="#a7470c"/><stop offset="1" stop-color="#ffdc6d"/></linearGradient>
	<radialGradient id="c" cx=".34" cy=".28" r=".75"><stop stop-color="#fff" stop-opacity=".35"/><stop offset=".38" stop-color="#%s"/><stop offset="1" stop-color="#200f20"/></radialGradient></defs>
	<g transform="translate(%d 0)" stroke-linejoin="round" stroke="#361322" stroke-width="2.5" fill="url(#g)">""" % [gold,silk,CENTER[v]]
	if t >= 6:
		svg += '<path d="M-24 136 Q-10 117 0 %d Q9 117 24 136Z"/>' % (100-(t-6)*10)
	svg += '<path fill="#%s" d="M-77 191 Q-77 121 0 119 Q77 121 77 191Z"/>' % silk
	svg += '<path fill="url(#c)" d="M-77 191 Q-77 121 0 119 Q77 121 77 191Z"/>'
	if t == 2:
		svg += '<path d="M-104 189 Q-63 135 0 105 Q66 137 104 189 Q0 167 -104 189Z"/>'
		for x in range(-90,91,10):
			svg += '<path stroke="#853711" stroke-width="1.3" fill="none" d="M0 108 Q%d 141 %d 181"/>' % [x*0.8,x]
	elif t <= 3:
		svg += '<path d="M-73 163 Q-24 126 55 139 Q-30 150 -77 186Z M-48 133 Q28 142 75 170 L76 185 Q29 152 -48 133Z" fill="url(#c)" stroke="#5b1723"/>'
	elif t == 4:
		# Leather soldier cap: raised ridge and ear flaps.
		svg += '<path d="M-6 120 Q0 104 6 120 L4 186 L-4 186Z"/>'
		for side in [-1,1]:
			svg += '<g transform="scale(%d 1)"><path fill="url(#c)" d="M58 168 Q84 178 82 214 Q70 226 60 218 Q66 196 54 182Z"/><path d="M62 200 L74 206 L70 214Z"/></g>' % side
	else:
		for side in [-1,1]:
			svg += '<g transform="scale(%d 1)"><path d="M0 120 Q43 136 50 178 L41 177 Q36 141 0 120Z"/>' % side
			if t >= 7:
				svg += '<path d="M49 184 Q61 159 90 %d Q85 174 68 192Z"/><path fill="#%s" d="M60 181 L83 153 L69 181Z"/>' % [145-(t-7)*8,silk]
			svg += '</g>'
	svg += '<path d="M-80 176 Q0 148 80 176 L81 202 Q0 184 -81 202Z"/><path fill="url(#c)" d="M-79 180 Q0 155 79 180 L79 196 Q0 179 -79 196Z"/>'
	for x in range(-68,69,17):
		svg += '<path transform="translate(%d %d)" stroke-width="1" d="M-5 0 L0 -5 L5 0 L0 5Z"/>' % [x,175+x*x/480]
	if v in ["s","se","e"] or t >= 8:
		svg += '<g transform="translate(%d %d) scale(%.2f)">' % [CREST[v],175+int(CREST[v])*int(CREST[v])/480,0.62+t*0.05]
		if t >= 5:
			svg += '<path d="M0 19 Q-18 9 -26 -10 L-10 -4 Q-13 -18 0 -32 Q13 -18 10 -4 L26 -10 Q18 9 0 19Z"/>'
		svg += '<path d="M-13 0 L0 -16 L13 0 L0 17Z"/><path fill="#bb1230" d="M-7 0 L0 -9 L7 0 L0 10Z"/><circle cx="-2" cy="-3" r="2" fill="white" stroke="none"/></g>'
	return svg + '</g></svg>'

