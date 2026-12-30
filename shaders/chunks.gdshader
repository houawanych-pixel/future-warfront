shader_type spatial;
// Flying lumps of earth, armour and concrete. Thrown once; the arc, the tumble and lying still come from the age.
render_mode world_vertex_coords, diffuse_lambert, specular_disabled;
uniform float now = 0.0;
varying flat vec3 tone;
mat3 turn(vec3 r) {
	float a = length(r) + 0.0001; vec3 u = r / a; float c = cos(a), s = sin(a), t = 1.0 - c;
	return mat3(vec3(t*u.x*u.x+c, t*u.x*u.y+s*u.z, t*u.x*u.z-s*u.y), vec3(t*u.x*u.y-s*u.z, t*u.y*u.y+c, t*u.y*u.z+s*u.x), vec3(t*u.x*u.z+s*u.y, t*u.y*u.z-s*u.x, t*u.z*u.z+c));
}
varying vec3 mine;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz, v = MODEL_MATRIX[0].xyz, s = MODEL_MATRIX[1].xyz, r = MODEL_MATRIX[2].xyz;
	// the mesh keeps its own corners in UV and UV2, because VERTEX has already been moved by the packed numbers
	vec3 o = vec3(UV, UV2.x);
	float age = now - s.y, t = min(age, s.z);
	float gone = smoothstep(INSTANCE_CUSTOM.x - 0.6, INSTANCE_CUSTOM.x, age);
	mat3 m = turn(r * t);
	if (age < 0.0 || gone >= 1.0) VERTEX = vec3(0.0, -999.0, 0.0);
	else VERTEX = p + v * t + vec3(0.0, -4.9 * t * t, 0.0) + m * (o * s.x * vec3(1.0, 0.8, 1.1)) * (1.0 - gone);
	mine = VERTEX;
	tone = COLOR.rgb;
	NORMAL = normalize(m * o);
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(cross(dFdy(mine), dFdx(mine))), 0.0)).xyz);
	ALBEDO = tone;
	ROUGHNESS = 1.0;
}
