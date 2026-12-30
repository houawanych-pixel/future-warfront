shader_type spatial;
// Keeps a model's own painted detail and turns its armour to the side's colour: coloured trim takes the colour fully,
// light plates take a wash of it, dark cloth and metal stay as they are. A soft edge light lifts it off the background.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 main : source_color = vec3(0.12, 0.34, 0.72);
uniform vec3 glow : source_color = vec3(0.45, 0.85, 1.0);
uniform float wash = 0.5;
uniform float edge = 0.55;
uniform float lift = 1.35;
uniform float deep = 1.55;
uniform float lamps = 0.0;     // how much the model's own blue lights shine
uniform float soot = 0.0;
uniform float camo = 0.0;      // machines: angular two-tone field paint instead of one flat colour
uniform float grain = 0.55;
varying vec3 mp;
void vertex() { mp = VERTEX; }
vec3 h3(vec3 p) { p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6))); return fract(sin(p) * 43758.5453); }
float cells(vec3 p) {          // straight-edged splinters
	vec3 i = floor(p), f = fract(p); float best = 9.0, id = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = vec3(float(x), float(y), float(z)); vec3 o = h3(i + g); vec3 r = abs(g + o - f);
		float d = r.x + r.y + r.z * 0.6; if (d < best) { best = d; id = o.x; } }
	return id;
}
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float hi = max(c.r, max(c.g, c.b));
	float sat = (hi - min(c.r, min(c.g, c.b))) / max(hi, 0.001);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float trim = smoothstep(0.5, 0.75, sat) * smoothstep(0.03, 0.1, hi);
	float plate = smoothstep(0.09, 0.34, l) * (1.0 - trim);
	vec3 col = c * lift + 0.012;
	vec3 tone = main / max(max(main.r, max(main.g, main.b)), 0.2);
	float w = wash;
	if (camo > 0.5) w = cells(mp * grain * vec3(1.0, 1.0, 0.6)) > 0.45 ? wash : 0.1;
	col = mix(col, tone * l * deep + 0.02, plate * w);
	col = mix(col, main * (0.45 + hi * 1.5), trim);
	ALBEDO = mix(col, vec3(0.02), soot);
	float blue = smoothstep(0.25, 0.6, c.b - c.r) * lamps;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	EMISSION = (glow * f * edge * 0.5 + c * blue * 2.2) * (1.0 - soot);
	ROUGHNESS = 0.55;
	METALLIC = 0.08;
}
