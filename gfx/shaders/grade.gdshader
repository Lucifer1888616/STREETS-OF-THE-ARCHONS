shader_type canvas_item;

// Ink outlines wherever the picture changes sharply, and a slight poster step.
uniform sampler2D screen : hint_screen_texture, filter_linear;
global uniform vec4 grade_tint;

float luma(vec2 uv) { return dot(texture(screen, uv).rgb, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 1.25;
	vec3 col = texture(screen, SCREEN_UV).rgb;
	float gx = luma(SCREEN_UV + vec2(px.x, 0.0)) - luma(SCREEN_UV - vec2(px.x, 0.0));
	float gy = luma(SCREEN_UV + vec2(0.0, px.y)) - luma(SCREEN_UV - vec2(0.0, px.y));
	float edge = smoothstep(0.07, 0.17, abs(gx) + abs(gy));
	col = mix(col, floor(col * 9.0 + 0.5) / 9.0, 0.55);
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, 1.15);
	col = mix(col, vec3(0.05, 0.03, 0.11), edge * 0.95);
	COLOR = vec4(col * grade_tint.rgb, 1.0);
}
