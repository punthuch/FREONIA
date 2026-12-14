// WP-A.2s: dye mask. mask.r = primary, mask.g = secondary, mask.b = accent (0..1).
// A channel colour with alpha 0 means "not dyed": the drawn colour stays.
shader_type canvas_item;

uniform sampler2D mask_tex : filter_linear;
uniform bool has_mask = false;
uniform vec4 primary : source_color = vec4(0.0);
uniform vec4 secondary : source_color = vec4(0.0);
uniform vec4 accent : source_color = vec4(0.0);

vec3 tint(vec3 base, vec4 dye, float amount) {
	if (dye.a <= 0.0 || amount <= 0.0) return base;
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	return mix(base, clamp(luma * dye.rgb * 2.0, 0.0, 1.0), amount);
}

uniform vec3 panel_edge = vec3(0.0);

void fragment() {
	if (panel_edge.y > 0.0) {
		vec2 p = UV / TEXTURE_PIXEL_SIZE - panel_edge.xy;
		if (p.y >= 0.0 && p.x < p.y * panel_edge.z) {
			discard;
		}
	}
	// COLOR already holds the texture times the modulate; sampling TEXTURE again would darken it.
	vec4 c = COLOR;
	if (has_mask) {
		vec4 m = texture(mask_tex, UV);
		c.rgb = tint(c.rgb, primary, m.r);
		c.rgb = tint(c.rgb, secondary, m.g);
		c.rgb = tint(c.rgb, accent, m.b);
	}
	COLOR = c;
}
