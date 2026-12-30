shader_type spatial;
// The skin of every city building, house and car. UV.x = kind * 100 + distance along the wall, UV.y = height.
uniform vec3 wall : source_color = vec3(0.72, 0.72, 0.7);
uniform vec3 brick : source_color = vec3(0.4, 0.2, 0.15);
uniform vec3 paint : source_color = vec3(0.5, 0.08, 0.06);
uniform vec3 neon : source_color = vec3(0.2, 0.8, 1.0);
uniform vec3 accent : source_color = vec3(0.1, 0.8, 1.0);
uniform vec3 roof : source_color = vec3(0.24, 0.12, 0.1);
uniform float night = 0.0;
uniform float seed = 0.0;
uniform float by_place = 0.0;   // skyline: every copy looks a little different
uniform float soot = 0.0;
uniform float ghost = 0.0;      // see-through while your own men are behind it
varying flat float own;
varying vec3 rest;
varying float high;
varying vec3 wpos;
varying vec3 wnor;
global uniform vec4 sky_top_g : source_color;
global uniform vec4 sky_low_g : source_color;
global uniform vec4 sky_glow_g : source_color;
global uniform vec3 sun_at_g;
// what a shiny face sees: the same sky the day is painting, down to the street
vec3 mirror(vec3 d) {
	float y = d.y;
	vec3 c = mix(sky_low_g.rgb, sky_top_g.rgb, pow(clamp(y * 1.25, 0.0, 1.0), 0.55));
	c = mix(c, vec3(0.12, 0.125, 0.135) + sky_low_g.rgb * 0.18, smoothstep(0.04, -0.12, y));
	float s = max(dot(d, sun_at_g), 0.0);
	return c + sky_glow_g.rgb * pow(s, 10.0) * 0.6 + vec3(1.0, 0.9, 0.7) * pow(s, 260.0) * 2.2;
}
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	own = seed + by_place * fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9, 78.2))) * 43758.5) * 50.0;
	rest = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	high = wpos.y;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float hash_row(float y) { return fract(sin(y * 91.7) * 4375.5); }
float box(vec2 q, vec2 lo, vec2 hi, float aa) {
	vec2 a = smoothstep(lo - aa, lo + aa, q) * (1.0 - smoothstep(hi - aa, hi + aa, q));
	return a.x * a.y;
}
void fragment() {
	if (ghost > 0.01) {
		float d = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (d < ghost) discard;
	}
	float kind = floor((UV.x + 50.0) / 100.0);
	vec2 f = vec2(UV.x - kind * 100.0, UV.y);
	float fw = max(fwidth(f.x), fwidth(f.y));
	float near = clamp(1.5 - fw * 9.0, 0.0, 1.0);
	vec3 c = vec3(0.1, 0.105, 0.115);
	float rough = 0.55, metal = 0.0, spec = 0.4;
	vec3 em = vec3(0.0);
	float tone = 0.86 + 0.28 * h2(vec2(own, 3.1));
	if (kind < 0.5) {                       // dark metal
		c *= 0.8 + 0.5 * n2(f * 2.0);
		rough = 0.45; metal = 0.5;
	} else if (kind < 1.5) {                // white shell: large panels, fine joints, small hatches and vents
		vec2 g = f / vec2(1.3, 1.9);
		g.x += 0.37 * hash_row(floor(g.y) + own);
		vec2 id = floor(g), q = fract(g);
		float seam = (1.0 - box(q, vec2(0.016), vec2(0.984), fw * 0.6)) * near;
		c = wall * (0.86 + 0.24 * h2(id + own));
		vec2 hq = (q - 0.18 - 0.5 * vec2(h2(id + 3.0), h2(id + 8.0))) * vec2(1.3, 1.9);
		float hatch = box(hq, vec2(0.0), vec2(0.34, 0.13), fw * 0.5) * step(0.66, h2(id + 5.0 + own)) * near;
		c = mix(c, vec3(0.07, 0.08, 0.095), hatch);
		c *= 1.0 - seam * 0.6;
		c *= 0.9 + 0.14 * n2(vec2(f.x * 1.9, f.y * 0.28));
		rough = 0.5; spec = 0.4;
	} else if (kind < 2.5) {                // lit signs and strips
		vec2 g = f / vec2(0.2, 0.62);
		float letters = step(0.28, h2(floor(vec2(g.x, 0.0)) + own)) * step(0.18, fract(g.x)) * mix(1.0, step(0.32, h2(floor(vec2(g.x * 3.0, f.y * 9.0)) + own)), near);
		c = neon * 0.35;
		em = neon * (0.25 + 0.75 * letters) * mix(0.35, 1.5, night);
	} else if (kind < 3.5) {                // blue-black glass in tall bays
		vec2 g = f / vec2(0.36, 0.84), id = floor(g), q = fract(g);
		float mull = 1.0 - smoothstep(0.07, 0.07 + fw * 2.4, min(q.x, 1.0 - q.x));
		float slab = 1.0 - smoothstep(0.09, 0.09 + fw * 1.2, q.y);
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		float sky = n2(vec2(f.x * 0.3 + own, f.y * 0.13)) * 0.75 + 0.25 * n2(f * 0.9 + own);
		c = mix(vec3(0.03, 0.055, 0.085), vec3(0.24, 0.4, 0.55), smoothstep(0.25, 0.8, sky) * 0.8 + fres * 0.3);
		c *= 0.86 + 0.24 * h2(id + own);
		c = mix(c, vec3(0.03, 0.035, 0.042), max(mull * 0.75, slab) * mix(0.5, 1.0, near));
		float lit = step(0.965 - 0.3 * night, h2(id + own * 1.7)) * (1.0 - slab) * (1.0 - mull);
		em = mix(vec3(0.75, 0.9, 1.0), accent, 0.3) * lit * 0.5;
		rough = mix(0.14, 0.5, slab); metal = 0.3; spec = 0.8;
	} else if (kind < 4.5) {                // planters
		float l = n2(rest.xz * 5.0) * 0.6 + n2(rest.xz * 13.0) * 0.4;
		c = mix(vec3(0.02, 0.05, 0.015), vec3(0.16, 0.26, 0.06), l);
		rough = 0.95;
	} else if (kind < 5.5) {                // brick with windows
		vec2 b = f / vec2(0.3, 0.11);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 bq = fract(b);
		float joint = (1.0 - box(bq, vec2(0.04, 0.1), vec2(0.96, 0.9), fw * 4.0)) * clamp(1.0 - fw * 22.0, 0.0, 1.0);
		c = brick * tone * (0.75 + 0.5 * h2(floor(b) + own)) * (1.0 - joint * 0.45) * (0.75 + 0.4 * n2(f * 0.9));
		if (abs(NORMAL.y) < 2.0) {
			vec2 g = f / vec2(1.2, 1.7) + vec2(0.0, 0.02), id = floor(g), q = fract(g);
			float aa = fw * 0.6;
			float trim = box(q, vec2(0.18, 0.2), vec2(0.82, 0.86), aa);
			float pane = box(q, vec2(0.24, 0.27), vec2(0.485, 0.81), aa) + box(q, vec2(0.515, 0.27), vec2(0.76, 0.81), aa);
			c = mix(c, wall * 0.75, trim);
			c = mix(c, vec3(0.05, 0.075, 0.1) + 0.12 * n2(f * 0.6 + own), pane);
			float lit = step(1.0 - 0.45 * night, h2(id + own * 2.3));
			em = vec3(1.0, 0.7, 0.36) * lit * pane * 0.9;
			rough = mix(0.9, 0.2, pane);
		}
	} else if (kind < 6.5) {                // roof tiles
		vec2 b = f / vec2(0.34, 0.26);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		vec2 q = fract(b);
		c = roof * tone * (0.75 + 0.5 * h2(floor(b) + own));
		c *= mix(1.0, mix(0.45, 1.12, smoothstep(0.0, 0.35, q.y)) * mix(0.7, 1.0, step(abs(q.x - 0.5), 0.45)), near);
		rough = 0.9;
	} else if (kind < 7.5) {                // bare floors and inner walls
		c = vec3(0.3, 0.28, 0.26) * (0.6 + 0.7 * n2(rest.xz * 1.8 + rest.y));
		rough = 0.95;
	} else if (kind < 8.5) {                // painted boards with shuttered windows
		float board = fract(f.y / 0.17);
		c = wall * tone * mix(1.0, mix(0.62, 1.0, smoothstep(0.0, 0.22, board)), near) * (0.88 + 0.16 * n2(f * 1.4));
		vec2 g = (f + vec2(0.0, -0.05)) / vec2(1.75, 1.6), q = fract(g), id = floor(g);
		float aa = fw * 0.5;
		float shut = box(q, vec2(0.17, 0.4), vec2(0.83, 0.84), aa);
		float trim = box(q, vec2(0.29, 0.38), vec2(0.71, 0.87), aa);
		float pane = box(q, vec2(0.32, 0.42), vec2(0.49, 0.83), aa) + box(q, vec2(0.51, 0.42), vec2(0.68, 0.83), aa);
		c = mix(c, paint * 0.8 * (0.8 + 0.3 * step(0.5, fract(f.y * 11.0))), shut);
		c = mix(c, vec3(0.8, 0.78, 0.74), trim);
		c = mix(c, vec3(0.07, 0.1, 0.13) + 0.16 * n2(f + own), pane);
		em = vec3(1.0, 0.72, 0.4) * step(1.0 - 0.4 * night, h2(id + own)) * pane;
		rough = mix(0.8, 0.2, pane);
	} else if (kind < 9.5) {                // shop windows
		vec2 g = vec2(f.x / 1.3, f.y), q = vec2(fract(g.x), g.y);
		float pane = box(q, vec2(0.05, 0.3), vec2(0.95, 1.12), fw * 0.7);
		float inside = n2(vec2(f.x * 2.3 + own, f.y * 3.0));
		c = mix(vec3(0.05, 0.052, 0.06), mix(vec3(0.05, 0.08, 0.1), vec3(0.32, 0.36, 0.36), inside * 0.6), pane);
		c = mix(c, neon * 0.4, box(vec2(0.5, f.y), vec2(0.0, 1.2), vec2(1.0, 1.4), fw * 0.6));
		em = mix(vec3(1.0, 0.76, 0.46), neon, 0.25) * pane * (0.35 + 0.8 * inside) * mix(0.16, 0.95, night);
		rough = mix(0.6, 0.15, pane); spec = 0.7;
	} else if (kind < 10.5) {
		c = vec3(0.02) + 0.03 * n2(f * 5.0); rough = 0.95;
	} else if (kind > 15.5) {               // inside: plaster, carpet tiles, ceiling tiles, furniture. The room lamps are baked in
		float y = mod(f.y * 1.5 + 0.02, 3.6);
		vec3 lamp = mix(vec3(1.0, 0.92, 0.8), vec3(1.0, 0.85, 0.65), night) * mix(0.68, 0.72, night);
		if (kind < 16.5) {
			vec3 low = mix(paint, vec3(0.25, 0.29, 0.32), 0.72) * 0.9;
			c = mix(low, vec3(0.62, 0.6, 0.56), smoothstep(1.02 - fw, 1.02 + fw, y));
			c = mix(c, accent * 0.55, box(vec2(0.5, y), vec2(0.0, 1.02), vec2(1.0, 1.07), fw) * 0.8);
			c = mix(c, vec3(0.06, 0.065, 0.07), 1.0 - smoothstep(0.13, 0.14 + fw, y));
			c *= 0.88 + 0.16 * n2(f * vec2(1.4, 0.8)) ;
			lamp *= 0.62 + 0.42 * smoothstep(0.0, 2.4, y) - 0.25 * smoothstep(2.7, 3.4, y);
			rough = 0.85;
		} else if (kind < 17.5) {
			vec2 g = f / 0.4, id = floor(g), q = fract(g);
			c = mix(vec3(0.15, 0.17, 0.19), vec3(0.2, 0.215, 0.225), h2(id)) * (0.85 + 0.3 * n2(f * 30.0) * near);
			c *= mix(1.0, 0.7 + 0.3 * box(q, vec2(0.02), vec2(0.98), fw * 3.0), near);
			lamp *= 0.75 + 0.45 * n2(f * 0.45 + own);
			rough = 0.8;
		} else if (kind < 18.5) {
			vec2 q = fract(f / vec2(0.8, 0.4));
			c = vec3(0.5, 0.5, 0.48) * mix(1.0, 0.62 + 0.38 * box(q, vec2(0.02, 0.04), vec2(0.98, 0.96), fw * 2.0), near);
			lamp *= 0.62;
			rough = 0.95;
		} else if (kind < 19.5) { c = vec3(0.1, 0.105, 0.115); rough = 0.5; }
		else if (kind < 21.5) { c = vec3(0.52, 0.52, 0.5) * (0.9 + 0.14 * n2(f * 2.0)); rough = 0.5; }
		else { c = mix(paint, vec3(0.2, 0.22, 0.24), 0.45) * (0.85 + 0.25 * n2(f * 3.0)); rough = 0.75; }
		lamp *= 0.72 + 0.28 * wnor.y + 0.1 * wnor.x;
		em = c * lamp;
	} else if (kind > 14.5) {               // ceiling light panels
		c = vec3(0.9, 0.85, 0.75); em = vec3(1.0, 0.9, 0.74) * mix(0.75, 1.5, night);
	} else if (kind > 13.5) {               // lines of light
		c = vec3(1.0, 0.4, 0.08) * 0.5; em = vec3(1.0, 0.36, 0.05) * 1.25;
	} else if (kind > 12.5) {               // solar tiles
		vec2 g = f / vec2(0.3, 0.3), q = fract(g);
		c = mix(vec3(0.3, 0.36, 0.42), mix(vec3(0.015, 0.07, 0.2), vec3(0.05, 0.22, 0.42), n2(rest.xz * 0.8 + own) * 0.7 + 0.3 * h2(floor(g))), mix(1.0, box(q, vec2(0.05), vec2(0.95), fw * 2.0), near));
		rough = 0.18; spec = 0.8;
	} else if (kind > 11.5) {
		c = accent * 0.5; em = accent * 1.25;
	} else {                                // car and sign paint
		c = paint * (0.9 + 0.15 * n2(f * 3.0));
		if (by_place > 0.5) {
			float k = fract(own * 0.37);
			c = vec3(0.62, 0.64, 0.66);
			if (k < 0.78) c = vec3(0.05, 0.13, 0.32);
			if (k < 0.58) c = vec3(0.4, 0.035, 0.03);
			if (k < 0.4) c = vec3(0.03, 0.035, 0.045);
			if (k < 0.2) c = vec3(0.5, 0.52, 0.55);
		}
		rough = 0.28; metal = 0.25; spec = 0.7;
	}
	// roughness detail: stains, rain streaks and rubbed edges break up every flat face
	float stain = n2(f * vec2(0.9, 0.35) + own) * 0.6 + n2(f * vec2(3.7, 1.1) + own * 2.0) * 0.4;
	float streak = smoothstep(0.55, 0.85, n2(vec2(f.x * 5.0 + own, f.y * 0.22))) * step(abs(wnor.y), 0.5);
	if (kind < 1.5 || (kind > 4.5 && kind < 8.5)) {
		c *= 0.8 + 0.34 * stain;
		c = mix(c, c * vec3(0.62, 0.59, 0.55), streak * 0.42 * near);
		rough = clamp(rough + 0.3 * stain, 0.0, 1.0);
	}
	// a bump from the panel joints, close up only
	if (near > 0.25 && kind > 0.5 && kind < 1.5) {
		vec2 g = f / vec2(1.3, 1.9);
		g.x += 0.37 * hash_row(floor(g.y) + own);
		vec2 q = min(fract(g), 1.0 - fract(g));
		float edge = smoothstep(0.0, 0.03, min(q.x, q.y));
		c *= mix(1.0, 0.8 + 0.2 * smoothstep(0.0, 0.09, min(q.x, q.y)), near);
		rough += (1.0 - edge) * 0.2;
	}
	// sky in the glass and on polished paint
	vec3 look = normalize(wpos - CAMERA_POSITION_WORLD);
	float shine = 0.0;
	if (kind > 2.5 && kind < 3.5) shine = 0.8;
	else if (kind > 8.5 && kind < 9.5) shine = 0.35;
	else if (kind > 12.5 && kind < 13.5) shine = 0.6;
	else if (kind > 10.5 && kind < 11.5) shine = 0.3;
	if (shine > 0.0) {
		vec3 wn = normalize(wnor + vec3(n2(f * 1.3 + own) - 0.5, 0.0, n2(f * 1.1 + own + 9.0) - 0.5) * 0.05);
		float fr = 0.14 + 0.86 * pow(1.0 - clamp(dot(-look, wn), 0.0, 1.0), 3.0);
		vec3 m = mirror(reflect(look, wn));
		m *= mix(0.8, 1.15, n2(reflect(look, wn).xz * 3.0));
		c = mix(c, c * 0.45, shine);
		em += m * fr * shine * (1.0 - smoothstep(0.25, 0.6, max(em.r, em.b)));
	}
	// baked-style ambient occlusion: dark where it meets the street, under every ledge, and up in the overhangs
	float ao = mix(0.42, 1.0, smoothstep(-0.05, 0.95, rest.y * step(-0.01, rest.y) + (1.0 - step(-0.01, rest.y)) * 2.0));
	ao *= mix(1.0, 0.5, smoothstep(0.15, 0.85, -wnor.y));
	if (kind > 14.5) ao = 1.0;
	c *= ao;
	// dirt rising from the street, soot where it has been hit
	float dirt = smoothstep(0.9, 0.0, rest.y + 0.5 * n2(rest.xz * 2.0 + rest.y)) * step(-0.01, rest.y);
	c *= 1.0 - dirt * 0.2 * step(kind, 14.5);
	float burnt = soot * smoothstep(0.35, 0.75, n2(rest.xy * 0.55 + rest.z * 0.5) * 0.65 + n2(rest.xz * 1.7 + rest.y * 1.3) * 0.35 + soot * 0.3);
	c = mix(c, vec3(0.022, 0.02, 0.02), burnt * 0.9);
	em *= 1.0 - burnt;
	ALBEDO = c;
	EMISSION = em * (1.0 - soot * 0.6);
	ROUGHNESS = mix(rough, 0.95, burnt);
	METALLIC = metal * (1.0 - burnt);
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
}
