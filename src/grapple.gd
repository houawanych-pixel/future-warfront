class_name Grapple
extends Node3D
# The suit's hook: fires a line at whatever is under the crosshair and reels you in.
const REACH := 70.0
var me: Node
var state := 0                 # 0 stowed, 1 flying out, 2 pulling
var at := Vector3.ZERO         # where it bit
var tip := Vector3.ZERO
var wait := 0.0
var used := false
var _t := 0.0
var _hold: Node3D
var _hold_at := Vector3.ZERO
var _line := MeshInstance3D.new()
var _claw := MeshInstance3D.new()

func _ready() -> void:
	top_level = true
	var g := Geo.new()          # a twisted cable: six-sided, pulled along its length
	var o := PackedVector2Array()
	for i in 6: o.append(Vector2(cos(i * TAU / 6), sin(i * TAU / 6)) * 0.011)
	g.pull(o, [1, 0], 1.0)
	_line.mesh = g.done()
	var c := Geo.new()          # three barbed prongs on a collar
	c.pull(Geo.P([-0.05, -0.04, 0.05, -0.04, 0.07, 0.03, 0.03, 0.07, -0.03, 0.07, -0.07, 0.03]), [0, 12, 0], 0.22, Transform3D(), 0, 0.6)
	for i in 3:
		c.pull(Geo.P([-0.02, 0.05, 0.02, 0.05, 0.02, 0.09, -0.02, 0.09]), [1], 0.3, Transform3D(Basis(Vector3(0, 0, 1), i * TAU / 3), Vector3(0, 0, 0.02)), 0, 0.3, 0.14)
	_claw.mesh = c.done()
	for m in [_line, _claw]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)

func aim_point():
	var cam: Camera3D = me.cam
	var f := -cam.global_transform.basis.z
	var h: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + f * REACH, 1, [me.get_rid()]))
	return h if not h.is_empty() and cam.global_position.distance_to(h.position) > 4.0 else null

func fire() -> void:
	if state > 0:
		drop()
		return
	if wait > 0.0 or not me.up: return
	var h = aim_point()
	if h == null:
		me.game.fx.sound("GMS_SFX_ui_select", me.global_position, -10.0, 0.6)
		return
	if _line.material_override == null:
		_line.material_override = me.game.team_skin(me.team)
		_claw.material_override = _line.material_override
	at = h.position
	_hold = h.collider
	_hold_at = _hold.to_local(at)
	tip = _from()
	state = 1
	_t = 0.0
	me.game.fx.sound("hook_fire", me.global_position, -2.0, 1.0, 14.0)

func drop() -> void:
	state = 0
	wait = 0.7
	_line.visible = false
	_claw.visible = false

func _from() -> Vector3: return me.cam.global_transform * Vector3(-0.28, -0.3, -0.5)

# returns the speed the line gives you, or null when it isn't pulling
func pull(dt: float):
	wait = maxf(0.0, wait - dt)
	if state == 0: return null
	if not me.up:
		drop()
		return null
	_t += dt
	if state == 1:
		tip = tip.move_toward(at, dt * 150.0)
		if tip.distance_to(at) < 0.1:
			state = 2
			used = true
			_t = 0.0
			me.game.fx.sound("hook_hit", at, 0.0, 1.0, 18.0)
			me.game.fx.sparks(at, 5, 4.0, 0.7)
		return null
	if not is_instance_valid(_hold):
		drop()
		return null
	at = _hold.to_global(_hold_at)      # it stays with what it bit, even a moving car or falling tower
	tip = at
	var to: Vector3 = at - (me.global_position + Vector3.UP * 1.3)
	if to.length() < 1.7 or _t > 4.5 or (_t > 0.35 and me.velocity.length() < 2.0):
		var v: Vector3 = me.velocity
		drop()
		# enough of a kick to clear the edge, if there is one within reach
		var up := 8.4
		var f := to * Vector3(1, 0, 1)
		if f.length() < 0.2: f = -me.global_transform.basis.z
		var over: Vector3 = at + f.normalized() * 0.7 + Vector3.UP * 5.0
		var h: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 6.0, 1))
		if not h.is_empty() and h.normal.y > 0.6: up = clampf(sqrt(38.0 * maxf(0.2, h.position.y + 0.8 - me.global_position.y)), 5.0, 17.0)
		return Vector3(v.x * 0.45, up, v.z * 0.45)
	return to.normalized() * minf(27.0, 10.0 + _t * 60.0) + Vector3.UP * 1.2

func _process(_dt: float) -> void:
	if state == 0: return
	var a := _from()
	var l := a.distance_to(tip)
	if l < 0.3: return
	_line.visible = true
	_claw.visible = true
	var up := Vector3.UP if absf((tip - a).normalized().y) < 0.98 else Vector3.RIGHT
	var b := Basis.looking_at((tip - a) / l, up)
	_line.global_transform = Transform3D(b * Basis.from_scale(Vector3(1, 1, l)), (a + tip) * 0.5)
	_claw.global_transform = Transform3D(b, tip)
