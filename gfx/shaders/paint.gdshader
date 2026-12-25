shader_type spatial;
render_mode vertex_lighting, specular_disabled, cull_back;

// PS2-era "shiny car": a cheap sky/ground reflection stripe plus rim light.
global uniform float night_factor;

void fragment() {
	ALBEDO = COLOR.rgb;
	vec3 n = normalize(NORMAL);
	vec3 view = normalize(VIEW);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-view, n), 0.0)).xyz;
	vec3 sky = mix(vec3(0.75, 0.80, 0.90), vec3(0.25, 0.45, 0.80), clamp(r.y * 1.8, 0.0, 1.0));
	vec3 env = mix(vec3(0.05, 0.05, 0.06), sky, smoothstep(-0.08, 0.06, r.y));
	env = mix(env, env * vec3(0.18, 0.2, 0.35), night_factor);
	float fres = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 3.0);
	float glint = pow(clamp(dot(normalize(r), normalize(vec3(0.3, 0.8, 0.35))), 0.0, 1.0), 40.0);
	EMISSION = env * (0.09 + 0.45 * fres) + vec3(glint) * 0.35 * (1.0 - night_factor * 0.7);
}
