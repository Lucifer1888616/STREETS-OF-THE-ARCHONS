shader_type spatial;
render_mode vertex_lighting, specular_disabled, cull_back, blend_mix, depth_draw_never;

// Tinted see-through car glass with the same faked sky reflection as the paint.
global uniform float night_factor;

void fragment() {
	ALBEDO = COLOR.rgb;
	vec3 n = normalize(NORMAL);
	vec3 view = normalize(VIEW);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-view, n), 0.0)).xyz;
	vec3 env = mix(vec3(0.06), mix(vec3(0.78, 0.82, 0.92), vec3(0.28, 0.48, 0.85), clamp(r.y * 1.8, 0.0, 1.0)), smoothstep(-0.08, 0.06, r.y));
	env *= mix(vec3(1.0), vec3(0.2, 0.22, 0.36), night_factor);
	float fres = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 2.5);
	EMISSION = env * (0.07 + 0.55 * fres);
	ALPHA = clamp(0.38 + 0.5 * fres, 0.0, 0.9);
}
