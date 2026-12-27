shader_type spatial;
render_mode specular_disabled, cull_back, world_vertex_coords, ambient_light_disabled;

// Clean, saturated textures under two soft-edged tones: the late-nineties console cartoon.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lit_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float night_glow = 0.0;

global uniform float night_factor;

void fragment() {
	vec3 c = texture(tex, UV).rgb * tint.rgb * COLOR.rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = clamp(mix(vec3(l), c, 1.3), 0.0, 1.0);
	ALBEDO = c;
	vec3 floor_light = mix(vec3(0.55, 0.56, 0.64), vec3(0.3, 0.33, 0.55), night_factor);
	EMISSION = c * floor_light + texture(tex, UV).rgb * tint.rgb * glow + texture(lit_tex, UV).rgb * night_glow * night_factor;
}

void light() {
	float d = dot(NORMAL, LIGHT) * ATTENUATION;
	float tone = smoothstep(0.02, 0.14, d) * 0.34 + smoothstep(0.5, 0.64, d) * 0.22;
	DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;
}
