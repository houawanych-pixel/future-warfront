shader_type spatial;
// Streets of the whole map: asphalt, kerbs, slabs, crossings, gardens, the plaza, the bases, light under the
// street lamps at night, and the ash and grit that falling buildings leave behind.
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D ash : filter_linear, repeat_disable, hint_default_black;   // r: ash and grit, g: shade from what stands there
global uniform vec4 sky_low_g : source_color;
uniform vec2 rx[5];
uniform vec2 rz[7];
uniform vec4 park[8];      // x, z, half width, half depth
uniform vec4 flag_col[5];  // rgb, how far captured
uniform vec2 flag_at[5];
uniform vec2 half_map = vec2(150.0, 236.0);
uniform float night = 0.0;
uniform float wet = 0.0;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float line(float d, float w, float aa) { return 1.0 - smoothstep(w - aa, w + aa, abs(d)); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float aa = max(fwidth(p.x), fwidth(p.y)) * 0.7 + 0.006;
	float near = clamp(1.4 - aa * 3.0, 0.0, 1.0);
	float n = noise(p * 0.09) * 0.6 + noise(p * 0.31) * 0.4;
	float fine = mix(0.5, noise(p * 3.1) * 0.55 + noise(p * 9.0) * 0.45, near);
	float bx = -99.0, bz = -99.0, sx = 0.0, sz = 0.0, wx = 0.0, wz = 0.0, pool = 0.0;
	for (int i = 0; i < 5; i++) {
		float s = p.x - rx[i].x, d = rx[i].y - abs(s);
		if (d > bx) { bx = d; sx = s; wx = rx[i].y; }
	}
	for (int i = 0; i < 7; i++) {
		float s = p.y - rz[i].x, d = rz[i].y - abs(s);
		if (d > bz) { bz = d; sz = s; wz = rz[i].y; }
	}
	// the round plaza in the middle
	float pl = length(p);
	float plaza = 27.0 - pl;
	float isle = 9.5 - pl;
	float road = max(bx, bz);
	road = max(road, min(plaza, -isle));
	road = min(road, max(-isle, -9.0) + 0.0);
	float yard = step(196.5, abs(p.y)) * step(abs(p.x), 72.0);
	road = mix(road, -5.0, yard * step(9.0, abs(p.x)));
	float on = smoothstep(-aa, aa, road);
	vec3 tar = vec3(0.115, 0.12, 0.128) * (0.72 + 0.6 * fine) * (0.8 + 0.4 * n);
	tar *= 1.0 - 0.25 * step(0.82, hash(floor(p * vec2(0.16, 0.11))));
	float wheel = exp(-pow((abs(bx > bz ? sx : sz) - 2.6) * 1.1, 2.0));
	tar *= 1.0 - 0.22 * wheel;
	float crk = smoothstep(0.018 + aa * 0.3, 0.0, abs(noise(p * 0.33 + noise(p) * 0.7) - 0.5)) * smoothstep(0.45, 0.65, n) * near;
	tar *= 1.0 - crk * 0.55;
	// paint
	float mark = 0.0, amber = 0.0;
	float cross_x = step(0.0, bz + 7.0), cross_z = step(0.0, bx + 7.0);
	if (plaza < 0.0) {
		if (bx > bz && bx > 0.0) {
			float c = 1.0 - cross_x;
			if (wx > 8.0) { amber = max(line(sx - 0.2, 0.07, aa), line(sx + 0.2, 0.07, aa)) * c; mark = line(abs(sx) - 4.4, 0.08, aa) * step(0.5, fract(p.y / 6.0)) * c; }
			else mark = line(sx, 0.08, aa) * step(0.5, fract(p.y / 6.0)) * c;
			mark = max(mark, line(bx - 0.45, 0.07, aa) * c);
			mark = max(mark, step(0.5, fract(p.x / 1.1)) * step(bz, -2.2) * step(-5.6, bz) * step(0.7, bx));
		} else if (bz > 0.0) {
			float c = 1.0 - cross_z;
			mark = line(sz, 0.08, aa) * step(0.5, fract(p.x / 6.0)) * c;
			mark = max(mark, line(bz - 0.45, 0.07, aa) * c);
			mark = max(mark, step(0.5, fract(p.y / 1.1)) * step(bx, -2.2) * step(-5.6, bx) * step(0.7, bz));
		}
	} else mark = line(pl - 18.0, 0.09, aa) * step(0.4, fract(atan(p.y, p.x) * 7.0));
	float worn = smoothstep(0.2, 0.55, noise(p * 2.3) * 0.6 + n * 0.55);
	tar = mix(tar, vec3(0.6), mark * worn * 0.8);
	tar = mix(tar, vec3(0.7, 0.33, 0.03), amber * worn * 0.8);
	// pavement slabs, big and small, with kerbs
	vec2 sl = p / vec2(2.0, 2.0);
	sl.x += 0.5 * mod(floor(sl.y), 2.0);
	vec2 sq = abs(fract(sl) - 0.5);
	float joint = mix(1.0, smoothstep(0.5, 0.485 - aa * 0.4, max(sq.x, sq.y)), near);
	vec3 pave = vec3(0.33, 0.335, 0.34) * (0.82 + 0.26 * hash(floor(sl))) * mix(0.55, 1.0, joint) * (0.74 + 0.45 * n) * (0.88 + 0.22 * fine);
	float kerb = smoothstep(-0.45 - aa, -0.45 + aa, road) * (1.0 - on);
	pave = mix(pave, vec3(0.47, 0.47, 0.46) * (0.85 + 0.25 * fine), kerb);
	// gardens
	float lawn = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 q = abs(p - park[i].xy) - park[i].zw;
		float d = max(q.x, q.y);
		lawn = max(lawn, smoothstep(aa, -aa, d + 0.6));
		vec2 g = p - park[i].xy;
		float way = max(max(line(g.x, 1.3, aa), line(g.y, 1.3, aa)), smoothstep(7.0 + aa, 7.0 - aa, length(g)));
		if (d < 0.0) lawn *= 1.0 - way;
	}
	// verge of grass between street and tower
	float verge = step(road, -4.6) * step(-6.6, road) * step(0.42, hash(floor(p / 16.0))) * (1.0 - yard) * step(plaza, -4.0);
	lawn = max(lawn, verge * 0.95);
	vec3 green = texture(grass, p * 0.12).rgb * mix(vec3(0.34, 0.48, 0.24), vec3(0.55, 0.62, 0.32), n) * (0.6 + 0.7 * fine);
	pave = mix(pave, green, lawn);
	vec3 c = mix(pave, tar, on);
	// the island in the plaza: rings of pale stone and light
	float ring = 0.0;
	if (isle > -0.5) {
		float seam = smoothstep(0.06 + aa, 0.03, abs(fract(pl / 1.6) - 0.5) * 1.6);
		c = mix(c, vec3(0.5, 0.5, 0.49) * (0.8 + 0.3 * hash(vec2(floor(pl / 1.6), floor(atan(p.y, p.x) * 5.0)))) * (1.0 - seam * 0.5), step(0.0, isle));
		ring = line(isle - 0.5, 0.09, aa) + line(isle - 5.0, 0.06, aa);
	}
	// the bases: plated ground with hazard lines
	if (yard > 0.5) {
		vec2 cell = p / vec2(6.0, 4.5); cell.x += floor(cell.y) * 0.5;
		vec2 e = abs(fract(cell) - 0.5) * vec2(6.0, 4.5);
		float seam = smoothstep(0.03, 0.1 + aa, min(3.0 - e.x, 2.25 - e.y));
		vec3 plate = vec3(0.2, 0.205, 0.215) * (0.8 + 0.3 * hash(floor(cell))) * mix(0.45, 1.0, seam) * (0.75 + 0.5 * n);
		c = mix(c, plate, 1.0 - on);
		float hz = line(abs(p.x) - 11.0, 0.45, aa);
		c = mix(c, mix(vec3(0.03), vec3(0.72, 0.4, 0.02), step(0.5, fract((p.x + p.y) * 0.5))), hz * worn);
	}
	// capture ring of each flag, in the colour of whoever holds it
	vec3 fl = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		float d = length(p - flag_at[i]);
		fl += flag_col[i].rgb * line(d - 17.0, 0.14, aa) * step(0.35, fract(atan(p.y - flag_at[i].y, p.x - flag_at[i].x) * 5.0));
	}
	// ash, grit and broken glass where things came down
	vec2 au = (p + half_map) / (half_map * 2.0);
	float as = texture(ash, au).r;
	float cover = smoothstep(0.15, 0.75, as * 1.25 + (fine - 0.5) * 0.7 + (n - 0.5) * 0.4) * step(0.01, as);
	vec3 dust = mix(vec3(dot(texture(dirt, p * 0.16).rgb, vec3(0.4))), texture(dirt, p * 0.16).rgb, 0.18) * vec3(0.8, 0.775, 0.74) * (0.7 + 0.5 * fine);
	dust = mix(dust, vec3(0.05), step(0.86, hash(floor(p * 4.0))) * 0.6 * near);
	dust = mix(dust, vec3(0.5), step(0.93, hash(floor(p * 2.6) + 4.0)) * 0.5 * near);
	c = mix(c, dust, cover * 0.88);
	float grit = step(0.955, hash(floor(p * 3.0))) * smoothstep(1.4, 0.0, abs(road)) * near;
	c = mix(c, vec3(0.3, 0.28, 0.25), grit * 0.5);
	// pools of lamplight
	if (night > 0.01) {
		vec2 cellp = vec2(abs(abs(sx) - wx - 0.2), abs(mod(p.y + 13.0, 26.0) - 13.0));
		vec2 cellq = vec2(abs(abs(sz) - wz - 0.2), abs(mod(p.x + 13.0, 26.0) - 13.0));
		pool = exp(-dot(cellp, cellp) * 0.018) * step(bz, -6.0) + exp(-dot(cellq, cellq) * 0.018) * step(bx, -6.0);
	}
	float ao = 1.0 - 0.72 * smoothstep(0.0, 1.0, texture(ash, au).g);
	c *= ao;
	// thin worn sheen on the asphalt: the low sky smeared along the street
	vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
	float fr = pow(1.0 - clamp(-look.y, 0.0, 1.0), 6.0);
	vec3 sheen = sky_low_g.rgb * fr * on * (0.1 + 0.22 * wheel) * (1.0 - cover) * ao;
	ALBEDO = c;
	AO = ao;
	AO_LIGHT_AFFECT = 0.2;
	EMISSION = sheen + (c * 3.4 + 0.035) * vec3(1.0, 0.84, 0.6) * pool * night + (vec3(0.08, 0.75, 1.0) * ring * 0.7 + fl * 0.8) * mix(0.55, 1.2, night) * (1.0 - cover * 0.8);
	ROUGHNESS = mix(0.95, 0.72, on);
	SPECULAR = 0.3;
}
