shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float night_factor;

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
	ALBEDO = vec3(1.0, 0.72, 0.36) * a * night_factor * 0.8;
}
