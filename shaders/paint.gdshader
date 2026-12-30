shader_type spatial;
// Repaints a trooper: bright parts of his own texture become armour plate, dark parts the undersuit.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap;
uniform vec3 plate : source_color;
uniform vec3 under : source_color;
uniform vec3 trim : source_color;
uniform float lo = 0.01;
uniform float hi = 0.03;
uniform float bright = 0.08;
varying vec3 mp;

void vertex() { mp = VERTEX; }

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float k = smoothstep(lo, hi, l);
	// helmet, chest, shoulders and shins carry the plate colour; belly and thighs stay dark
	float h = clamp(mp.y / 1.8, 0.0, 1.0);
	float zone = max(smoothstep(0.62, 0.68, h), smoothstep(0.3, 0.24, h) * smoothstep(0.05, 0.09, h));
	k *= mix(0.22, 1.0, zone);
	vec3 col = mix(under, plate, k);
	float band = smoothstep(0.835, 0.845, h) * (1.0 - smoothstep(0.862, 0.872, h));
	col = mix(col, trim, band * 0.9);
	float detail = clamp(pow(l / bright, 0.55), 0.32, 1.0);
	ALBEDO = col * detail;
	ROUGHNESS = 0.5;
	METALLIC = 0.1;
	NORMAL_MAP = texture(nrm, UV).rgb;
}
