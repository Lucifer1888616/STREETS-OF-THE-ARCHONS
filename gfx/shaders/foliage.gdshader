shader_type spatial;
render_mode vertex_lighting, specular_disabled, cull_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	// cards are lit evenly from both sides
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	EMISSION = t.rgb * 0.08;
}
