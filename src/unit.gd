class_name Unit
extends Node3D
# Everyone in the battle who isn't you: human soldiers, humanoid robots, robot dogs and drones.
const KINDS := {
	"soldier": {"hp": 100.0, "speed": 4.6, "range": 75.0, "dmg": 13.0, "gap": 0.13, "burst": 4, "rest": 1.3, "acc": 0.2, "h": 1.8, "r": 0.42},
	"robot": {"hp": 260.0, "speed": 4.0, "range": 80.0, "dmg": 14.0, "gap": 0.11, "burst": 6, "rest": 1.4, "acc": 0.22, "h": 2.05, "r": 0.5},
	"dog": {"hp": 130.0, "speed": 7.8, "range": 40.0, "dmg": 9.0, "gap": 0.12, "burst": 5, "rest": 1.2, "acc": 0.22, "h": 0.8, "r": 0.5},
	"drone": {"hp": 60.0, "speed": 8.5, "range": 50.0, "dmg": 8.0, "gap": 0.13, "burst": 5, "rest": 1.6, "acc": 0.2, "h": 0.5, "r": 0.7}}
var game: Node
var kind := "soldier"
var team := 0
var hp := 100.0
var up := true
var K: Dictionary
var rocket := false
var hold := 0.0                 # busy with something: stay put
var vel := Vector3.ZERO
var _body: BodyDriver
var _mesh: MeshInstance3D
var _legs: Array = []
var _path := PackedVector2Array()
var _pi := 0
var _goal := Vector3.ZERO
var _flag := -1
var _think := randf()
var _foe = null
var _shot := 0.0
var _burst := 0
var _alt := 0.0
var _ph := randf() * TAU
var _slow := 1.0
var _lost: Array = []
var _down := 0.0
var _rocket_t := randf_range(8.0, 25.0)
var _strafe := 0.0
var _stuck := 0.0
var _y := 0.0
var last_hit := -99.0
var shot_at := -99.0
var seen := -99.0             # marked by binoculars until this time

static func spawn(g: Node, k: String, t: int, at: Vector3) -> Unit:
	var u := Unit.new()
	u.game = g; u.kind = k; u.team = t; u.K = KINDS[k]
	g.world.add_child(u)
	u._look()
	u.stand(at)
	return u

func _look() -> void:
	var c: Array = game.colors[team]
	if kind == "soldier" or kind == "robot":
		_body = BodyDriver.new()
		add_child(_body)
		if kind == "soldier":
			_body.setup(preload("res://assets/slim/future_soldier.scn"), K.h)
# real field gear: slate for blue, dust brown for red, black underneath, and only a band in the team colour
			var gear: Color = [Color(0.2, 0.225, 0.25), Color(0.3, 0.255, 0.2)][team]
			_body.paint(gear.lerp(Color(randf(), randf(), randf()), 0.03) * randf_range(0.85, 1.12), Color(0.055, 0.058, 0.062), (c[0] as Color).lerp(c[1], 0.35))
		else:
			_body.setup(preload("res://assets/slim/mecbrn.scn"), K.h, preload("res://assets/slim/wpn_gunnar_rifle.scn"), 1.05)
			_body.paint_mech((c[0] as Color).lerp(Color(0.17, 0.18, 0.19), 0.86), 0.1, 0.28, Color(0.34, 0.35, 0.37))
		for m in _body.find_children("*", "GeometryInstance3D", true, false): m.visibility_range_end = 170.0
	else:
		var m: ShaderMaterial = game.team_skin(team)
		_mesh = _part("dog_body" if kind == "dog" else "drone", m, self, Vector3.ZERO)
		if kind == "dog":
			_mesh.scale = Vector3.ONE * 0.95
			for q in [Vector3(0.36, 0.52, 0.16), Vector3(-0.36, 0.52, -0.16), Vector3(0.36, 0.52, -0.16), Vector3(-0.36, 0.52, 0.16)]:
				_legs.append(_part("dog_leg", m, _mesh, q))
		else: _alt = 6.0

func _part(n: String, mat: Material, under: Node3D, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = load("res://assets/city/%s.res" % n)
	m.material_override = mat
	under.add_child(m)
	m.position = at
	m.visibility_range_end = 150.0
	return m

func stand(at: Vector3) -> void:
	hp = K.hp; up = true; _down = 0.0; _slow = 1.0; _foe = null; _flag = -1
	_path = PackedVector2Array(); _y = 0.0
	visible = true
	global_position = at
	for b in _lost: _body.skel.set_bone_pose_scale(_body.drv.idx[b], Vector3.ONE)
	_lost.clear()
	if _body != null:
		_body.stop_clip(); _body.armed = true; _body.crouch = 0.0; _body.aim = 0.0; _body.rotation = Vector3.ZERO
	if _mesh != null: _mesh.rotation = Vector3(0, PI * 0.5, 0)

func chest() -> Vector3: return global_position + Vector3.UP * (_alt + K.h * 0.62)
func eye() -> Vector3: return global_position + Vector3.UP * (_alt + K.h * 0.88)

# does a shot along this ray meet the body? returns the distance, or -1
func struck(from: Vector3, dir: Vector3, far: float, spare := 0.0) -> float:
	var base := global_position + Vector3.UP * (_alt + 0.15)
	var top: Vector3 = global_position + Vector3.UP * (_alt + K.h - 0.1)
	var pts := Geometry3D.get_closest_points_between_segments(from, from + dir * far, base, top)
	return from.distance_to(pts[0]) if pts[0].distance_to(pts[1]) < K.r + spare else -1.0

func hurt(dmg: float, from: Vector3, who = null, blast := false) -> void:
	if not up: return
	hp -= dmg
	last_hit = game.now
	var fx: Fx = game.fx
	if kind == "soldier":
		fx.puff(chest(), 0.35, Color(0.5, 0.46, 0.42, 0.7), 0.5, 0.1)
	else:
		fx.sparks(chest(), 4, 4.0)
		if randf() < 0.4: fx.sound("saber_hit_armor_1", chest(), -12.0, 1.5, 12.0)
	if kind == "robot":
		# every third of its strength gone costs it a limb
		var want := int((1.0 - maxf(hp, 0.0) / K.hp) * 3.4)
		while _lost.size() < want and _lost.size() < 3: _shed(from, blast)
	if hp <= 0.0: _die(from, who)
	elif _foe == null: _think = minf(_think, 0.1)

const LIMBS := ["L_Forearm", "R_Upperarm", "L_Calf", "R_Calf", "L_Upperarm"]
func _shed(from: Vector3, blast: bool) -> void:
	var left := LIMBS.filter(func(b): return not _lost.has(b) and _body.drv.idx.has(b))
	if left.is_empty(): _lost.append(LIMBS[0]); return
	var b: String = left[randi() % left.size()]
	_lost.append(b)
	var i: int = _body.drv.idx[b]
	var at: Vector3 = _body.skel.global_transform * _body.skel.get_bone_global_pose(i).origin
	_body.skel.set_bone_pose_scale(i, Vector3.ONE * 0.001)
	game.fly_limb(self, b, at, ((at - from) * Vector3(1, 0, 1)).normalized() * (5.0 if blast else 2.5))
	game.fx.sparks(at, 14, 5.0, 1.3)
	game.fx.flash(at, 1.2, Color(0.6, 0.85, 1.0))
	game.fx.sound("saber_clash_1", at, -5.0, 0.8, 16.0)
	if b.ends_with("Calf"):
		_slow = 0.45
		_body.crouch = 1.0
	if b == "R_Upperarm":
		_body.armed = false
		if _body._rifle != null: _body._rifle.visible = false

func _die(from: Vector3, who) -> void:
	up = false
	_down = 0.01
	game.killed(self, who)
	var fx: Fx = game.fx
	match kind:
		"soldier":        # he is hit and he goes down, nothing more
			_body.play("ual_death", 1.25, true)
			fx.sound("table_slam_1", global_position, -14.0, 0.8, 10.0)
		"robot":
			_body.play("ual_death", 1.0, true)
			fx.sparks(chest(), 20, 6.0, 1.4)
			fx.small(chest())
			fx.burn(global_position + Vector3.UP * 0.2, 9.0, 0.5)
		"dog":
			var t := create_tween()
			t.tween_property(_mesh, "rotation:x", 1.45, 0.35)
			fx.sparks(chest(), 12, 5.0)
			fx.burn(global_position, 6.0, 0.35)
		"drone":
			var t := create_tween()
			t.tween_property(self, "_alt", 0.2, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			t.parallel().tween_property(_mesh, "rotation", Vector3(2.5, 6.0, 1.5), 0.9)
			t.tween_callback(func(): game.fx.small(global_position + Vector3.UP * 0.3))
			fx.small(chest())

func _physics_process(dt: float) -> void:
	if not up:
		_down += dt
		if _mesh != null and kind == "drone": _mesh.position.y = _alt
		if _down > 14.0 and visible: visible = false
		if _down > 15.0 and game.tickets[team] > 0 and game.rounds == null: stand(game.spawn_point(team))
		return
	if not game.live: return
	_think -= dt
	if _think <= 0.0:
		_think = randf_range(0.35, 0.6)
		_decide()
	_rocket_t -= dt
	var want := Vector3.ZERO
	var fight: bool = _foe != null and is_instance_valid(_foe) and _foe.up
	if fight:
		_fire(dt)
	if _pi < _path.size() and not (fight and kind in ["soldier", "robot"] and global_position.distance_to(_foe.global_position) < K.range * 0.75 and _strafe < 0.0):
		var p := _path[_pi]
		var d := Vector3(p.x - global_position.x, 0, p.y - global_position.z)
		if d.length() < 1.1:
			_pi += 1
		else: want = d.normalized() * K.speed * _slow * (0.6 if fight else 1.0)
	elif not fight and _pi >= _path.size(): _flag = -1 if randf() < 0.003 else _flag
	if kind == "drone" and fight:
		var side: Vector3 = (_foe.global_position - global_position).cross(Vector3.UP).normalized()
		want = side * 5.0 * signf(_strafe + 0.01)
	# keep a little room between each other
	for q in game.near_units(self):
		var away: Vector3 = (global_position - q.global_position) * Vector3(1, 0, 1)
		var l := away.length()
		if l < 1.3 and l > 0.01: want += away / l * (1.3 - l) * 3.0
	hold -= dt
	if hold > 0.0: want = Vector3.ZERO
	vel = vel.lerp(want, 1.0 - exp(-7.0 * dt))
	var next := global_position + vel * dt
	next.x = clampf(next.x, -Plan.HALF.x + 2, Plan.HALF.x - 2)
	next.z = clampf(next.z, -Plan.HALF.y + 2, Plan.HALF.y - 2)
	var c: Vector2i = game.nav.cell(next)
	if kind != "drone" and game.nav.a.is_point_solid(c) and not game.nav.a.is_point_solid(game.nav.cell(global_position)):
		next = Vector3(global_position.x, next.y, global_position.z)
		_stuck += dt
		if _stuck > 0.7: _stuck = 0.0; _path = PackedVector2Array(); _flag = -1
	var floor_y := 0.0
	if kind != "drone" and game.nav.high.has(c):
		if (Engine.get_physics_frames() + get_instance_id()) % 4 == 0:
			var q := PhysicsRayQueryParameters3D.create(next + Vector3.UP * 3.2, next - Vector3.UP * 3.0, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			_y = hit.position.y if not hit.is_empty() else 0.0
		floor_y = _y
	next.y = move_toward(global_position.y, floor_y, dt * 5.0)
	global_position = next
	_pose(dt, fight)

func _pose(dt: float, fight: bool) -> void:
	var sp := (vel * Vector3(1, 0, 1)).length()
	var face := vel
	if fight: face = _foe.global_position - global_position
	if face.length() > 0.3:
		var yaw := atan2(-face.x, -face.z)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-9.0 * dt))
	if _body != null:
		var local := global_transform.basis.inverse() * vel
		_body.speed = sp
		_body.side_speed = local.x if fight else 0.0
		_body.backwards = local.z > 0.5
		_body.aim = 1.0 if fight else 0.0
		if fight:
			var d: Vector3 = _foe.chest() - chest()
			_body.aim_pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.7, 0.9)
			if _slow == 1.0: _body.crouch = 1.0 if sp < 0.4 and _strafe < -0.4 else 0.0
		elif _slow == 1.0: _body.crouch = 0.0
	elif kind == "dog":
		_ph += dt * (3.0 + sp * 2.0)
		for i in 4: _legs[i].rotation.z = sin(_ph + (0.0 if i < 2 else PI)) * clampf(sp * 0.14, 0.0, 0.75)
		_mesh.position.y = absf(sin(_ph)) * 0.05 * clampf(sp, 0, 1)
	else:
		_ph += dt
		_mesh.position.y = _alt + sin(_ph * 1.7) * 0.25
		_mesh.rotation.x = clampf(sp * 0.04, 0, 0.35)

func _decide() -> void:
	_strafe = randf_range(-1.0, 0.6)
	_foe = game.find_foe(self)
	if game.rounds != null:
		_flag = 0
	elif _flag < 0 or (randf() < 0.02) or game.flag_done(_flag, team, self):
		_flag = game.pick_flag(self)
		_path = PackedVector2Array()
	if _path.is_empty() or _pi >= _path.size():
		var f: Vector3 = Plan.FLAGS[_flag][2] if game.rounds == null else game.rounds.goal(self)
		var tight: bool = game.rounds != null and (self == game.rounds.carrier or (game.rounds.planted and team == 0) or game.rounds.kind == "hostage")
		if global_position.distance_to(f) > ((16.0 if game.rounds == null else 9.0) if not tight else 2.0) or randf() < 0.12:
			if game.path_budget > 0:
				game.path_budget -= 1
				var a := randf() * TAU
				_path = game.nav.path(global_position, f + Vector3(cos(a), 0, sin(a)) * (randf_range(3.0, 14.0) if not tight else randf_range(0.0, 2.2)))
				_pi = 1
	if rocket and _rocket_t <= 0.0 and _foe != null:
		var d := global_position.distance_to(_foe.global_position)
		if d > 18.0:
			_rocket_t = randf_range(9.0, 20.0)
			var aim: Vector3 = _foe.global_position + Vector3(randf_range(-4, 4), randf_range(0, 5), randf_range(-4, 4))
			var wall = game.wall_by(_foe.global_position) if randf() < 0.55 else null
			if wall != null: aim = wall.global_position + Vector3(0, minf(wall.size.y * 0.4, 9.0) * randf_range(0.4, 1.0), 0)
			game.fire_rocket(eye(), (aim - eye()).normalized(), team, self)

func _fire(dt: float) -> void:
	_shot -= dt
	if _shot > 0.0: return
	if kind == "robot" and _lost.has("R_Upperarm"): return
	_burst += 1
	shot_at = game.now
	_shot = K.gap
	if _burst >= K.burst:
		_burst = 0
		_shot = K.rest * randf_range(0.7, 1.5)
	var from := chest()
	if _body != null:
		from = _body.muzzle()
		_body.recoil()
	var d := global_position.distance_to(_foe.global_position)
	var p: float = K.acc * clampf(1.4 - d / K.range, 0.25, 1.2)
	if game.rounds != null and team == 0 and vel.length() < 1.0: p *= 1.7      # dug in and waiting: defenders shoot straighter
	if _foe == game.player: p *= 0.75 - 0.3 * clampf(game.player.velocity.length() / 9.0, 0, 1)
	var to: Vector3 = _foe.chest()
	var hit := randf() < p
	if not hit: to += Vector3(randf_range(-1, 1), randf_range(-0.7, 1.0), randf_range(-1, 1)) * (0.9 + d * 0.025)
	var close: bool = game.eye_near(from, 60.0) or game.eye_near(to, 45.0)
	if close:
		game.fx.tracer(from, to if hit else to + (to - from).normalized() * 12.0, game.colors[team][2])
		game.fx.flash(from, 0.7, Color(1.0, 0.8, 0.5))
	if _burst % 2 == 0: game.fx.sound("rifle_semi_1", from, -7.0, 1.0 if kind == "soldier" else 0.8, 15.0)
	if hit: _foe.hurt(K.dmg, from, self)
	elif close and randf() < 0.4: game.fx.hit(to * Vector3(1, 0, 1) + Vector3.UP * 0.05, Vector3.UP)
