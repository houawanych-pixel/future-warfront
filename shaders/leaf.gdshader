shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pic : source_color, filter_linear_mipmap;
uniform vec3 low : source_color = vec3(0.05, 0.12, 0.03);
uniform vec3 high : source_color = vec3(0.35, 0.5, 0.12);
uniform float vary = 0.2;
uniform float snow = 0.0;
uniform float sway = 0.05;
varying vec3 wn;
varying float own;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	own = fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 43758.5);
	float t = TIME * (1.1 + own * 0.5) + o.x * 0.4;
	VERTEX.xz += vec2(sin(t + COLOR.g * 6.0), cos(t * 0.8 + COLOR.g * 9.0)) * sway * smoothstep(0.0, 5.0, VERTEX.y);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(pic, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	float l = dot(t.rgb, vec3(0.4, 0.5, 0.1));
	vec3 c = mix(low, high, clamp(COLOR.r * 0.85 + (COLOR.g - 0.5) * 0.3, 0.0, 1.0)) * (0.62 + l * 0.72);
	c *= 1.0 + (own - 0.5) * vary * 2.0;
	c.r *= 1.0 + (own - 0.5) * vary;
	float s = snow * smoothstep(0.12, 0.6, wn.y + (COLOR.g - 0.5) * 0.5);
	ALBEDO = mix(c, vec3(0.74, 0.8, 0.88), s);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = c * 0.45;
}
