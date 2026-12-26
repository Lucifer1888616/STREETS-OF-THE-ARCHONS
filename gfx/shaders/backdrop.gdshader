shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

// Far mountains and city skylines on a ring that travels with the camera.
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform float night = 0.0;
uniform float haze = 0.0;
uniform vec3 cities[3];   // x, z direction (unit) and angular half width

varying vec3 local;

float hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
float noise(float x) {
	float i = floor(x), f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void vertex() { local = VERTEX; }

void fragment() {
	float ang = atan(local.x, local.z);       // -PI..PI, +z is south
	float h = local.y / 260.0;                // height up the ring
	float north = smoothstep(0.2, 1.0, -cos(ang));
	float u = ang * 180.0 / PI;
	float far_ridge = 0.16 + noise(u * 0.045 + 3.0) * 0.26 + noise(u * 0.17) * 0.07 + north * 0.24;
	float near_ridge = 0.08 + noise(u * 0.09 + 40.0) * 0.17 + noise(u * 0.4) * 0.03 + north * 0.08;
	// skylines: blocks of towers in the direction of each city
	float tower = 0.0;
	float lamp = 0.0;
	for (int i = 0; i < 3; i++) {
		float to = atan(cities[i].x, cities[i].y);
		float d = abs(atan(sin(ang - to), cos(ang - to)));
		if (d < cities[i].z) {
			float cell = floor(u * 0.9);
			float t = (0.1 + hash(cell + float(i) * 17.0) * 0.3) * (1.0 - pow(d / cities[i].z, 2.0));
			if (fract(u * 0.9) > 0.14 && t > tower) {
				tower = t;
				lamp = step(0.8, hash(floor(u * 4.0) + floor(h * 90.0) * 31.0));
			}
		}
	}
	vec3 far_col = mix(horizon, zenith * 0.62, 0.42 - haze * 0.25);
	vec3 near_col = mix(horizon, zenith * 0.4, 0.62 - haze * 0.3);
	vec3 col = far_col;
	float a = step(h, far_ridge);
	if (h < tower) {
		col = mix(horizon, zenith * 0.3, 0.55 - haze * 0.25) + vec3(1.0, 0.8, 0.45) * lamp * night * 0.7;
		a = 1.0;
	}
	if (h < near_ridge) {
		col = near_col;
		a = 1.0;
	}
	// sink into the horizon haze at the foot
	col = mix(horizon, col, smoothstep(0.0, 0.13, h));
	ALBEDO = col;
	ALPHA = a;
}
