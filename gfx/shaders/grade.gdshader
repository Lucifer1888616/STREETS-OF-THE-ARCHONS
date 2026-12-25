shader_type canvas_item;

// Sixth-generation console look: soft focus, a little bloom, warm cast and punchy contrast.
uniform sampler2D screen : hint_screen_texture, filter_linear;
global uniform vec4 grade_tint;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * 1.6;
	vec3 col = texture(screen, SCREEN_UV).rgb;
	vec3 soft = (texture(screen, SCREEN_UV + vec2(px.x, px.y)).rgb + texture(screen, SCREEN_UV + vec2(-px.x, px.y)).rgb
		+ texture(screen, SCREEN_UV + vec2(px.x, -px.y)).rgb + texture(screen, SCREEN_UV - px).rgb) * 0.25;
	vec3 wide = (texture(screen, SCREEN_UV + vec2(px.x * 4.0, 0.0)).rgb + texture(screen, SCREEN_UV - vec2(px.x * 4.0, 0.0)).rgb
		+ texture(screen, SCREEN_UV + vec2(0.0, px.y * 4.0)).rgb + texture(screen, SCREEN_UV - vec2(0.0, px.y * 4.0)).rgb) * 0.25;
	col = mix(col, soft, 0.3);
	col += max(wide - vec3(0.62), vec3(0.0)) * 0.55;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, 1.02);
	col = (col - 0.5) * 1.035 + 0.5;
	col *= grade_tint.rgb;
	COLOR = vec4(col, 1.0);
}
