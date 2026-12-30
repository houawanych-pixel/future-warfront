shader_type spatial;
// Desert rock: layered bands, darker in the cracks, sand gathered on the ledges.
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 lowc : source_color = vec3(0.42, 0.2, 0.12);
uniform vec3 highc : source_color = vec3(0.72, 0.42, 0.25);
uniform float haze = 0.0;
varying vec3 wp; varying vec3 wn;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 w = pow(abs(wn), vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 t = texture(dirt, wp.zy * 0.13).rgb * w.x + texture(dirt, wp.xz * 0.13).rgb * w.y + texture(dirt, wp.xy * 0.13).rgb * w.z;
	float g = dot(t, vec3(0.33));
	float y = wp.y * 0.55 + n2(wp.xz * 0.09) * 2.2 + n2(wp.xz * 0.6) * 0.25;
	float band = n2(vec2(y * 1.3, 4.0)) * 0.6 + n2(vec2(y * 4.1, 9.0)) * 0.4;
	vec3 c = mix(lowc, highc, band) * (0.55 + g * 1.2);
	float crack = smoothstep(0.35, 0.62, n2(vec2((wp.x + wp.z) * 0.9, wp.y * 0.12)));
	c *= mix(0.72, 1.0, max(crack, w.y));
	c = mix(c, vec3(0.62, 0.43, 0.27) * (0.7 + g * 0.8), smoothstep(0.6, 0.9, wn.y) * 0.85);
	c *= 0.7 + 0.3 * smoothstep(0.0, 3.0, wp.y);
	ALBEDO = mix(c, vec3(0.62, 0.55, 0.5), haze);
	ROUGHNESS = 0.95; SPECULAR = 0.2;
}
