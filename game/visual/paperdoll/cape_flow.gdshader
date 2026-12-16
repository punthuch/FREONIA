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

uniform vec2 cloth_origin;
uniform vec3 cloth_join;
uniform vec4 cloth_wave = vec4(0.0);
varying vec4 cloth_modulate;

void vertex() {
	cloth_modulate = COLOR;
	if (cloth_wave.z > 0.0) {
		// Extend raster coverage beyond trimmed edges, keeping UVs in rest space.
		vec2 pad = (UV * 2.0 - 1.0) * vec2(56.0, 36.0);
		VERTEX += pad;
		UV += pad * TEXTURE_PIXEL_SIZE;
	}
}

void fragment() {
	// COLOR already holds the texture times the modulate; sampling TEXTURE again would darken it.
	vec4 c = COLOR;
	vec2 sample_uv = UV;
	if (cloth_wave.z > 0.0) {
		vec2 rest = cloth_origin + UV / TEXTURE_PIXEL_SIZE;
		float depth = smoothstep(0.0, 144.0, rest.y);
		float phase = cloth_wave.x - depth * cloth_wave.y;
		float fold = sin(phase + rest.x * 0.014);
		float ripple = sin(phase * 1.5 - rest.x * 0.022);
		vec2 shift = vec2(cloth_wave.z * (0.82 * fold + 0.24 * ripple),
			-abs(cloth_wave.w) * 0.36 + cloth_wave.z * (0.28 * ripple - 0.25));
		vec2 source = rest - shift * depth;
		// Undo the overlap drawn into the three legacy panels. Cut at the
		// shared joint instead of displaying a second band of piping.
		float local_y = source.y - cloth_join.x;
		if (cloth_join.x > 0.0 && local_y < 4.0) discard;
		if (cloth_join.x < 2.0 * cloth_join.y && local_y >= cloth_join.y + 4.0) discard;
		source.x += cloth_join.z * local_y / max(1.0, cloth_join.y);
		sample_uv = (source - cloth_origin) * TEXTURE_PIXEL_SIZE;
		if (any(lessThan(sample_uv, vec2(0.0))) || any(greaterThan(sample_uv, vec2(1.0)))) discard;
		c = texture(TEXTURE, sample_uv) * cloth_modulate;
		c.rgb *= 1.0 + depth * (0.14 * fold + 0.055 * ripple);
	}
	if (has_mask) {
		vec4 m = texture(mask_tex, sample_uv);
		c.rgb = tint(c.rgb, primary, m.r);
		c.rgb = tint(c.rgb, secondary, m.g);
		c.rgb = tint(c.rgb, accent, m.b);
	}
	COLOR = c;
}
