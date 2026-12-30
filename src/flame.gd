class_name Flame
extends Node3D
# A thruster: a machined bell that swivels, with a live flame in it. The flame burns along +z.
static var _tube: ArrayMesh
static var _bell: ArrayMesh
var r := 0.5
var reach := 5.0
var _out: ShaderMaterial
var _in: ShaderMaterial
var _a := MeshInstance3D.new()
var _b := MeshInstance3D.new()
var _glow := MeshInstance3D.new()
var _gm := StandardMaterial3D.new()

# spin an outline (radius, z) round the z axis; uv.x carries the surface kind for the city shader, or the angle for the flame
static func lathe(o: PackedVector2Array, kinds: Array, sides := 22) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in o.size() - 1:
		var p := o[i]; var q := o[i + 1]
		var e := (q - p).normalized()
		for j in sides:
			var pts := []
			for c in [[p, j], [q, j], [q, j + 1], [p, j + 1]]:
				var a: float = c[1] * TAU / sides
				var u := Vector2(cos(a), sin(a))
				var nn := Vector3(u.x * e.y, u.y * e.y, -e.x)
				var uv := Vector2(float(c[1]) / sides, float(i + (1 if c[0] == q else 0)) / (o.size() - 1)) if kinds.is_empty() else Vector2(kinds[i % kinds.size()] * 100.0 + c[1] * 0.2, c[0].y)
				pts.append([Vector3(u.x * c[0].x, u.y * c[0].x, c[0].y), nn, uv])
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_normal(pts[t][1]); st.set_uv(pts[t][2]); st.add_vertex(pts[t][0])
	return st.commit()

static func make(g: Node, team: int, radius: float, length: float, bell := true) -> Flame:
	var f := Flame.new()
	f.r = radius; f.reach = length
	if _tube == null:
		var o := PackedVector2Array()
		for i in 15:
			var t := i / 14.0
			o.append(Vector2(0.86 + 0.24 * sin(minf(t * 3.2, 1.0) * PI) - 0.62 * t * t, t))
		_tube = lathe(o, [], 18)
		# throat, lip and outer skin of the bell, with a cooling ring and a lit inner wall
		_bell = lathe(PackedVector2Array([Vector2(0.05, -0.35), Vector2(0.62, -0.3), Vector2(0.72, 0.0), Vector2(0.94, 0.42), Vector2(1.0, 0.62), Vector2(1.07, 0.64), Vector2(1.1, 0.58), Vector2(1.06, 0.4), Vector2(1.12, 0.36), Vector2(1.12, 0.22), Vector2(1.02, 0.16), Vector2(0.98, -0.2), Vector2(0.9, -0.42), Vector2(0.05, -0.46)]), [12, 0, 10, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0], 26)
	if bell:
		var m := MeshInstance3D.new()
		m.mesh = _bell
		m.material_override = g.team_skin(team)
		m.scale = Vector3.ONE * radius
		m.visibility_range_end = 200.0
		f.add_child(m)
	var tint: Color = (g.colors[team][1] as Color).lerp(Color(0.2, 0.55, 1.0), 0.5)
	for k in 2:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/flame_body.gdshader") if k == 0 else preload("res://shaders/flame.gdshader")
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("core", float(k))
		var m: MeshInstance3D = [f._a, f._b][k]
		m.mesh = _tube
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position.z = radius * 0.1
		f.add_child(m)
	f._out = f._a.material_override; f._in = f._b.material_override
	var q := QuadMesh.new()
	q.size = Vector2.ONE * radius * 5.0
	f._gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f._gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	f._gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f._gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	f._gm.billboard_keep_scale = true
	f._gm.albedo_texture = _soft()
	f._gm.albedo_color = Color(tint, 0.0)
	f._glow.mesh = q
	f._glow.material_override = f._gm
	f._glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f._glow.position.z = radius * 0.9
	f.add_child(f._glow)
	f.burn(0.0)
	return f

static var _dot: GradientTexture2D
static func _soft() -> GradientTexture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5); _dot.fill_to = Vector2(1.0, 0.5)
		_dot.width = 64; _dot.height = 64
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		_dot.gradient = g
	return _dot

func burn(k: float) -> void:        # 0 is out, 1 is everything it has
	var on := k > 0.015
	_a.visible = on; _b.visible = on; _glow.visible = on
	if not on: return
	_a.scale = Vector3(r * (0.95 + 0.15 * k), r * (0.95 + 0.15 * k), reach * (0.18 + 0.82 * k))
	_b.scale = Vector3(r * 0.58, r * 0.58, reach * (0.12 + 0.55 * k))
	_out.set_shader_parameter("power", 0.35 + 0.75 * k)
	_in.set_shader_parameter("power", 0.4 + 0.8 * k)
	_gm.albedo_color.a = 0.12 + 0.3 * k
	_glow.scale = Vector3.ONE * (0.6 + 0.6 * k) * randf_range(0.94, 1.06)
