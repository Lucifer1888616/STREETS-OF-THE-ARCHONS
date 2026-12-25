shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
global uniform float night_factor;

void fragment() {
	vec2 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec3 a = texture(tex, wp / 23.0 + TIME * vec2(0.012, 0.007)).rgb;
	vec3 b = texture(tex, wp / 9.0 - TIME * vec2(0.02, 0.015)).rgb;
	ALBEDO = mix(a, b, 0.5) * mix(vec3(1.0), vec3(0.35, 0.4, 0.7), night_factor);
	ROUGHNESS = 0.12;
	METALLIC = 0.35;
	ALPHA = 0.86;
}
