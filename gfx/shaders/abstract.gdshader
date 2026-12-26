shader_type spatial;
render_mode specular_disabled, cull_back, world_vertex_coords, ambient_light_disabled;

// Flat colour fields lit in three hard steps, like cut paper.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lit_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float night_glow = 0.0;

global uniform float night_factor;

void fragment() {
	vec4 t = texture(tex, UV) * tint;
	ALBEDO = t.rgb * COLOR.rgb;
	vec3 lit = texture(lit_tex, UV).rgb;
	// a flat floor of colour instead of soft ambient light; it turns indigo at night
	vec3 floor_light = mix(vec3(0.6), vec3(0.36, 0.38, 0.66), night_factor);
	EMISSION = ALBEDO * floor_light + t.rgb * glow + lit * night_glow * night_factor;
}

void light() {
	float d = dot(NORMAL, LIGHT) * ATTENUATION;
	float band = d > 0.55 ? 0.55 : (d > 0.08 ? 0.34 : 0.0);
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
}
