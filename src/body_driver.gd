class_name BodyDriver
extends Node3D

const PAINT = preload("res://shaders/paint.gdshader")
const ARMS_AIM: = {
    "R_Upperarm": Vector3(0.55, -0.8, 0.12),
    "R_Forearm": Vector3(1.0, 0.12, -0.3),
    "L_Upperarm": Vector3(0.85, -0.5, 0.3),
    "L_Forearm": Vector3(0.95, 0.12, 0.42),
}
const ARMS_LOW: = {
    "R_Upperarm": Vector3(0.2, -1.0, 0.15),
    "R_Forearm": Vector3(0.85, -0.35, -0.45),
    "L_Upperarm": Vector3(0.45, -0.85, -0.1),
    "L_Forearm": Vector3(0.85, -0.2, 0.6),
}

var model: Node3D
var skel: Skeleton3D
var drv: = AnimLib.Driver.new()
var height: = 1.35
var ok: = false
var k_model: = 1.0

var speed: = 0.0
var side_speed: = 0.0
var crouch: = 0.0
var aim: = 0.0
var aim_pitch: = 0.0
var armed: = true
var loop_clip: = ""
var backwards: = false

var _loco: = {}
var _crouch: = 0.0
var _aim: = 0.0
var _one: = ""
var _one_t: = 0.0
var _one_end: = 0.0
var _one_hold: = false
var _one_rate: = 1.0
var _t: = 0.0
static var LIGHT: = OS.has_feature("web") or "light" in OS.get_cmdline_user_args()
var _acc: = randf() * 0.03
var _recoil: = 0.0
var _rifle: Node3D
var _muzzle: = Vector3.ZERO
var _hold: = 0.0
var _left: = {}
var arms_on_loop: = false
var blade: Node3D

static func aabb_of(n: Node) -> AABB:
    var out: = AABB()
    var first: = true
    for m in n.find_children("*", "MeshInstance3D", true, false):
        var t: = Transform3D()
        var p: Node = m
        while p != n and p is Node3D:
            t = p.transform * t
            p = p.get_parent()
        var b: AABB = t * m.mesh.get_aabb()
        out = b if first else out.merge(b)
        first = false
    return out

func setup(scene: PackedScene, a_height: float, rifle: PackedScene = null, rifle_len: = 0.72, grip: = Vector2(0.27, -0.12)) -> void:
    height = a_height
    model = scene.instantiate()
    add_child(model)
    for ap in model.find_children("*", "AnimationPlayer", true, false):
        ap.queue_free()
    var sks: = model.find_children("*", "Skeleton3D", true, false)
    if not sks.is_empty():
        skel = sks[0]
        ok = drv.setup(skel)
    var b: = aabb_of(model)
    k_model = height / b.size.y
    model.scale = Vector3.ONE * k_model
    if ok:

        var f: Vector3 = (_skel_basis() * (drv.M * Vector3(1, 0, 0))).normalized()
        model.rotation.y = f.signed_angle_to(Vector3.FORWARD, Vector3.UP)
    model.position.y = - b.position.y * k_model
    _t = randf() * 10.0
    _loco["ph"] = randf()
    _loco["t"] = randf() * 20.0
    var own: MeshInstance3D = _find_own_rifle() if rifle == null else null
    if own != null:

        own.get_parent().remove_child(own)
        _rifle = Node3D.new()
        add_child(_rifle)
        _rifle.add_child(own)
        own.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * k_model), Vector3.ZERO)
        _muzzle = Vector3(0, 0.1, -0.72) * k_model
    elif rifle != null:
        _rifle = Node3D.new()
        add_child(_rifle)
        var r: Node3D = rifle.instantiate()
        _rifle.add_child(r)
        var rb: = aabb_of(r)

        var rk: = rifle_len / rb.size.z
        var at: = Vector3(rb.get_center().x, rb.get_center().y + rb.size.y * grip.y, rb.position.z + rb.size.z * grip.x)
        r.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * rk), Vector3(at.x, - at.y, at.z) * rk)
        _muzzle = Vector3(0, rb.size.y * rk * 0.2, - rifle_len * (1.0 - grip.x))
        _hold = rifle_len * 0.4
    else:
        armed = false
    if _hold == 0.0:
        _hold = height * 0.2
    _step(0.0, true)

func _find_own_rifle() -> MeshInstance3D:
    for m in model.find_children("Weapon*", "MeshInstance3D", true, false):
        if LIGHT:
            m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        return m
    return null

func paint(plate: Color, under: Color, trim: Color, lo: = 0.012, hi: = 0.035) -> void:
    for m in find_children("*", "MeshInstance3D", true, false):
        for s in m.mesh.get_surface_count():
            var src: Material = m.mesh.surface_get_material(s)
            if not src is BaseMaterial3D:
                continue
            var mat: = ShaderMaterial.new()
            mat.shader = PAINT
            mat.set_shader_parameter("tex", src.albedo_texture)
            mat.set_shader_parameter("nrm", src.normal_texture)
            mat.set_shader_parameter("plate", plate)
            mat.set_shader_parameter("under", under)
            mat.set_shader_parameter("trim", trim)
            mat.set_shader_parameter("lo", lo)
            mat.set_shader_parameter("hi", hi)
            m.set_surface_override_material(s, mat)

func _skel_basis() -> Basis:
    var t: = Basis()
    var p: Node = skel
    while p != self:
        if p is Node3D:
            t = p.transform.basis * t
        p = p.get_parent()
    return t

func _skel_xf() -> Transform3D:
    var t: = Transform3D()
    var p: Node = skel
    while p != self:
        if p is Node3D:
            t = p.transform * t
        p = p.get_parent()
    return t

func play(clip: String, rate: = 1.0, hold: = false, from: = 0.0, to: = -1.0) -> float:
    if not AnimLib.has(clip):
        return 0.0
    _one = clip
    _one_t = from
    _one_end = AnimLib.length(clip) if to < 0.0 else to
    _one_hold = hold
    _one_rate = rate
    return (_one_end - from) / rate

func stop_clip() -> void:
    _one = ""

func busy() -> bool:
    return _one != ""

func recoil() -> void:
    _recoil = 1.0

func muzzle() -> Vector3:
    return _rifle.global_transform * _muzzle if _rifle != null else global_position + Vector3.UP * height * 0.75

func _process(dt: float) -> void:
    _acc += dt
    var every: = 0.03
    var cam0: = get_viewport().get_camera_3d()
    if cam0 != null:
        var away: = cam0.global_position.distance_to(global_position)
        every = 0.033 if away < 22.0 else (0.06 if away < 50.0 else 0.13)
        if away > 9.0 and not cam0.is_position_in_frustum(global_position + Vector3.UP):
            every = 0.4
    if _acc < every:
        return
    _step(_acc, false)
    _acc = 0.0

func _step(dt: float, snap: bool) -> void:
    if not ok:
        return
    _t += dt
    _crouch = move_toward(_crouch, crouch, dt * 4.0)
    _aim = move_toward(_aim, aim, dt * 5.0)
    _recoil = move_toward(_recoil, 0.0, dt * 9.0)
    var pose: = _pose(dt)
    drv.apply(pose, dt, 1000.0 if snap else 16.0)
    model.position.y = drv.plant_offset() * _skel_xf().basis.get_scale().y
    if _one == "ual_roll" or _one == "ual_death" or _one == "ual_dodge_l" or _one == "ual_dodge_r":
        model.position.y = maxf(model.position.y, - height * 0.42)
        if _one == "ual_death" or _one == "ual_roll":
            model.position.y = float(pose.get("lift", 0.0)) * drv.hip_h * _skel_xf().basis.get_scale().y
    _place_rifle()

func _pose(dt: float) -> Dictionary:
    var pose: Dictionary
    if _one != "":
        pose = AnimLib.sample(_one, _one_t)
        _one_t += dt * _one_rate
        if _one_t >= _one_end:
            if _one_hold:
                _one_t = _one_end - 0.001
            else:
                _one = ""
        return pose
    if loop_clip != "" and not arms_on_loop:
        return AnimLib.sample(loop_clip, _t)
    var hip: = drv.hip_h * _skel_xf().basis.get_scale().y
    var stand: Dictionary
    if loop_clip != "":
        stand = AnimLib.sample(loop_clip, _t)
    elif absf(side_speed) > 0.25 and absf(side_speed) > speed:
        stand = AnimLib.sample("ual_strafe_r" if side_speed > 0.0 else "ual_strafe_l", _t)
    elif backwards:
        stand = AnimLib.sample("ual_jog_back", _t * clampf(speed / 2.0, 0.4, 1.0))
    else:
        stand = AnimLib.locomotion(_loco, dt, speed, hip)
    if _crouch > 0.01:
        var low: = AnimLib.sample("ual_crouch_idle", _t)
        if speed > 0.2:
            low = AnimLib.sample("ual_crouch_walk", _t * clampf(speed * 1.1, 0.6, 2.0))
        stand = AnimLib.mix(stand, low, _crouch)
    if armed:
        var up: = Basis(Vector3(0, 0, 1), aim_pitch)
        var arms: = {}
        for a in ARMS_AIM:
            var lo: Vector3 = ARMS_LOW[a].normalized()
            var hi: Vector3 = (up * ARMS_AIM[a]).normalized()
            arms[a] = lo.slerp(hi, _aim).normalized()
        for a in _left:
            arms[a] = (arms[a] as Vector3).slerp(_left[a], 0.9).normalized()
        if _recoil > 0.0:
            arms["R_Forearm"] = (arms["R_Forearm"] as Vector3 + Vector3(0, 0.1 * _recoil, 0)).normalized()
            arms["L_Forearm"] = (arms["L_Forearm"] as Vector3 + Vector3(0, 0.1 * _recoil, 0)).normalized()
        stand.merge(arms, true)
        if stand.has("Head"):
            stand["Head"] = (stand["Head"] as Quaternion).slerp(Quaternion(), 0.75)
    return stand

func _bone(sx: Transform3D, n: String) -> Vector3:
    return sx * skel.get_bone_global_pose(drv.idx[n]).origin

func _place_rifle() -> void:
    if not drv.idx.has("R_Hand"):
        return
    var sx: = _skel_xf()
    var h: = _bone(sx, "R_Hand")
    var e: = _bone(sx, "R_Forearm")
    var palm: = h + (h - e).normalized() * height * 0.045
    if blade != null and blade.visible:
        var arm: = (h - e).normalized()
        var d: = (arm * 0.75 + Vector3(0, 0.35, -0.55)).normalized()
        blade.transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK), palm)
    if _rifle == null:
        return
    _rifle.visible = armed or blade != null or _one == "ual_death" or _one == "ual_roll"
    if not armed and blade != null and _one != "ual_death":

        var c: = _bone(sx, "Spine02" if drv.idx.has("Spine02") else "Waist")
        _rifle.transform = Transform3D(Basis.looking_at(Vector3(0.75, -0.65, 0.05).normalized(), Vector3.BACK), c + Vector3(-0.12, 0.12, 0.2) * height)
        _left = {}
        return
    var dir: = Vector3(0, 0, -1).rotated(Vector3.RIGHT, aim_pitch)
    var low: = Vector3(-0.35, -0.55, -1).normalized()
    dir = low.slerp(dir, _aim).normalized()
    if _one == "ual_death" or _one == "ual_roll":
        dir = (h - e).normalized()
    var upv: = Vector3.UP if absf(dir.y) < 0.95 else Vector3.BACK
    _rifle.transform = Transform3D(Basis.looking_at(dir, upv), palm - dir * 0.05 * _recoil)
    _reach_left(sx, palm + dir * _hold)

func _reach_left(sx: Transform3D, goal: Vector3) -> void:
    if not (drv.idx.has("L_Upperarm") and drv.idx.has("L_Hand")):
        return
    var s: = _bone(sx, "L_Upperarm")
    var el: = _bone(sx, "L_Forearm")
    var ha: = _bone(sx, "L_Hand")
    var a: = s.distance_to(el)
    var b: = el.distance_to(ha)
    var v: = goal - s
    var d: = clampf(v.length(), absf(a - b) + 0.01, (a + b) * 0.995)
    var n: = v.normalized()
    var x: = (a * a - b * b + d * d) / (2.0 * d)
    var y: = sqrt(maxf(0.0, a * a - x * x))
    var bend: = Vector3(-0.5, -1.0, 0.1)
    bend = (bend - n * bend.dot(n)).normalized()
    var elbow: = s + n * x + bend * y

    var up_d: = (elbow - s).normalized()
    var fo_d: = (s + n * d - elbow).normalized()
    _left = {"L_Upperarm": Vector3(- up_d.z, up_d.y, up_d.x), "L_Forearm": Vector3(- fo_d.z, fo_d.y, fo_d.x)}

func paint_mech(accent: Color, lo: = 0.12, hi: = 0.3, steel: = Color(0.3, 0.28, 0.31)) -> void:
    for m in model.find_children("*", "MeshInstance3D", true, false):
        for s in m.mesh.get_surface_count():
            var src: Material = m.get_active_material(s)
            if not src is BaseMaterial3D or src.albedo_texture == null:
                continue
            var mat: = ShaderMaterial.new()
            mat.shader = preload("res://shaders/mech_paint.gdshader")
            mat.set_shader_parameter("tex", src.albedo_texture)
            mat.set_shader_parameter("accent", accent)
            mat.set_shader_parameter("steel", steel)
            mat.set_shader_parameter("lo", lo)
            mat.set_shader_parameter("hi", hi)
            m.set_surface_override_material(s, mat)
