shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float dot = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = dot > 0.5 ? pow(max(0.0, 1.0 - r), 2.5) * 2.4 : 0.42;
	ALBEDO = (vec3(1.0, 0.06, 0.03) + vec3(0.5, 0.35, 0.3) * dot * step(r, 0.28)) * k;
}
