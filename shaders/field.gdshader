shader_type spatial;
// The ground of the other maps. style 0: desert sand with worn tracks. style 1: a works yard, concrete slabs outside, tiles inside.
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D ash : filter_linear, repeat_disable, hint_default_black;    // r: grit, g: shade
uniform sampler2D plan : filter_nearest, repeat_disable, hint_default_black;  // r: indoors
uniform float style = 0.0;
uniform vec2 half_map = vec2(150.0, 236.0);
uniform vec4 flag_col[5];
uniform vec2 flag_at[5];
uniform vec4 site[2];          // x, z, half size, letter (1 = A, 2 = B)
uniform vec3 mark : source_color = vec3(0.85, 0.42, 0.06);
uniform float deck_z = 0.0;
uniform float night = 0.0;
uniform float wet = 0.0;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float line(float d, float w, float aa) { return 1.0 - smoothstep(w - aa, w + aa, abs(d)); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float aa = max(fwidth(p.x), fwidth(p.y)) * 0.7 + 0.006;
	float near = clamp(1.4 - aa * 3.0, 0.0, 1.0);
	float n = noise(p * 0.07) * 0.55 + noise(p * 0.27) * 0.45;
	float fine = mix(0.5, noise(p * 3.1) * 0.55 + noise(p * 9.0) * 0.45, near);
	vec3 c; vec3 em = vec3(0.0); float rough = 0.95;
	vec2 au = (p + half_map) / (half_map * 2.0);
	vec2 sh = texture(ash, au).rg;
	if (style < 0.5) {
		vec3 tex = texture(dirt, p * 0.11).rgb;
		float g = dot(tex, vec3(0.33));
		c = mix(vec3(0.5, 0.31, 0.18), vec3(0.64, 0.45, 0.28), n) * (0.62 + g * 1.1) * (0.85 + 0.3 * fine);
		// wind ripples, and stony flats between the dunes
		float rip = sin(p.x * 2.1 + p.y * 3.4 + noise(p * 0.4) * 7.0);
		c *= 1.0 + rip * 0.06 * near * smoothstep(0.35, 0.6, n);
		float flat_ = smoothstep(0.42, 0.3, n);
		c = mix(c, vec3(0.36, 0.23, 0.15) * (0.7 + 0.6 * fine), flat_ * 0.7);
		c = mix(c, vec3(0.28, 0.17, 0.11), step(0.95, hash(floor(p * 2.2))) * 0.55 * near);
		// the highway down the middle and the track across, half buried
		float wob = (noise(vec2(p.y * 0.02, 3.0)) - 0.5) * 6.0;
		float hw = abs(p.x - wob * 0.0) - 6.0;
		float tr = abs(p.y - (noise(vec2(p.x * 0.03, 9.0)) - 0.5) * 10.0) - 4.0;
		float road = smoothstep(0.5, -0.5, hw + (noise(p * 0.5) - 0.5) * 2.4) * smoothstep(0.25, 0.5, 0.62 + noise(p * 0.13) * 0.5 - n * 0.35);
		vec3 tar = vec3(0.17, 0.155, 0.14) * (0.75 + 0.5 * fine);
		tar = mix(tar, vec3(0.62, 0.44, 0.12), line(p.x, 0.12, aa) * step(0.4, fract(p.y / 7.0)) * 0.7);
		c = mix(c, tar, road * 0.9);
		float rut = max(line(abs(p.y - (noise(vec2(p.x * 0.03, 9.0)) - 0.5) * 10.0) - 1.3, 0.35, 0.3), 0.0);
		c *= 1.0 - rut * 0.22 * (1.0 - road) - smoothstep(0.0, -3.0, tr) * 0.08;
		float yard = step(196.5, abs(p.y)) * step(abs(p.x), 72.0);
		vec2 cell = p / vec2(6.0, 4.5); cell.x += floor(cell.y) * 0.5;
		vec2 e = abs(fract(cell) - 0.5) * vec2(6.0, 4.5);
		float seam = smoothstep(0.03, 0.1 + aa, min(3.0 - e.x, 2.25 - e.y));
		c = mix(c, mix(vec3(0.27, 0.25, 0.23) * (0.8 + 0.3 * hash(floor(cell))) * mix(0.45, 1.0, seam), c, smoothstep(0.45, 0.7, n)), yard);
	} else {
		float in_ = texture(plan, au).r;
		if (style > 1.5) {            // a flight deck: dark plates, a runway line, tie-down points, worn paint
			sh = vec2(0.0);
			vec2 g = p / vec2(6.0, 3.0); g.x += 0.5 * mod(floor(g.y), 2.0);
			vec2 e = abs(fract(g) - 0.5) * vec2(6.0, 3.0);
			float seam = smoothstep(0.02, 0.08 + aa, min(3.0 - e.x, 1.5 - e.y));
			c = vec3(0.17, 0.178, 0.19) * (0.85 + 0.25 * hash(floor(g))) * mix(0.45, 1.0, seam) * (0.75 + 0.45 * n) * (0.85 + 0.3 * fine);
			c *= 1.0 - 0.45 * smoothstep(0.55, 0.8, noise(p * vec2(0.05, 0.5)));      // skid marks along the runway
			vec2 td = abs(fract(p / 3.0) - 0.5) * 3.0;
			c = mix(c, vec3(0.04), smoothstep(0.14 + aa, 0.12, length(td)) * near);
			float w = 0.45 + 0.55 * smoothstep(0.25, 0.6, noise(p * 2.1));
			float z = p.y - deck_z;
			float run = line(z, 0.18, aa) * step(0.45, fract(p.x / 8.0));
			run = max(run, line(abs(z) - 8.5, 0.1, aa));
			c = mix(c, vec3(0.7, 0.7, 0.66), run * w * 0.8);
			c = mix(c, mix(vec3(0.03), mark, step(0.5, fract((p.x + p.y) * 0.5))), line(abs(z) - 18.4, 0.45, aa) * w);
			rough = 0.7;
		} else
		if (in_ > 0.5) {
			vec2 g = p / 1.0, q = abs(fract(g) - 0.5);
			float joint = mix(1.0, smoothstep(0.5, 0.48 - aa * 0.4, max(q.x, q.y)), near);
			c = mix(vec3(0.42, 0.43, 0.44), vec3(0.34, 0.355, 0.37), step(0.5, hash(floor(g)))) * mix(0.6, 1.0, joint) * (0.85 + 0.25 * n) * (0.9 + 0.2 * fine);
			c *= 1.0 - 0.3 * smoothstep(0.62, 0.8, noise(p * 0.8 + 5.0));
			em = c * vec3(1.0, 0.94, 0.84) * 0.42;      // the ceiling lamps
			rough = 0.4;
		} else {
			vec2 g = p / vec2(4.0, 4.0), q = abs(fract(g) - 0.5) * 4.0;
			float joint = smoothstep(2.0, 1.95 - aa, max(q.x, q.y));
			c = vec3(0.36, 0.345, 0.32) * (0.82 + 0.24 * hash(floor(g))) * mix(0.5, 1.0, joint) * (0.72 + 0.5 * n) * (0.85 + 0.3 * fine);
			float crk = smoothstep(0.018 + aa * 0.3, 0.0, abs(noise(p * 0.33 + noise(p) * 0.7) - 0.5)) * smoothstep(0.45, 0.65, n) * near;
			c *= 1.0 - crk * 0.5;
			c = mix(c, vec3(0.17, 0.155, 0.13), smoothstep(0.6, 0.85, noise(p * 0.21 + 31.0)) * 0.5);      // oil and mud
			c = mix(c, texture(dirt, p * 0.2).rgb * 0.8, smoothstep(0.62, 0.78, noise(p * 0.16 + 12.0)) * 0.45);
		}
		// the two sites: a hazard frame and a big letter
		for (int i = 0; i < 2; i++) {
			if (site[i].w < 0.5) continue;
			vec2 q = p - site[i].xy; float h = site[i].z;
			float d = max(abs(q.x), abs(q.y));
			float worn = 0.55 + 0.45 * smoothstep(0.25, 0.6, noise(p * 2.1));
			float fr = line(d - h, 0.32, aa);
			c = mix(c, mix(vec3(0.03), mark, step(0.5, fract((p.x + p.y) * 0.6))), fr * worn);
			if (site[i].w > 2.5) {        // the way out: a green pad
				c = mix(c, vec3(0.1, 0.55, 0.22), max(line(length(q) - h * 0.62, 0.3, aa), 1.0 - smoothstep(0.9, 0.9 + aa, length(q))) * worn);
				continue;
			}
			vec2 u = vec2(q.y, q.x) / (h * 0.55); float s;      // reads the right way up on the map
			if (site[i].w < 1.5) s = min(min(seg(u, vec2(-0.6, -1.0), vec2(0.0, 1.0)), seg(u, vec2(0.6, -1.0), vec2(0.0, 1.0))), seg(u, vec2(-0.36, -0.25), vec2(0.36, -0.25)));
			else { float top = abs(length((u - vec2(0.05, 0.5)) * vec2(1.0, 1.0)) - 0.5); float bot = abs(length(u - vec2(0.05, -0.5)) - 0.5);
				s = min(seg(u, vec2(-0.5, -1.0), vec2(-0.5, 1.0)), min(u.x > 0.05 ? min(top, bot) : 9.0, min(seg(u, vec2(-0.5, 1.0), vec2(0.05, 1.0)), min(seg(u, vec2(-0.5, 0.0), vec2(0.05, 0.0)), seg(u, vec2(-0.5, -1.0), vec2(0.05, -1.0)))))); }
			c = mix(c, mark, (1.0 - smoothstep(0.13, 0.13 + aa * 0.4 + 0.02, s)) * worn * 0.85);
		}
	}
	vec3 fl = vec3(0.0);
	if (style < 0.5) for (int i = 0; i < 5; i++) fl += flag_col[i].rgb * line(length(p - flag_at[i]) - 17.0, 0.14, aa) * step(0.35, fract(atan(p.y - flag_at[i].y, p.x - flag_at[i].x) * 5.0));
	float cover = smoothstep(0.15, 0.75, sh.r * 1.25 + (fine - 0.5) * 0.7) * step(0.01, sh.r);
	c = mix(c, vec3(0.3, 0.28, 0.26) * (0.6 + 0.6 * fine), cover * 0.8);
	float ao = 1.0 - 0.72 * smoothstep(0.0, 1.0, sh.g);
	ALBEDO = c * ao; AO = ao; AO_LIGHT_AFFECT = 0.2;
	EMISSION = em * ao + fl * 0.8 * mix(0.55, 1.2, night);
	ROUGHNESS = rough; SPECULAR = 0.3;
}
