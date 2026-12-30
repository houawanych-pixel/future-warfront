shader_type spatial;
render_mode cull_disabled;
uniform vec3 main : source_color = vec3(0.6);
uniform vec3 trim : source_color = vec3(0.2);
uniform float up = 1.0;
void vertex() {
	float k = UV.x;
	VERTEX.z += sin(TIME * 5.0 - k * 6.0) * 0.28 * k;
	VERTEX.y += sin(TIME * 3.1 - k * 4.0) * 0.1 * k;
}
void fragment() {
	vec2 u = UV;
	vec3 c = main;
	c = mix(c, trim, step(0.86, u.y) + step(u.y, 0.14));
	float chev = abs(u.y - 0.5) * 0.9 + u.x;
	c = mix(c, trim, step(0.52, chev) * step(chev, 0.62) + step(0.7, chev) * step(chev, 0.76));
	ALBEDO = c;
	EMISSION = c * 0.35;
	ROUGHNESS = 0.9;
}
