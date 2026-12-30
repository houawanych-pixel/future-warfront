shader_type spatial;
// Every flame, puff, spark, bolt, scorch mark and ring in the battle. Each one is written once when it is born;
// from then on the graphics chip works out where it is and what it looks like from its age alone.
// Smoke and fire are flipbooks of a real fluid simulation (tools/fluid): R sunlight, G skylight, B heat, A thickness.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords, fog_disabled;
uniform float now = 0.0;
uniform sampler2D fire_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D puff_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D dirt_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 sun : source_color = vec3(1.0, 0.86, 0.72);
uniform vec3 sky : source_color = vec3(0.42, 0.42, 0.56);
varying flat vec4 info;   // type, frame, how far through its life, heat
varying flat vec4 tint;
varying float above;
varying vec3 place;

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz, s = MODEL_MATRIX[1].xyz, l = MODEL_MATRIX[2].xyz;
	float age = now - s.z, k = age / max(l.x, 0.001);
	float type = floor(INSTANCE_CUSTOM.x + 0.5);
	vec2 q = UV - 0.5;
	tint = COLOR;
	info = vec4(type, 0.0, k, INSTANCE_CUSTOM.y);
	above = 1.0;
	place = p;
	if (age < 0.0 || k >= 1.0 || l.x <= 0.0) {
		VERTEX = vec3(0.0, -999.0, 0.0);
	} else {
		vec3 right = INV_VIEW_MATRIX[0].xyz, up = INV_VIEW_MATRIX[1].xyz, back = INV_VIEW_MATRIX[2].xyz;
		float go = (l.y > 0.0) ? (1.0 - exp(-l.y * age)) / l.y : age;
		vec3 at = p + v * go;
		if (type > 7.5) {            // one stretch of a smoke trail, from where it was to where it is
			float len = length(v);
			vec3 d = v / max(len, 0.001);
			vec3 side = normalize(cross(d, back) + vec3(0.00001));
			float w = mix(s.x, s.y, 1.0 - exp(-2.6 * k));
			at = p + vec3(0.0, l.z * age, 0.0);
			VERTEX = at + side * q.x * w + d * q.y * (len + w * 0.55);
			place = VERTEX;
			above = max(0.0, VERTEX.y + 0.2);
			info.y = (len + w * 0.55) / max(w, 0.001);
		} else if (type < 3.5) {            // smoke, dirt, fire, glow: facing the camera
			at.y += l.z * age;
			float size = mix(s.x, s.y, 1.0 - exp(-3.2 * k)) ;
			if (type > 2.5) size = mix(s.x, s.y, k);
			float a = INSTANCE_CUSTOM.z, c = cos(a), n = sin(a);
			vec2 r = vec2(q.x * c - q.y * n, q.x * n + q.y * c);
			float lift = 0.0;
			if (type < 0.5) lift = 0.26; else if (type < 1.5) lift = 0.12; else if (type < 2.5) lift = 0.35;
			VERTEX = at + (right * r.x - up * (r.y - lift)) * size + back * size * ((type > 2.5) ? 0.5 : 0.42);
			float f0 = INSTANCE_CUSTOM.w, f1 = 63.0;
			if (f0 >= 100.0) { f0 -= 100.0; f1 = 20.0; }   // a flame: only the burning part
			info.y = mix(f0, f1, (type < 0.5) ? pow(k, 1.15) : k);
			above = at.y + (-r.y + lift) * size * 0.8 + 0.25;
		} else if (type < 5.5) {     // bolts and sparks: a streak along the way it flies
			vec3 d = v;
			if (type > 4.5) { at.y += l.z * age * age * 0.5; d = v * exp(-l.y * age) + vec3(0.0, l.z * age, 0.0); at.y = max(at.y, 0.04); }
			d = normalize(d + vec3(0.0001));
			vec3 side = normalize(cross(d, back) + vec3(0.00001));
			VERTEX = at + side * q.x * s.x + d * q.y * s.y + back * 0.3;
		} else {                     // scorch marks and rings: flat on the ground
			float size = (type < 6.5) ? s.x : mix(s.x, s.y, 1.0 - pow(1.0 - k, 3.0));
			float a = INSTANCE_CUSTOM.z, c = cos(a), n = sin(a);
			VERTEX = at + vec3(q.x * c - q.y * n, 0.0, q.x * n + q.y * c) * size;
		}
	}
}

vec3 burn(float h) {
	vec3 c = mix(vec3(0.0), vec3(0.62, 0.09, 0.012), smoothstep(0.0, 0.22, h));
	c = mix(c, vec3(1.5, 0.42, 0.06), smoothstep(0.18, 0.45, h));
	c = mix(c, vec3(2.4, 1.15, 0.28), smoothstep(0.4, 0.72, h));
	return mix(c, vec3(3.0, 2.3, 1.3), smoothstep(0.7, 1.0, h));
}
vec4 cell(sampler2D t, vec2 uv, float f, float lod) {
	float e = 0.006 * exp2(lod * 0.8);   // a small far-off puff reads a smaller picture, so it stays soft
	return textureLod(t, (clamp(uv, e, 1.0 - e) + vec2(mod(f, 8.0), floor(f / 8.0))) / 8.0, lod);
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float type = info.x, k = info.z;
	vec2 c = UV - 0.5;
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (type > 7.5) {
		float x = c.x * 2.0, y = UV.y * info.y, end = 0.5;
		float n = noise(place.xz * 3.1 + place.y * 2.3) * 0.6 + noise(place.zx * 7.7 - place.y * 5.0) * 0.4;
		float body = (1.0 - x * x); body *= body;
		body *= smoothstep(0.0, end, y) * smoothstep(0.0, end, info.y - y);
		float worn = smoothstep(0.1, 1.0, k);
		a = clamp(body * (0.65 + 0.7 * n) - worn * n * 0.55, 0.0, 1.0) * tint.a * (1.0 - worn * worn) * smoothstep(0.0, 0.3, above);
		rgb = tint.rgb * (sun * (0.62 - 0.28 * x) + sky * 0.42) * a;
	} else if (type < 2.5) {
		float f = floor(info.y), m = info.y - f, g = min(f + 1.0, 63.0);
		vec4 t;
		float lod = clamp(log2(length(fwidth(UV)) * ((type < 1.5) ? 256.0 : 128.0) * 0.8), 0.0, 4.0);
		if (type < 0.5) t = mix(cell(fire_tex, UV, f, lod), cell(fire_tex, UV, g, lod), m);
		else if (type < 1.5) t = mix(cell(puff_tex, UV, f, lod), cell(puff_tex, UV, g, lod), m);
		else t = mix(cell(dirt_tex, UV, f, lod), cell(dirt_tex, UV, g, lod), m);
		// it thins from the wispy edge inwards, and never cuts a line across the ground
		float worn = (type < 0.5) ? smoothstep(0.55, 1.0, k) : smoothstep(0.12, 1.0, k);
		float body = (type < 0.5) ? t.a : t.a * t.a * (1.6 - 0.6 * t.a);
		a = clamp((body - worn * 0.75) / (1.0 - worn * 0.7), 0.0, 1.0) * tint.a * smoothstep(0.0, 0.07, k + 0.02) * (1.0 - smoothstep(0.8, 1.0, k)) * smoothstep(0.0, 0.5, above);
		rgb = tint.rgb * (sun * t.r * 1.35 + sky * t.g * 0.95) * a;
		vec3 e = burn(t.b * info.w) * smoothstep(0.1, 0.24, t.b) * smoothstep(0.04, 0.3, t.a);
		rgb += e * (1.0 - smoothstep(0.75, 1.0, k)) * smoothstep(0.0, 0.3, above);
		rgb = 1.0 - exp(-rgb * 1.25);
	} else if (type < 3.5) {
		float r = length(c) * 2.0, g = max(0.0, 1.0 - r);
		rgb = (tint.rgb * g * g + vec3(1.0) * pow(g, 6.0) * 0.9) * tint.a * (1.0 - k);
	} else if (type < 5.5) {
		float w = 1.0 - abs(c.x) * 2.0, h = smoothstep(0.0, 0.7, UV.y) * smoothstep(1.0, 0.9, UV.y);
		if (type > 4.5) h = smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.5, UV.y);
		rgb = (tint.rgb * w + vec3(1.0) * pow(w, 4.0) * 0.8) * h * 1.6 * ((type > 4.5) ? 1.0 - k * k : 1.0) * tint.a;
	} else if (type < 6.5) {
		float r = length(c) * 2.0, n = noise(UV * 7.0 + tint.rg * 91.0) * 0.6 + noise(UV * 17.0) * 0.4;
		a = smoothstep(1.0, 0.25, r + (n - 0.5) * 0.7) * tint.a * (1.0 - smoothstep(0.8, 1.0, k));
		rgb = tint.rgb * a + vec3(1.0, 0.28, 0.05) * smoothstep(0.62, 0.8, n) * smoothstep(0.8, 0.1, r) * exp(-k * 26.0) * 1.3;
	} else {
		float r = length(c) * 2.0;
		rgb = tint.rgb * smoothstep(0.62, 0.97, r) * smoothstep(1.0, 0.97, r) * tint.a * (1.0 - k) * (1.0 - k);
	}
	ALBEDO = rgb;
	ALPHA = a;
}
