shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	vec3 col;
	float off = 0.0012;
	col.r = texture(screen, uv + vec2(off, 0.0)).r;
	col.g = texture(screen, uv).g;
	col.b = texture(screen, uv - vec2(off, 0.0)).b;
	col *= 0.86 + 0.14 * step(0.5, fract(FRAGCOORD.y * 0.33));
	col *= 1.0 - dot(c, c) * 0.55;
	COLOR = vec4(col * 1.08, 1.0);
}
