shader_type sky;

uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 sun_dir;
uniform vec3 sun_color : source_color;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform float cloud_cover = 0.45;
uniform float night = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	float band = floor(pow(h, 0.6) * 8.0) / 7.0;
	vec3 col = mix(horizon_color, top_color, clamp(band, 0.0, 1.0));
	// the sun is a target of rings; the moon a disc with a bite out of it
	float ang = acos(clamp(dot(EYEDIR, sun_dir), -1.0, 1.0));
	if (night < 0.5) {
		if (ang < 0.045) col = sun_color * 1.25;
		else if (ang < 0.17 && mod(ang, 0.034) < 0.009) col = mix(col, sun_color, 0.7);
	} else {
		float bite = acos(clamp(dot(EYEDIR, normalize(sun_dir + vec3(0.03, 0.02, 0.0))), -1.0, 1.0));
		if (ang < 0.045 && bite > 0.036) col = vec3(0.93, 0.92, 0.8);
		vec2 g = vec2(atan(EYEDIR.x, EYEDIR.z) * 26.0, EYEDIR.y * 26.0);
		vec2 cell = floor(g);
		vec2 f = abs(fract(g) - 0.5);
		if (hash(cell) > 0.91 && f.x + f.y < 0.13 && EYEDIR.y > 0.06) col = mix(col, vec3(1.0, 0.85, 0.4), night);
	}
	// ruled lines across the heavens, and two lesser suns
	float line1 = abs(dot(EYEDIR, normalize(vec3(0.6, 0.55, -0.2))));
	float line2 = abs(dot(EYEDIR, normalize(vec3(-0.35, 0.7, 0.62))) - 0.18);
	if (EYEDIR.y > 0.04 && (line1 < 0.0022 || line2 < 0.0016)) col = mix(col, vec3(0.07, 0.04, 0.14), 0.75);
	float a2 = acos(clamp(dot(EYEDIR, normalize(vec3(-0.7, 0.42, -0.55))), -1.0, 1.0));
	if (a2 < 0.075) col = mix(col, vec3(0.86, 0.23, 0.16), 0.85 - night * 0.4);
	float a3 = acos(clamp(dot(EYEDIR, normalize(vec3(0.35, 0.3, -0.9))), -1.0, 1.0));
	if (a3 < 0.05 && a3 > 0.033) col = mix(col, vec3(0.96, 0.72, 0.12), 0.9);
	// clouds are floating lozenges on a slowly turning grid
	if (EYEDIR.y > 0.08) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.25) * 2.2 + vec2(TIME * 0.008, 0.0);
		vec2 cell = floor(uv);
		if (hash(cell + 7.0) < cloud_cover * 0.75) {
			vec2 f = fract(uv) - 0.5;
			float w = 0.18 + hash(cell) * 0.24;
			float d = length(vec2(max(abs(f.x) - w, 0.0), f.y + (hash(cell + 3.0) - 0.5) * 0.3));
			if (d < 0.11) col = mix(col, mix(vec3(0.96, 0.92, 0.82), top_color * 1.7, night), 0.85);
		}
	}
	if (EYEDIR.y < 0.0) col = horizon_color * (EYEDIR.y < -0.08 ? 0.6 : 0.85);
	COLOR = col;
}
