shader_type spatial;
// A billboard of light hanging over the street.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float seed = 0.0;
float h1(float p) { return fract(sin(p * 127.1 + seed) * 43758.5453); }
void fragment() {
	vec2 u = UV;
	float t = TIME * 0.25;
	float a = 0.16;
	vec2 e = min(u, 1.0 - u);
	a += 0.7 * (1.0 - smoothstep(0.008, 0.02, min(e.x * 2.0, e.y)));
	float row = floor(u.y * 9.0);
	float inrow = smoothstep(0.2, 0.3, fract(u.y * 9.0)) * smoothstep(0.85, 0.75, fract(u.y * 9.0));
	float len = 0.25 + 0.6 * h1(row + floor(t));
	a += 0.42 * inrow * step(0.07, u.x) * step(u.x, len) * step(0.25, h1(floor(u.x * 26.0) + row * 7.0)) * step(row, 5.5) * step(0.5, row);
	vec2 c = (u - vec2(0.76, 0.6)) * vec2(1.6, 1.0);
	float r = length(c);
	a += 0.55 * smoothstep(0.012, 0.0, abs(r - 0.2)) + 0.5 * smoothstep(0.012, 0.0, abs(r - 0.13)) * step(0.3, fract(atan(c.y, c.x) * 0.64 + t * 1.4));
	a *= 0.85 + 0.15 * sin(u.y * 180.0 + TIME * 5.0);
	a *= 0.92 + 0.08 * sin(TIME * 23.0 + seed);
	ALBEDO = mix(vec3(0.05, 0.62, 0.95), vec3(0.45, 0.95, 1.0), a);
	ALPHA = clamp(a, 0.0, 1.0) * 0.85;
}
