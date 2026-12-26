shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

// Far triangles for mountains, blocks for cities, and solids hanging in the air.
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform float night = 0.0;
uniform float haze = 0.0;
uniform vec3 cities[3];

varying vec3 local;

float hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }

float peaks(float u, float width, float seed) {
	float c = floor(u / width);
	float x = fract(u / width);
	return hash(c + seed) * max(0.0, 1.0 - abs(x - 0.5) * 2.0);
}

void vertex() { local = VERTEX; }

void fragment() {
	float ang = atan(local.x, local.z);
	float h = local.y / 260.0;
	float u = ang * 180.0 / PI + 180.0;
	float north = smoothstep(0.2, 1.0, -cos(ang));
	float far_ridge = 0.1 + peaks(u, 24.0, 3.0) * 0.42 + north * 0.22 * peaks(u, 36.0, 9.0);
	float near_ridge = 0.05 + peaks(u + 7.0, 15.0, 40.0) * 0.26;
	float tower = 0.0;
	for (int i = 0; i < 3; i++) {
		float to = atan(cities[i].x, cities[i].y);
		float d = abs(atan(sin(ang - to), cos(ang - to)));
		if (d < cities[i].z) {
			float cell = floor(u * 0.6);
			float t = (0.12 + floor(hash(cell + float(i) * 17.0) * 4.0) * 0.09) * (1.0 - pow(d / cities[i].z, 2.0));
			if (fract(u * 0.6) > 0.18) tower = max(tower, t);
		}
	}
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (h < far_ridge) { col = mix(horizon, vec3(0.33, 0.22, 0.5), 0.45 - haze * 0.25); a = 1.0; }
	if (h < tower) { col = mix(horizon, zenith * 0.3, 0.6 - haze * 0.25); a = 1.0; }
	if (h < near_ridge) { col = mix(horizon, vec3(0.12, 0.3, 0.38), 0.6 - haze * 0.3); a = 1.0; }
	// floating discs and diamonds
	float c = floor(u / 45.0);
	vec2 p = vec2((fract(u / 45.0) - 0.5) * 45.0, (h - (0.6 + hash(c) * 0.3)) * 57.0);
	float shape = hash(c + 5.0) > 0.5 ? length(p) : (abs(p.x) + abs(p.y)) * 0.8;
	if (hash(c + 11.0) > 0.35 && shape < 1.4 + hash(c + 2.0) * 1.6) {
		col = mix(horizon, hash(c) > 0.5 ? vec3(0.95, 0.66, 0.16) : vec3(0.82, 0.25, 0.2), 0.75);
		a = 1.0;
	}
	ALBEDO = col * mix(1.0, 0.55, night);
	ALPHA = a;
}
