shader_type spatial;
render_mode vertex_lighting, specular_disabled, cull_back, world_vertex_coords;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lit_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;       // permanent emission (neon)
uniform float night_glow = 0.0; // emission only after dark (windows, lamps)

global uniform float night_factor;

void fragment() {
	vec4 t = texture(tex, UV) * tint;
	ALBEDO = t.rgb * COLOR.rgb;
	vec3 lit = texture(lit_tex, UV).rgb;
	EMISSION = t.rgb * glow + lit * night_glow * night_factor;
}
