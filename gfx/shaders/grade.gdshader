shader_type canvas_item;

// A fine ink line round shapes and a lift in colour.
uniform sampler2D screen : hint_screen_texture, filter_linear;
global uniform vec4 grade_tint;

float luma(vec2 uv) { return dot(texture(screen, uv).rgb, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 col = texture(screen, SCREEN_UV).rgb;
	float gx = luma(SCREEN_UV + vec2(px.x, 0.0)) - luma(SCREEN_UV - vec2(px.x, 0.0));
	float gy = luma(SCREEN_UV + vec2(0.0, px.y)) - luma(SCREEN_UV - vec2(0.0, px.y));
	float edge = smoothstep(0.17, 0.34, abs(gx) + abs(gy));
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, 1.12);
	col = (col - 0.5) * 1.05 + 0.505;
	col = mix(col, vec3(0.07, 0.05, 0.12), edge * 0.65);
	COLOR = vec4(col * grade_tint.rgb, 1.0);
}
