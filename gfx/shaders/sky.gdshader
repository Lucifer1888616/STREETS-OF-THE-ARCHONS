shader_type sky;

uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform float cloud_cover = 0.45;
uniform float night = 0.0;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(h, 0.55));
	float sd = max(dot(EYEDIR, sun_dir), 0.0);
	// warm glow near the sun, then the disc itself
	col += sun_color * pow(sd, 12.0) * 0.28 * (1.0 - night);
	if (night < 0.5) {
		col = mix(col, sun_color * 1.3, smoothstep(0.9993, 0.9996, sd));
	} else {
		col = mix(col, vec3(0.86, 0.9, 1.0), smoothstep(0.9994, 0.9996, sd));
		vec3 cell = floor(EYEDIR * 190.0);
		float s = step(0.9962, hash(cell));
		col += vec3(s * hash(cell + 3.0) * smoothstep(0.02, 0.2, EYEDIR.y)) * night;
	}
	if (EYEDIR.y > 0.01) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.18) * 0.22 + vec2(TIME * 0.002, 0.0);
		float n = texture(clouds, uv).r * 0.7 + texture(clouds, uv * 2.7).r * 0.3;
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, n) * smoothstep(0.01, 0.16, EYEDIR.y);
		vec3 lit = mix(horizon_color * 1.15 + vec3(0.08), sun_color, 0.35 + 0.4 * sd);
		lit = mix(lit, top_color * 1.6 + vec3(0.03), night);
		col = mix(col, lit, c * 0.85);
	}
	if (EYEDIR.y < 0.0) {
		col = mix(horizon_color, horizon_color * 0.55, clamp(-EYEDIR.y * 4.0, 0.0, 1.0));
	}
	COLOR = col;
}
