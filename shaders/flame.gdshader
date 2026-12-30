shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A burning exhaust. The mesh is a soft tube; its edges and its end melt away, so no cone shape ever shows.
uniform vec3 tint : source_color = vec3(0.35, 0.7, 1.0);
uniform float power = 0.0;
uniform float core = 0.0;
varying float along;
void vertex() {
	along = UV.y;
	float w = sin(TIME * 47.0 + along * 9.0) * 0.5 + sin(TIME * 71.0 - along * 14.0) * 0.5;
	VERTEX.xy *= 1.0 + w * 0.09 * along;
	VERTEX.x += sin(TIME * 33.0 + along * 5.0) * 0.05 * along * along;
}
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float face = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), mix(1.6, 0.9, core));
	float roll = n(vec2(UV.x * 7.0, along * 5.0 - TIME * 9.0)) * 0.6 + n(vec2(UV.x * 15.0, along * 11.0 - TIME * 16.0)) * 0.4;
	float fade = pow(1.0 - along, mix(1.5, 1.1, core)) * smoothstep(0.0, 0.05, along);
	float beads = 1.0 + core * 0.7 * pow(0.5 + 0.5 * cos(along * 30.0), 3.0) * (1.0 - along);
	vec3 hot = mix(tint, vec3(1.0, 0.98, 0.95), clamp(core * 0.55 + (1.0 - along * 3.4) * 0.3, 0.0, 1.0));
	ALBEDO = hot * face * fade * (0.45 + roll * 0.9) * beads * power * mix(0.62, 0.95, core);
}
