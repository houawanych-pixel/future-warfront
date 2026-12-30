shader_type spatial;
// A fake volumetric beam: a cone that is brightest at the lamp and where you look through its middle.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float night = 0.0;
void fragment() {
	float mid = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float a = mid * pow(1.0 - UV.y, 1.6) * night * 0.75;
	ALBEDO = vec3(1.0, 0.84, 0.6) * a;
}
