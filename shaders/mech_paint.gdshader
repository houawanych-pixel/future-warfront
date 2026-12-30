shader_type spatial;
// Imperium colours over a mech's own texture: dark steel, with its bright plates turned blood red.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 accent : source_color = vec3(0.55, 0.05, 0.04);
uniform vec3 steel : source_color = vec3(0.3, 0.28, 0.31);
uniform float lo = 0.12;
uniform float hi = 0.3;
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float k = smoothstep(lo, hi, l);
	ALBEDO = mix(steel * (0.35 + l * 2.6), accent * (0.55 + l * 0.9), k);
	float warm = smoothstep(0.12, 0.3, c.r - c.b);
	ALBEDO = mix(ALBEDO, c * 1.1, warm * 0.7);
	ROUGHNESS = 0.45;
	METALLIC = 0.3;
}
