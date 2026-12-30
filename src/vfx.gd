class_name Vfx
extends Node3D

enum {FIRE, PUFF, DIRT, GLOW, BOLT, SPARK, SCORCH, RING, TRAIL}

static var earth: = Color(1.17, 0.96, 0.8)
static var earth_k: = 1.0

var now: = 0.0
var _mat: ShaderMaterial
var _chunk_mat: ShaderMaterial
var _smoke: MultiMesh
var _light: MultiMesh
var _ground: MultiMesh
var _chunks: MultiMesh
var _n: = {}

func _init() -> void:
    name = "Vfx"

func setup(quality: = 1.0) -> void:
    _mat = ShaderMaterial.new()
    _mat.shader = preload("res://shaders/vfx.gdshader")
    for k in ["fire", "puff", "dirt"]:
        _mat.set_shader_parameter(k + "_tex", load("res://assets/vfx/%s.png" % k))
    _ground = _batch(140, _mat, -1)
    _smoke = _batch(int(900 * quality), _mat, 1)
    _light = _batch(int(800 * quality), _mat, 2)
    _chunk_mat = ShaderMaterial.new()
    _chunk_mat.shader = preload("res://shaders/chunks.gdshader")
    _chunks = _batch(int(700 * quality), _chunk_mat, 0, _lump())

func _batch(count: int, mat: Material, order: int, mesh: Mesh = null) -> MultiMesh:
    var mm: = MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    mm.use_custom_data = true
    if mesh == null:
        mesh = QuadMesh.new()
    mm.mesh = mesh
    mm.instance_count = count
    var none: = Transform3D(Basis(Vector3.ZERO, Vector3(0, 0, -100), Vector3.ZERO), Vector3.ZERO)
    for i in count:
        mm.set_instance_transform(i, none)
    mm.custom_aabb = AABB(Vector3(-260, -5, -330), Vector3(520, 160, 660))
    var m: = MultiMeshInstance3D.new()
    m.multimesh = mm
    m.material_override = mat
    mat.render_priority = 0
    m.sorting_offset = order * 40.0
    m.sorting_use_aabb_center = false
    m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(m)
    _n[mm] = 0
    return mm

func _lump() -> ArrayMesh:
    var pts: = [
        Vector3(-0.5, -0.32, -0.38), Vector3(0.46, -0.4, -0.3), Vector3(0.38, -0.3, 0.44), Vector3(-0.42, -0.36, 0.3),
        Vector3(-0.3, 0.34, -0.26), Vector3(0.22, 0.2, -0.36), Vector3(0.3, 0.42, 0.18), Vector3(-0.2, 0.16, 0.36),
    ]
    var st: = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for t in [[0, 1, 2], [0, 2, 3], [4, 6, 5], [4, 7, 6], [0, 5, 1], [0, 4, 5], [1, 6, 2], [1, 5, 6], [2, 7, 3], [2, 6, 7], [3, 4, 0], [3, 7, 4]]:
        for i in t:
            st.set_uv(Vector2(pts[i].x, pts[i].y))
            st.set_uv2(Vector2(pts[i].z, 0))
            st.set_normal(pts[i].normalized())
            st.add_vertex(pts[i])
    return st.commit()

func _process(dt: float) -> void:
    now += dt
    _mat.set_shader_parameter("now", now)
    _chunk_mat.set_shader_parameter("now", now)

func _write(mm: MultiMesh, t: Transform3D, c: Color, d: Color) -> void:
    var i: int = _n[mm]
    _n[mm] = (i + 1) % mm.instance_count
    mm.set_instance_transform(i, t)
    mm.set_instance_color(i, c)
    mm.set_instance_custom_data(i, d)

func emit(type: int, p: Vector3, vel: Vector3, size0: float, size1: float, life: float, c: Color, rise: = 0.0, drag: = 0.0, heat: = 1.0, rot: = 0.0, frame: = 0.0, wait: = 0.0) -> void:
    if (type == PUFF or type == DIRT) and c.r - c.b > 0.045 and c.r - c.b < c.r * 0.6:

        var l: = (c.r + c.g + c.b) / 3.0
        c = Color(minf(1.0, l * earth.r * earth_k), minf(1.0, l * earth.g * earth_k), minf(1.0, l * earth.b * earth_k), c.a)
    var mm: = _smoke if type <= DIRT or type == TRAIL else (_ground if type >= SCORCH else _light)
    _write(mm, Transform3D(Basis(vel, Vector3(size0, size1, now + wait), Vector3(life, drag, rise)), p), c, Color(type, heat, rot, frame))

func chunk(p: Vector3, vel: Vector3, size: float, c: Color, stay: float, spin: Vector3, floor_y: = 0.05) -> void:

    var land: = (vel.y + sqrt(maxf(0.0, vel.y * vel.y + 19.6 * maxf(0.0, p.y - floor_y)))) / 9.8
    _write(_chunks, Transform3D(Basis(vel, Vector3(size, now, land), spin), p), c, Color(stay + land, 0, 0, 0))
