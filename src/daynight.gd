class_name DayNight
extends Node3D
# One full day in eight minutes, round and round. hour runs 0 to 24.
const DAY := 480.0
# hour: sky top, horizon, glow, light colour, light strength, ambient colour, ambient strength
const KEYS := [
	[0.0, Color(0.012, 0.02, 0.05), Color(0.045, 0.065, 0.115), Color(0, 0, 0), Color(0.55, 0.68, 1.0), 0.34, Color(0.36, 0.44, 0.66), 1.15],
	[5.0, Color(0.03, 0.05, 0.12), Color(0.16, 0.14, 0.2), Color(0.2, 0.08, 0.05), Color(0.55, 0.65, 1.0), 0.2, Color(0.36, 0.42, 0.62), 0.45],
	[6.4, Color(0.13, 0.22, 0.42), Color(0.78, 0.42, 0.25), Color(1.0, 0.45, 0.16), Color(1.0, 0.6, 0.35), 0.75, Color(0.56, 0.54, 0.66), 0.5],
	[8.5, Color(0.15, 0.33, 0.62), Color(0.62, 0.66, 0.68), Color(0.8, 0.6, 0.35), Color(1.0, 0.88, 0.72), 1.25, Color(0.62, 0.7, 0.84), 0.55],
	[13.0, Color(0.14, 0.34, 0.66), Color(0.58, 0.68, 0.76), Color(0.5, 0.45, 0.35), Color(1.0, 0.96, 0.89), 1.4, Color(0.64, 0.73, 0.88), 0.58],
	[17.0, Color(0.17, 0.3, 0.55), Color(0.74, 0.6, 0.46), Color(0.95, 0.6, 0.25), Color(1.0, 0.82, 0.58), 1.25, Color(0.64, 0.66, 0.76), 0.54],
	[19.0, Color(0.12, 0.14, 0.32), Color(0.8, 0.33, 0.16), Color(1.0, 0.35, 0.1), Color(1.0, 0.5, 0.26), 0.7, Color(0.52, 0.45, 0.58), 0.48],
	[20.4, Color(0.03, 0.045, 0.12), Color(0.2, 0.13, 0.19), Color(0.22, 0.07, 0.06), Color(0.55, 0.62, 0.95), 0.16, Color(0.4, 0.44, 0.62), 0.85],
	[24.0, Color(0.012, 0.02, 0.05), Color(0.045, 0.065, 0.115), Color(0, 0, 0), Color(0.55, 0.68, 1.0), 0.34, Color(0.36, 0.44, 0.66), 1.15]]
var hour := 9.0
var night := 0.0
var speed := 1.0
var sun := DirectionalLight3D.new()
var env := Environment.new()
var smat := ShaderMaterial.new()
var skins: Array = []          # every material with a "night" setting
var vfx_mat: ShaderMaterial
var _t := 0.0
var _said := -1.0
var _grade := GradientTexture1D.new()
var _graded := -9.0
# colour grade by hour: [hour, shadows, middle, highlights, contrast, saturation]
const LOOK := [
	[0.0, Color(0.025, 0.035, 0.06), Color(0.51, 0.54, 0.6), Color(1.0, 1.0, 1.0), 1.02, 0.78],
	[5.0, Color(0.015, 0.015, 0.05), Color(0.47, 0.49, 0.57), Color(1.0, 0.97, 0.95), 1.06, 0.88],
	[6.6, Color(0.02, 0.03, 0.065), Color(0.53, 0.49, 0.48), Color(1.0, 0.95, 0.84), 1.08, 1.06],
	[9.5, Color(0.012, 0.02, 0.032), Color(0.5, 0.5, 0.495), Color(1.0, 0.985, 0.95), 1.1, 0.94],
	[13.0, Color(0.018, 0.022, 0.026), Color(0.505, 0.5, 0.485), Color(1.0, 0.985, 0.94), 1.08, 0.86],
	[17.0, Color(0.01, 0.028, 0.045), Color(0.53, 0.5, 0.465), Color(1.0, 0.965, 0.9), 1.12, 1.0],
	[18.8, Color(0.0, 0.035, 0.06), Color(0.54, 0.485, 0.45), Color(1.0, 0.94, 0.86), 1.14, 1.04],
	[20.5, Color(0.02, 0.028, 0.06), Color(0.5, 0.52, 0.58), Color(1.0, 0.98, 1.0), 1.04, 0.86],
	[24.0, Color(0.025, 0.035, 0.06), Color(0.51, 0.54, 0.6), Color(1.0, 1.0, 1.0), 1.02, 0.78]]

func _ready() -> void:
	add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if OS.has_feature("web") else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 95.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	smat.shader = preload("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = smat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	env.fog_enabled = true
	env.fog_density = 0.0026
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	env.adjustment_enabled = true
	_grade.width = 128
	env.adjustment_color_correction = _grade
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.92
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_sun_scatter = 0.18
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	apply()

func _process(dt: float) -> void:
	hour = fposmod(hour + dt * speed * 24.0 / DAY, 24.0)
	_t += dt
	if _t > 0.1:
		_t = 0.0
		apply()

func clock() -> String:
	return "%02d:%02d" % [int(hour), int(fposmod(hour, 1.0) * 60.0)]

func apply() -> void:
	var i := 0
	while hour > KEYS[i + 1][0]: i += 1
	var a: Array = KEYS[i]; var b: Array = KEYS[i + 1]
	var k := smoothstep(0.0, 1.0, (hour - a[0]) / (b[0] - a[0]))
	var ang := (hour - 6.0) / 24.0 * TAU          # up at six, down at seven
	ang = (hour - 5.7) / 14.0 * PI if hour > 5.7 and hour < 19.7 else PI + fposmod(hour - 19.7, 24.0) / 10.0 * PI
	var dir := Vector3(cos(ang), sin(ang) * 0.86, 0.42).normalized()
	var day := dir.y > 0.0
	var from := dir if day else Vector3(-dir.x, -dir.y, -dir.z)
	from.y = maxf(from.y, 0.16)
	sun.look_at_from_position(from.normalized() * 10.0, Vector3.ZERO)
	sun.light_color = (a[4] as Color).lerp(b[4], k)
	sun.light_energy = lerpf(a[5], b[5], k) * smoothstep(0.0, 0.09, absf(dir.y))
	var hz: Color = (a[2] as Color).lerp(b[2], k)
	smat.set_shader_parameter("top", (a[1] as Color).lerp(b[1], k))
	smat.set_shader_parameter("low", hz)
	smat.set_shader_parameter("glow", (a[3] as Color).lerp(b[3], k))
	smat.set_shader_parameter("sun_dir", dir)
	smat.set_shader_parameter("drift", Time.get_ticks_msec() * 0.000006)
	env.ambient_light_color = (a[6] as Color).lerp(b[6], k)
	env.ambient_light_energy = lerpf(a[7], b[7], k) * 1.5       # shade stays readable: people standing in it have to be seen
	env.fog_light_color = hz
	if goggles: env.ambient_light_energy *= lerpf(1.0, 2.1, 1.0 - smoothstep(-0.05, 0.16, dir.y)); env.ambient_light_color = Color(1, 1, 1).lerp(env.ambient_light_color, 0.4)
	night = 1.0 - smoothstep(-0.05, 0.16, dir.y)
	smat.set_shader_parameter("night", night)
	if absf(night - _said) > 0.01:
		_said = night
		for m in skins: m.set_shader_parameter("night", night)
	if absf(hour - _graded) > 0.08:
		_graded = hour
		_look()
		RenderingServer.global_shader_parameter_set("sky_top_g", (a[1] as Color).lerp(b[1], k))
		RenderingServer.global_shader_parameter_set("sky_low_g", hz)
		RenderingServer.global_shader_parameter_set("sky_glow_g", (a[3] as Color).lerp(b[3], k))
		RenderingServer.global_shader_parameter_set("sun_at_g", dir)
	if vfx_mat != null:
		vfx_mat.set_shader_parameter("sun", sun.light_color * clampf(sun.light_energy * 0.85, 0.14, 1.0))
		vfx_mat.set_shader_parameter("sky", env.ambient_light_color * clampf(env.ambient_light_energy * 1.1, 0.12, 0.7))

var goggles := false
func _look() -> void:
	var i := 0
	while hour > LOOK[i + 1][0]: i += 1
	var a: Array = LOOK[i]; var b: Array = LOOK[i + 1]
	var k: float = (hour - a[0]) / (b[0] - a[0])
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([(a[1] as Color).lerp(b[1], k), (a[2] as Color).lerp(b[2], k), (a[3] as Color).lerp(b[3], k)])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	if goggles:          # night vision: everything in one bright green
		g.colors = PackedColorArray([Color(0.0, 0.045, 0.012), Color(0.16, 0.72, 0.26), Color(0.78, 1.0, 0.8)])
	_grade.gradient = g
	env.adjustment_contrast = lerpf(a[4], b[4], k)
	env.adjustment_saturation = lerpf(a[5], b[5], k) if not goggles else 0.0
	env.adjustment_brightness = 1.0 if not goggles else lerpf(0.8, 1.12, night)
	if goggles: env.adjustment_contrast = 1.0

func watch(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("night", night)
	skins.append(m)
	return m
