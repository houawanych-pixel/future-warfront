class_name Tools
extends Node3D
# What the suit adds to your eyes: a flashlight, a laser pointer on the gun, and night vision.
var me: Node
var light := false
var laser := false
var night := false
var _lamp := SpotLight3D.new()
var _line := MeshInstance3D.new()
var _dot := MeshInstance3D.new()

func _ready() -> void:
	top_level = true
	_lamp.light_color = Color(0.93, 0.97, 1.0)
	_lamp.light_energy = 28.0
	_lamp.spot_range = 60.0
	_lamp.spot_angle = 25.0
	_lamp.spot_angle_attenuation = 0.7
	_lamp.spot_attenuation = 0.45
	_lamp.shadow_enabled = false
	_lamp.visible = false
	add_child(_lamp)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/laser.gdshader")
	var g := Geo.new()
	var o := PackedVector2Array()
	for i in 4: o.append(Vector2(cos(i * TAU / 4), sin(i * TAU / 4)) * 0.006)
	_line.mesh = g.pull(o, [0], 1.0, Transform3D(), -1).done()
	_line.material_override = m
	var d := ShaderMaterial.new()
	d.shader = m.shader
	d.set_shader_parameter("dot", 1.0)
	var q := QuadMesh.new()
	_dot.mesh = q
	_dot.material_override = d
	for n in [_line, _dot]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		add_child(n)

func toggle(what: String) -> void:
	set(what, not get(what))
	me.game.fx.sound("GMS_SFX_ui_select", me.global_position, -8.0, 1.6 if get(what) else 1.1)
	if what == "night":
		me.game.day.goggles = night
		me.game.day._graded = -9.0
		me.game.day.apply()

func _process(_dt: float) -> void:
	var c: Camera3D = me.cam
	var f := -c.global_transform.basis.z
	_lamp.visible = light and me.up
	if light:
		_lamp.global_transform = Transform3D(c.global_transform.basis, c.global_position + f * 0.3) if me.ride == null else Transform3D(c.global_transform.basis, me.ride.chest() + f * 3.0)
	var on: bool = laser and me.up and me.ride == null and me.weapon < 4 and me.reload <= 0.0
	_line.visible = on and not me.glass()
	_dot.visible = on
	if not on: return
	var h: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c.global_position, c.global_position + f * 220.0, 1 | 8 | 16, [me.get_rid()]))
	var to: Vector3 = h.position if not h.is_empty() else c.global_position + f * 220.0
	if me.on_target:
		for u in me.game.units:
			if u.up and u.team != me.team:
				var d: float = u.struck(c.global_position, f, c.global_position.distance_to(to), 0.12)
				if d > 0.0: to = c.global_position + f * d
	var from: Vector3 = me.gun.global_transform * Vector3(0.035, -0.03, -0.36)
	var l := from.distance_to(to)
	if l < 0.2: return
	_line.global_transform = Transform3D(Basis.looking_at((to - from) / l, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT) * Basis.from_scale(Vector3(1.0, 1.0, l)), (from + to) * 0.5)
	_dot.global_transform = Transform3D(c.global_transform.basis * Basis.from_scale(Vector3.ONE * clampf(l * 0.011, 0.05, 1.2)), to - f * 0.06)
