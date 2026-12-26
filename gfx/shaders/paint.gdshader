shader_type spatial;
render_mode vertex_lighting, specular_disabled, cull_back;

// Lacquer as two flat tones: one hard-edged band of sky across anything facing up.
global uniform float night_factor;

void fragment() {
	ALBEDO = COLOR.rgb;
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-normalize(VIEW), normalize(NORMAL)), 0.0)).xyz;
	float band = step(0.22, r.y) - step(0.55, r.y);
	EMISSION = COLOR.rgb * mix(0.34, 0.16, night_factor) + vec3(band * 0.16);
}
