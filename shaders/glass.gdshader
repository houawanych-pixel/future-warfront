shader_type spatial;
// Window glass: mostly the sky in it, a little of the room behind it.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
global uniform vec4 sky_top_g : source_color;
global uniform vec4 sky_low_g : source_color;
global uniform vec3 sun_at_g;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 n = dot(look, wn) > 0.0 ? -wn : wn;
	vec3 r = reflect(look, n);
	vec3 sky = mix(sky_low_g.rgb, sky_top_g.rgb, pow(clamp(r.y * 1.25, 0.0, 1.0), 0.55));
	sky = mix(sky, vec3(0.1) + sky_low_g.rgb * 0.2, smoothstep(0.05, -0.1, r.y));
	float f = 0.12 + 0.88 * pow(1.0 - abs(dot(look, n)), 3.5);
	ALBEDO = sky * 0.9 + vec3(1.0, 0.9, 0.7) * pow(max(dot(r, sun_at_g), 0.0), 200.0);
	ALPHA = clamp(f * 0.85 + 0.1, 0.0, 0.92);
}
