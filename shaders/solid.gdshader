shader_type spatial;
// Bark, sandstone and cactus skin: a picture or bands of colour, shaded by what the shape itself remembers.
uniform sampler2D pic : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 deep : source_color = vec3(0.3);
uniform float bands = 0.0;
uniform float snow = 0.0;
varying vec3 wp;
varying vec3 wn;
float hash(float p) { return fract(sin(p * 127.1) * 43758.5453); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 c = tint;
	if (bands > 0.5) {
		float y = wp.y * 2.1 + sin(wp.x * 0.7) * 0.25 + sin(wp.z * 0.9) * 0.2;
		float b = mix(hash(floor(y)), hash(floor(y) + 1.0), smoothstep(0.78, 1.0, fract(y)));
		c *= 0.84 + 0.3 * b;
		c = mix(c, c * vec3(1.12, 0.84, 0.7), step(0.72, hash(floor(y) + 7.0)) * 0.4);
		c *= 0.8 + 0.4 * texture(pic, vec2((wp.x + wp.z) * 0.24, wp.y * 0.3)).r;
	} else {
		c *= texture(pic, UV * vec2(1.0, 2.0)).rgb;
	}
	c = mix(deep * c, c, COLOR.r);
	ALBEDO = mix(c, vec3(0.74, 0.8, 0.88), snow * smoothstep(0.45, 0.75, wn.y));
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
