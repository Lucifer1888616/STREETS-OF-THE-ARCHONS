shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float night_factor;
uniform vec3 colour : source_color = vec3(1.0, 0.72, 0.36);
uniform float day_level = 0.0;  // how much still shows in daylight

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
	ALBEDO = colour * a * max(night_factor, day_level) * 0.8;
}
