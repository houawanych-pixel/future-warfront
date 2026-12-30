shader_type sky;
// A whole day over the battlefield: sun, moon, stars, drifting cloud and the smoke haze on the horizon.
uniform vec3 top : source_color;
uniform vec3 low : source_color;
uniform vec3 glow : source_color;
uniform vec3 sun_dir;
uniform float night = 0.0;
uniform float drift = 0.0;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return n2(p) * 0.5 + n2(p * 2.1 + 3.0) * 0.27 + n2(p * 4.4 + 7.0) * 0.15 + n2(p * 9.1) * 0.08; }
void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(low, top, pow(clamp(y * 1.25, 0.0, 1.0), 0.55));
	float s = max(dot(d, sun_dir), 0.0);
	c += glow * (pow(s, 6.0) * 0.4 + pow(s, 60.0) * 0.5) * (1.0 - y * 0.4);
	c += vec3(1.0, 0.93, 0.8) * smoothstep(0.9993, 0.9997, s) * 3.0;
	float m = max(dot(d, -sun_dir), 0.0);
	vec3 moon = vec3(0.75, 0.82, 0.95) * smoothstep(0.99925, 0.9995, m) * (0.75 + 0.25 * n2(d.xy * 90.0)) + vec3(0.12, 0.16, 0.26) * pow(m, 90.0);
	vec2 q = d.xz / (abs(d.y) + 0.35);
	vec2 sc = d.xz / (abs(d.y) + 1.0) * 130.0;
	float star = step(0.9965, h2(floor(sc))) * smoothstep(0.45, 0.1, length(fract(sc) - 0.5)) * h2(floor(sc) + 5.0);
	c += (moon + star * vec3(0.85, 0.92, 1.0)) * night * smoothstep(0.02, 0.25, d.y);
	if (d.y > 0.0) {
		float f = fbm(q * 1.5 + vec2(drift, drift * 0.4));
		float f2 = fbm(q * 1.5 + vec2(drift, drift * 0.4) + sun_dir.xz * 0.16);
		float a = smoothstep(0.47, 0.78, f) * smoothstep(0.0, 0.2, d.y);
		vec3 lit = mix(low * 0.75 + top * 0.25, vec3(1.0) * dot(low, vec3(0.4)) + glow * 0.55 + low * 0.35, clamp(0.55 + (f - f2) * 3.2, 0.0, 1.0));
		c = mix(c, lit, a * 0.82);
	}
	c = mix(c, low, smoothstep(0.06, 0.0, d.y));
	COLOR = c;
}
