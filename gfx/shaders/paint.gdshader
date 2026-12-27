shader_type spatial;
render_mode specular_disabled, cull_back, ambient_light_disabled;

// Toy-bright lacquer: soft two-tone body, a clean sky reflection, a hard white glint.
global uniform float night_factor;

void fragment() {
	ALBEDO = COLOR.rgb;
	vec3 n = normalize(NORMAL);
	vec3 view = normalize(VIEW);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-view, n), 0.0)).xyz;
	vec3 sky = mix(vec3(0.85, 0.93, 1.0), vec3(0.25, 0.55, 0.95), clamp(r.y * 1.8, 0.0, 1.0));
	float horizon = smoothstep(-0.03, 0.05, r.y);
	float fres = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 3.0);
	float glint = smoothstep(0.955, 0.975, dot(normalize(r), normalize(vec3(0.3, 0.8, 0.35))));
	float dim = 1.0 - night_factor * 0.65;
	EMISSION = COLOR.rgb * mix(0.4, 0.2, night_factor) + sky * horizon * (0.07 + 0.4 * fres) * dim + vec3(glint * 0.6 * dim);
}

void light() {
	float d = dot(NORMAL, LIGHT) * ATTENUATION;
	float tone = smoothstep(0.02, 0.2, d) * 0.36 + smoothstep(0.55, 0.72, d) * 0.2;
	DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;
}
