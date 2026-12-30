shader_type spatial;
// The broken side of a building: poured concrete, the edges of the floors, rusted bars, plaster and brick dust.
render_mode cull_front;
uniform float ghost = 0.0;
varying vec3 rest;
varying vec3 rn;
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { rest = VERTEX; rn = NORMAL; }
void fragment() {
	if (ghost > 0.01 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) < ghost) discard;
	vec3 a = abs(rn);
	vec2 q = a.y > a.x && a.y > a.z ? rest.xz : (a.x > a.z ? rest.zy : rest.xy);
	float n = n2(q * 1.3) * 0.5 + n2(q * 4.7) * 0.3 + n2(q * 13.0) * 0.2;
	vec3 c = mix(vec3(0.2, 0.2, 0.205), vec3(0.5, 0.5, 0.5), n);
	c = mix(c, vec3(0.12, 0.13, 0.15) * (0.7 + 0.6 * n), smoothstep(0.52, 0.62, n2(q * 0.8 + 7.0)) * 0.75);
	float aa = fwidth(q.y) + fwidth(q.x);
	vec2 b = q / vec2(0.42, 0.42);
	float bar = (1.0 - smoothstep(0.03, 0.05 + aa, abs(fract(b.x) - 0.5))) + (1.0 - smoothstep(0.03, 0.05 + aa, abs(fract(b.y) - 0.5)));
	c = mix(c, vec3(0.13, 0.055, 0.025), clamp(bar, 0.0, 1.0) * smoothstep(0.5, 0.36, n2(q * 1.1 + 20.0)) * 0.8 * clamp(1.0 - aa * 5.0, 0.0, 1.0));
	float crack = 1.0 - smoothstep(0.0, 0.03 + aa, abs(n2(q * 1.7 + n) - 0.5));
	c *= 1.0 - crack * 0.6;
	c = mix(c, vec3(0.03), smoothstep(0.62, 0.8, n2(q * 0.55 + 30.0)) * 0.7);
	ALBEDO = c;
	NORMAL = -NORMAL;
	ROUGHNESS = 0.97;
	SPECULAR = 0.15;
}
