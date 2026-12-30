class_name Vehicle
extends CharacterBody3D
# Everything you can climb into: street cars, the bike, the hover board, the six-legged walker, the mech and the fighter.
# Forward is -z. The body you see hangs under `rig`, which leans and tilts; the hull only turns left and right.
# way: wheel = steer it like a car, legs = walk any direction, board = fly where you look, jet = thrust any way you push the stick, nose follows your view.
const KINDS := {
	"car1": {"name": "CAR", "way": "wheel", "hull": Vector3(2.5, 1.2, 4.9), "clear": 0.55, "hp": 260.0, "top": 27.0, "acc": 15.0, "turn": 1.9, "cam": [8.0, 2.9], "say": "DRIVE", "loop": "engine_car"},
	"car2": {"name": "VAN", "way": "wheel", "hull": Vector3(2.8, 2.2, 7.7), "clear": 0.6, "hp": 420.0, "top": 20.0, "acc": 9.0, "turn": 1.35, "cam": [11.5, 4.4], "say": "DRIVE", "loop": "engine_car"},
	"car3": {"name": "TANKER", "way": "wheel", "hull": Vector3(2.8, 2.6, 8.2), "clear": 0.6, "hp": 340.0, "top": 17.0, "acc": 7.0, "turn": 1.2, "cam": [12.5, 5.0], "say": "DRIVE", "loop": "engine_car"},
	"bike": {"name": "BIKE", "way": "wheel", "hull": Vector3(0.9, 1.2, 2.5), "clear": 0.45, "hp": 170.0, "top": 38.0, "acc": 22.0, "turn": 2.3, "cam": [5.6, 2.2], "say": "RIDE", "loop": "engine_bike", "open": true, "a": ["mg", 0.1, 15.0], "seat": Vector3(0, 0.42, 0.28)},
	"board": {"name": "GLIDER", "way": "board", "hull": Vector3(1.6, 1.6, 2.0), "clear": 0.3, "hp": 190.0, "top": 26.0, "acc": 3.0, "turn": 5.0, "cam": [6.4, 2.5], "say": "RIDE", "loop": "engine_hover", "open": true, "a": ["mg", 0.1, 15.0], "b": ["bomb", 1.4], "seat": Vector3(0, 0.36, 0.05)},
	"walker": {"name": "WALKER", "way": "legs", "hull": Vector3(4.6, 3.2, 5.8), "clear": 1.1, "hp": 1700.0, "top": 8.5, "acc": 3.0, "turn": 1.5, "cam": [13.5, 6.2], "say": "CLIMB IN", "loop": "engine_car", "a": ["mg", 0.08, 19.0], "b": ["cannon", 2.0], "c": ["missiles", 7.0]},
	"mech": {"name": "MECH", "way": "legs", "hull": Vector3(2.6, 5.0, 2.4), "clear": 1.4, "hp": 1200.0, "top": 9.5, "acc": 4.0, "turn": 3.0, "cam": [10.5, 6.6], "say": "CLIMB IN", "loop": "engine_hover", "a": ["mini", 0.055, 17.0], "b": ["salvo", 3.2], "c": ["sword", 0.0]},
	"jet": {"name": "GUNSHIP", "way": "jet", "hull": Vector3(4.4, 2.4, 9.4), "clear": 0.5, "hp": 520.0, "top": 70.0, "acc": 1.2, "turn": 2.2, "cam": [16.0, 4.8], "say": "FLY", "loop": "engine_hover", "a": ["mini", 0.06, 20.0], "b": ["missile", 1.1]}}
var game: Node
var kind := ""
var K: Dictionary
var hp := 100.0
var up := true
var driver = null
var team := -1                 # whose base it belongs to, -1 for the city's
var rig := Node3D.new()
var home := Transform3D()
var sp := 0.0                  # forward speed
var lit := 0.0                 # how long the second weapon still needs
var fuel := 1.0
var _cool := 0.0
var _vy := 0.0
var _still := 0.0
var _left := 0.0
var _gone := 0.0
var _side := 1.0
var _salvo: Array = []
var _hum := AudioStreamPlayer3D.new()
var _rider: BodyDriver
var _body: BodyDriver          # the mech
var _turret: Node3D
var _legs: Array = []
var _wheels: Array = []
var _wash := 0.0
var flames: Array = []         # [Flame, where it sits, how far it can swivel]
var thrust := 0.0              # how hard it is burning right now
var push := Vector3.ZERO       # which way the thrust is pushing, in its own space
var _burn := AudioStreamPlayer3D.new()
var _lit := false
var _sink := 0.0
var _blade: MeshInstance3D
var _cut := 0.0                # time left in this sword swing
var _hits := []
var _swing := 0
var _tips: Array = []
var _arc: MeshInstance3D
static var _mesh := {}

static var _coats := []
static func _coat(g: Node, t: int) -> ShaderMaterial:      # field paint: pale slate for blue, sand for red
	if _coats.is_empty() or not is_instance_valid(_coats[0]):
		_coats = []
		for i in 2:
			var m: ShaderMaterial = g.city.skin(1)
			m.set_shader_parameter("paint", [Color(0.34, 0.41, 0.49), Color(0.5, 0.4, 0.3)][i])
			m.set_shader_parameter("wall", Color(0.62, 0.64, 0.66))
			m.set_shader_parameter("accent", g.colors[i][1])
			m.set_shader_parameter("neon", Color(1.0, 0.95, 0.85))
			_coats.append(m)
	return _coats[t]

static func put(g: Node, k: String, at: Transform3D, t := -1, skin: Material = null, mesh: MeshInstance3D = null) -> Vehicle:
	var v := Vehicle.new()
	v.game = g; v.kind = k; v.team = t; v.K = KINDS[k]; v.hp = v.K.hp
	v.collision_layer = 16
	v.collision_mask = 1 | 8 | 16
	v.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	v.home = at
	var h: Vector3 = v.K.hull
	var cs := CollisionShape3D.new()
	var sh = CapsuleShape3D.new() if k != "walker" else BoxShape3D.new()      # simple hulls: a crash into a tower has to stay cheap
	if sh is BoxShape3D:
		sh.size = h
		cs.position = Vector3(0, v.K.clear + h.y * 0.5, 0)
	elif k == "mech":
		sh.radius = h.x * 0.5; sh.height = h.y
		cs.position = Vector3(0, v.K.clear + h.y * 0.5, 0)
	else:
		sh.radius = minf(h.x * 0.5, h.z * 0.4); sh.height = h.z
		cs.rotation.x = PI * 0.5
		cs.position = Vector3(0, v.K.clear + sh.radius, 0)
	v.max_slides = 3
	v.safe_margin = 0.03
	cs.shape = sh
	v.add_child(cs)
	v.add_child(v.rig)
	g.world.add_child(v)
	v.global_transform = at
	v._still = 9.0
	v.add_child(v._hum)
	v._hum.unit_size = 9.0
	v._look(skin, mesh)
	if not v.flames.is_empty():
		v.add_child(v._burn)
		v._burn.unit_size = 14.0
		v._burn.stream = preload("res://assets/audio/thrust_loop.ogg")
		v._burn.stream.loop = true
	g.vehicles.append(v)
	g.uses.append({"who": v, "r": maxf(h.x, h.z) * 0.5 + 2.6, "at": func(): return v.global_position + Vector3.UP * 1.0, "say": func(): return v.K.say, "go": func(p): v.enter(p), "ok": func(): return v.up and v.driver == null})
	if at.origin.y < 3.0: g.nav.block_box(at, Vector2(h.x, h.z), 0.5, v)
	return v

func chest() -> Vector3: return global_position + Vector3.UP * (K.clear + K.hull.y * 0.5)

# --- in and out -------------------------------------------------------------------------------------------------
func enter(p) -> void:
	driver = p
	p.ride = self
	p.board(self)
	game.nav.clear_block(self)
	_still = 0.0
	game.fx.sound("door_open", global_position, -4.0, 1.1, 10.0)
	var s = game.fx.snd(K.loop)
	if s != null:
		s = s.duplicate()
		s.loop = true
		_hum.stream = s
		_hum.play()
	if K.get("open", false):
		_rider = BodyDriver.new()
		rig.add_child(_rider)
		Army.soldier(_rider, game, p.team, 0)
		_rider.position = K.seat
		if kind == "bike": _rider.loop_clip = "ual_sit"
		else: _rider.crouch = 1.0; _rider.aim = 1.0

func leave() -> void:
	var p = driver
	if p == null: return
	driver = null
	_hum.stop()
	_cut = 0.0
	if _blade != null: _blade.visible = false; _body.armed = true
	if _rider != null: _rider.queue_free(); _rider = null
	var h: Vector3 = K.hull
	var at = global_position + Vector3.UP * (K.clear + h.y + 0.3)
	var space := get_world_3d().direct_space_state
	for q in [Vector3(-h.x * 0.5 - 1.1, 0, 0), Vector3(h.x * 0.5 + 1.1, 0, 0), Vector3(0, 0, h.z * 0.5 + 1.1), Vector3(0, 0, -h.z * 0.5 - 1.1)]:
		var to: Vector3 = global_transform * q
		var from := chest()
		var ray := PhysicsRayQueryParameters3D.create(from, to + Vector3.UP * 1.0, 1 | 8 | 16, [get_rid()])
		if not space.intersect_ray(ray).is_empty(): continue
		var dn := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 2.0, to + Vector3.DOWN * 3.0, 1))
		at = dn.position + Vector3.UP * 0.1 if not dn.is_empty() else to
		break
	p.ride = null
	p.unboard(at, velocity)

# --- damage -----------------------------------------------------------------------------------------------------
func struck(from: Vector3, dir: Vector3, far: float, spare := 0.0) -> float:
	var h: Vector3 = K.hull
	var a: Vector3 = global_transform * Vector3(0, K.clear + h.y * 0.5, -h.z * 0.4)
	var b: Vector3 = global_transform * Vector3(0, K.clear + h.y * 0.5, h.z * 0.4)
	var q := Geometry3D.get_closest_points_between_segments(from, from + dir * far, a, b)
	return from.distance_to(q[0]) if q[0].distance_to(q[1]) < h.x * 0.5 + spare else -1.0

func hurt(d: float, from: Vector3, who = null, blast := false) -> void:
	if not up: return
	if kind in ["walker", "mech"] and not blast: d *= 0.35      # armour
	hp -= d
	if randf() < 0.4: game.fx.sparks(chest(), 3, 4.0)
	if hp < K.hp * 0.3 and _wash <= 0.0:
		_wash = 0.25
		game.fx.puff(chest(), 1.6, Color(0.14, 0.13, 0.13, 0.7), 2.2, 2.0)
	if hp <= 0.0: _die(who)

func _die(who) -> void:
	up = false
	_gone = 0.0
	var p = driver
	var at := chest()
	leave()
	for i in _legs.size(): _legs[i].dead = true
	thrust = 0.0; _fire_up(1.0)
	var r: float = {"walker": 9.0, "mech": 8.0, "jet": 8.0, "car3": 11.0}.get(kind, 6.0)
	if p != null: p.hurt(200.0 if kind != "bike" and kind != "board" else 60.0, at, who)
	game.blast(at, r, 130.0, 240.0, -1, who)
	if kind in ["walker", "mech"]: game.fx.sound("HLRTS_SFX_mech_destroyed", at, 4.0, 1.0, 40.0)
	game.fx.burn(at - Vector3.UP * 0.6, 40.0, 1.7)
	var w: ShaderMaterial = game.city.skin(4)
	w.set_shader_parameter("soot", 1.0)
	for m in rig.find_children("*", "GeometryInstance3D", true, false): m.material_override = w
	if _body != null: _body.play("ual_death", 0.8, true)

func renew() -> void:            # back where it started, as good as new
	var v := Vehicle.put(game, kind, home, team)
	v.reset_physics_interpolation()
	game.nav.clear_block(self)
	game.vehicles.erase(self)
	game.uses = game.uses.filter(func(u): return u.who != self)
	queue_free()

func _reset() -> void:
	# base vehicles come back; the city's cars stay burnt out where they are
	if team < 0:
		set_physics_process(false)
		collision_layer = 1
		game.nav.block_box(global_transform, Vector2(K.hull.x, K.hull.z), 0.4, self)
		return
	var v := Vehicle.put(game, kind, home, team)
	v.reset_physics_interpolation()
	game.vehicles.erase(self)
	game.uses = game.uses.filter(func(u): return u.who != self)
	queue_free()

# --- moving -----------------------------------------------------------------------------------------------------
func _under(p: Vector3) -> float:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * (K.clear + 0.7), p + Vector3.DOWN * 160.0, 1))
	return h.position.y if not h.is_empty() else 0.0

func _physics_process(dt: float) -> void:
	_wash -= dt
	if not up:
		_gone += dt
		if _gone > 1.0 and global_position.y > 0.1:
			_vy -= 20.0 * dt
			global_position.y = maxf(minf(global_position.y, _under(global_position)), global_position.y + _vy * dt)
			rig.rotation.z = lerpf(rig.rotation.z, 0.25, dt * 2.0)
		if _gone > 30.0: _reset()
		return
	_left = _left + dt if driver == null else 0.0
	if driver == null and (_still > 1.5 or (_left > 12.0 and K.way != "jet")): return
	var m := Vector2.ZERO
	var jump := false
	var view: float = rotation.y
	var tilt := 0.0
	if driver != null:
		m = driver.want_move.limit_length(1.0)
		jump = driver.want_jump
		view = driver.rotation.y
		tilt = driver.pitch
	var g := _under(global_position)
	var fwd := -global_transform.basis.z
	var top: float = K.top
	var was := velocity
	match K.way:
		"wheel":
			var go := -m.y
			if absf(go) < 0.15: go = 0.0
			var want := go * top * (1.0 if go > 0.0 else 0.35)
			var rate: float = K.acc * (1.0 if go != 0.0 else 0.55) * (2.2 if go * sp < 0.0 else 1.0)
			sp = move_toward(sp, want, rate * dt)
			rotation.y -= m.x * K.turn * clampf(sp / 9.0, -1.0, 1.0) * (1.0 - 0.45 * clampf(absf(sp) / top, 0.0, 1.0)) * dt
			fwd = -global_transform.basis.z
			var flat := Vector3(velocity.x, 0, velocity.z).lerp(fwd * sp, 1.0 - exp(-5.5 * dt))      # it slides a little in the corners
			velocity = flat
			_fall(g, dt)
			rig.rotation.z = lerpf(rig.rotation.z, m.x * clampf(sp / top, -1.0, 1.0) * (0.55 if kind == "bike" else -0.07) * (-1.0 if kind == "bike" else 1.0), 1.0 - exp(-6.0 * dt))
			var hz: float = K.hull.z * 0.42
			var nose := _under(global_position + fwd * hz)
			var tail := _under(global_position - fwd * hz)
			if global_position.y - g < 0.6 and absf(nose - tail) < hz * 1.6: rig.rotation.x = lerpf(rig.rotation.x, atan2(nose - tail, hz * 2.0), 1.0 - exp(-9.0 * dt))
		"legs":
			var dir := Basis(Vector3.UP, view) * Vector3(m.x, 0, m.y)
			var run: float = top * (1.0 if kind == "walker" or driver == null or not driver.want_sprint else 1.35)
			velocity = Vector3(velocity.x, 0, velocity.z).lerp(dir * run, 1.0 - exp(-K.acc * dt))
			if driver != null: rotation.y = rotate_toward(rotation.y, view if kind == "mech" or m.length() < 0.2 else atan2(-dir.x, -dir.z), K.turn * dt)
			var high := global_position.y - g
			if kind == "mech" and jump and fuel > 0.0 and driver != null:      # thrust: straight up, or whichever way the stick points
				fuel -= dt * 0.16
				thrust = move_toward(thrust, 1.0, dt * 5.0)
				_sink = 0.0
				if m.length() > 0.25:
					var over := Vector3(velocity.x, 0, velocity.z).lerp(dir.normalized() * 27.0, 1.0 - exp(-2.6 * dt))
					_vy = move_toward(_vy, clampf((2.6 - high) * 2.5, 0.0, 6.0) if high < 2.6 else 0.0, dt * 30.0)
					velocity = Vector3(over.x, _vy, over.z)
				else:
					_vy = move_toward(_vy, 13.0, dt * 30.0)
					velocity.y = _vy
				push = global_transform.basis.inverse() * (dir if m.length() > 0.25 else Vector3.UP)
			elif kind == "mech" and high > 0.6 and driver != null:              # let go and it drifts down
				thrust = move_toward(thrust, 0.16, dt * 2.5)
				push = Vector3.UP
				_sink = move_toward(_sink, 5.5, dt * 4.0)
				_vy = move_toward(_vy, -_sink, dt * 16.0)
				velocity.y = _vy
			else:
				thrust = move_toward(thrust, 0.0, dt * 4.0)
				_sink = 0.0
				_fall(g, dt)
				if high < 0.3: fuel = minf(1.0, fuel + dt * 0.45)
			if _cut > 0.0 and driver != null: velocity += -global_transform.basis.z * 26.0 * dt
			sp = Vector2(velocity.x, velocity.z).length()
		"board":
			var look := Basis(Vector3.UP, view) * Basis(Vector3.RIGHT, tilt)
			var dir := look * Vector3(m.x * 0.7, 0, m.y)
			if jump: dir.y += 0.7
			var low := g + 0.5
			if driver == null: dir = Vector3.ZERO if global_position.y < low + 0.1 else Vector3.DOWN * 0.25
			velocity = velocity.lerp(dir * top, 1.0 - exp(-K.acc * dt))
			if global_position.y < low and driver != null: velocity.y = maxf(velocity.y, (low - global_position.y) * 6.0)
			if global_position.y > 60.0: velocity.y = minf(velocity.y, 0.0)
			if driver != null: rotation.y = lerp_angle(rotation.y, view, 1.0 - exp(-K.turn * dt))
			var loc := global_transform.basis.inverse() * velocity
			rig.rotation.z = lerpf(rig.rotation.z, -loc.x * 0.03, 1.0 - exp(-5.0 * dt))
			rig.rotation.x = lerpf(rig.rotation.x, loc.z * 0.012 + clampf(loc.y * 0.02, -0.4, 0.4), 1.0 - exp(-5.0 * dt))
			sp = velocity.length()
		"jet":
			# thrust pushes the way the stick points: forward, back or sideways. No stick, and it lifts straight up.
			# off the thrust it coasts, slows, and gently floats down.
			var out := Vector2(maxf(0.0, absf(global_position.x) - Plan.HALF.x - 60.0), maxf(0.0, absf(global_position.z) - Plan.HALF.y - 70.0))
			if out.length() > 0.0 and driver != null:        # past the edge of the fight it swings you back round
				view = atan2(global_position.x, global_position.z)
				driver.rotation.y = lerp_angle(driver.rotation.y, view, 1.0 - exp(-1.6 * dt))
				m = Vector2(0, -1); jump = true
			var bend := wrapf(view - rotation.y, -PI, PI)
			if driver != null: rotation.y += clampf(bend * 2.4, -1.0, 1.0) * K.turn * dt
			var look := Basis(Vector3.UP, view) * Basis(Vector3.RIGHT, tilt)
			var stick := m.length() > 0.2
			var high := global_position.y - g
			var want := Vector3.ZERO
			if driver != null and jump:
				_sink = 0.0
				thrust = move_toward(thrust, 1.0, dt * 3.5)
				if stick:
					var side := look.x * m.x
					var on := look * Vector3(0, 0, m.y)
					want = side * top * 0.5 + on * top * (1.0 if m.y < 0.0 else 0.45)
					if high < 2.0: want.y = maxf(want.y, 5.0)      # clear of the ground first
				else: want = Vector3.UP * 17.0
				velocity = velocity.lerp(want, 1.0 - exp(-(1.5 if stick else 1.9) * dt))
			else:
				thrust = move_toward(thrust, 0.14 if driver != null and high > 0.4 else 0.0, dt * 1.6)
				_sink = move_toward(_sink, 3.4 if driver != null else 7.0, dt * 1.3)
				var ease := Basis(Vector3.UP, view) * Vector3(m.x, 0, m.y) * (9.0 if driver != null and high > 0.5 else 0.0)
				var flat := Vector3(velocity.x, 0, velocity.z).lerp(ease, 1.0 - exp(-(0.55 if high > 0.5 else 4.0) * dt))
				velocity = Vector3(flat.x, move_toward(velocity.y, -_sink, dt * 9.0), flat.z)
			var loc := global_transform.basis.inverse() * velocity
			push = push.lerp(global_transform.basis.inverse() * want.normalized() if jump and want.length() > 0.1 else Vector3.UP, 1.0 - exp(-6.0 * dt))
			sp = velocity.length()
			var ahead := clampf(-loc.z / 30.0, -0.6, 1.0)
			rig.rotation.x = lerpf(rig.rotation.x, tilt * maxf(0.0, ahead) - (0.16 * ahead if jump and stick else 0.0), 1.0 - exp(-3.0 * dt))
			rig.rotation.z = lerpf(rig.rotation.z, clampf(bend * 1.4, -0.9, 0.9) * maxf(0.0, ahead) - clampf(loc.x * 0.022, -0.5, 0.5), 1.0 - exp(-3.5 * dt))
			if global_position.y < g + 0.05 and velocity.y < 0.0: velocity.y = 0.0
			if global_position.y > 130.0: velocity.y = minf(velocity.y, 0.0)
	var v0 := velocity
	move_and_slide()
	if K.way != "jet":
		global_position.x = clampf(global_position.x, -Plan.HALF.x + 2, Plan.HALF.x - 2)
		global_position.z = clampf(global_position.z, -Plan.HALF.y + 2, Plan.HALF.y - 2)
	if global_position.y < g and K.way != "wheel": global_position.y = maxf(global_position.y, minf(g, global_position.y + 6.0 * dt))
	for i in get_slide_collision_count(): _bump(get_slide_collision(i), v0)
	if K.way == "wheel": sp = clampf(sp, -absf(velocity.dot(fwd)) - 2.0, absf(velocity.dot(fwd)) + 2.0)
	_over()
	_still = _still + dt if velocity.length() < 0.2 and driver == null and (global_position.y - g < 0.8) else 0.0
	if _still > 1.5 and driver == null and global_position.y < 3.0: game.nav.block_box(global_transform, Vector2(K.hull.x, K.hull.z), 0.5, self)
	_guns(dt)
	_sword(dt)
	_fire_up(dt)
	_show(dt, was)
	if _hum.playing:
		_hum.pitch_scale = clampf(0.7 + absf(sp) / top * 0.9, 0.5, 2.0) * (0.6 if kind in ["walker", "jet", "mech"] else 1.0)
		_hum.volume_db = -14.0 + 6.0 * absf(sp) / top if flames.is_empty() else -27.0      # the thrusters do the talking

func _fall(g: float, dt: float) -> void:
	var gap := global_position.y - g
	if gap > 0.12 and not (_vy <= 0.0 and gap < 0.35):
		_vy -= 22.0 * dt
	else:
		if _vy < -9.0:
			game.fx.jolt(0.35, global_position)
			game.fx.sound("HLRTS_SFX_mech_landing", global_position, -4.0, 1.0, 18.0)
			game.fx.puff(global_position + Vector3.UP * 0.3, 4.0, Color(0.55, 0.52, 0.48, 0.6), 2.0, 0.3)
		_vy = clampf(-gap * 9.0, -6.0, 7.0)
	velocity.y = _vy

func _bump(c: KinematicCollision3D, v0: Vector3) -> void:
	var o := c.get_collider()
	if o == null: return
	if o.has_meta("glass"):
		o.get_meta("glass").smash(c.get_collider_shape_index())
		velocity = v0
		return
	var hard := -v0.dot(c.get_normal())
	for p in game.city.props:
		if p.body == o and (hard > 14.0 or kind in ["walker", "mech"]): game._prop_hurt(p, 80.0 if hard < 20.0 else 300.0, team, driver)
	if hard > 13.0 and _wash < 0.0:
		_wash = 0.4
		game.fx.sparks(c.get_position(), 12, 7.0, 1.4)
		game.fx.sound("thrown_crash_1", global_position, 0.0, 0.9, 24.0)
		game.fx.jolt(0.3, global_position)
		sp *= 0.3
		hurt((hard - 10.0) * (6.0 if K.way == "jet" else 1.6), c.get_position(), null, true)

func _over() -> void:             # people in the way
	var v := Vector2(velocity.x, velocity.z).length()
	if driver == null or v < (1.5 if K.way == "legs" else 7.0): return
	var h: Vector3 = K.hull
	for u in game.units:
		if not u.up or u.team == driver.team or u.kind == "drone": continue
		var q: Vector3 = to_local(u.global_position)
		if absf(q.x) < h.x * 0.5 + 0.3 and absf(q.z) < h.z * 0.5 + 0.5 and q.y > -1.0 and q.y < K.clear + h.y:
			game.fx.sound("thrown_crash_1", u.global_position, -3.0, 1.2, 16.0)
			u.hurt(400.0, global_position, driver)
			driver.hit_mark = 1.0

# --- thrusters and sword ----------------------------------------------------------------------------------------
func _fire_up(dt: float) -> void:
	if flames.is_empty(): return
	if thrust > 0.3 and not _lit:
		_lit = true
		game.fx.sound("thrust_on", global_position, -1.0, 0.9 if kind == "mech" else 1.0, 20.0)
		for q in flames: game.fx.vfx.emit(Vfx.GLOW, (q[0] as Node3D).global_position, velocity * 0.5, q[0].r * 5.0, q[0].r * 2.0, 0.18, Color(0.7, 0.88, 1.0))
	elif thrust < 0.2: _lit = false
	if thrust > 0.02:
		if not _burn.playing: _burn.play(randf() * 4.0)
		_burn.volume_db = linear_to_db(clampf(thrust, 0.02, 1.0)) + 1.0
		_burn.pitch_scale = (0.82 if kind == "mech" else 0.95) + 0.22 * thrust + 0.12 * clampf(sp / K.top, 0.0, 1.0)
	elif _burn.playing: _burn.stop()
	var back := (-push).normalized() if push.length() > 0.05 else Vector3.DOWN
	for q in flames:
		var f: Flame = q[0]
		# the bell turns against the push, as far as its mount lets it
		var d := back
		var ang := Vector3.BACK.angle_to(d)
		if ang > q[2]: d = Vector3.BACK.slerp(d, q[2] / ang) if ang < 3.1 else Vector3.BACK.rotated(Vector3.RIGHT, q[2])
		if thrust < 0.02: d = Vector3.BACK if kind == "jet" else Vector3(0, -0.8, 0.6)
		var now := f.transform.basis.z.slerp(d.normalized(), 1.0 - exp(-7.0 * dt)).normalized()
		f.transform = Transform3D(Basis.looking_at(-now, Vector3.UP if absf(now.y) < 0.98 else Vector3.BACK), q[1])
		f.burn(thrust * randf_range(0.93, 1.05))
	if thrust > 0.5 and _wash <= 0.0 and global_position.y < 9.0:       # it blows the dust off the street
		_wash = 0.1
		var a := randf() * TAU
		game.fx.puff(Vector3(global_position.x + cos(a) * 2.0, _under(global_position) + 0.3, global_position.z + sin(a) * 2.0), 2.4, Color(0.6, 0.57, 0.53, 0.35), 1.6, 0.3)

func third() -> void:              # the walker's rocket rack, the mech's sword
	if driver == null or not K.has("c") or not up: return
	if K.c[0] == "missiles":
		if _rack > 0.0: return
		_rack = K.c[1]
		for i in 8: _salvo.append([game.now + i * 0.11, 0.05])
		return
	if _cut > 0.18: return
	var combo := ["ual_slash_a_rec", "ual_slash_b_rec", "ual_slash_c"]
	_swing = _swing % 3
	_body.armed = false
	_body.loop_clip = ""
	_blade.visible = true
	var t := _body.play(combo[_swing], 1.05 if _swing < 2 else 1.25, false, 0.0, [0.85, 0.9, 1.35][_swing])
	_cut = t
	_hits = [t - [0.32, 0.4, 0.55][_swing]]
	_tips.clear()
	_swing += 1
	game.fx.sound("mech_sword", chest(), 4.0, [1.35, 1.25, 1.05][_swing - 1], 26.0)
var _rack := 0.0

func _sword(dt: float) -> void:
	_rack = maxf(0.0, _rack - dt)
	if _blade == null: return
	if _cut <= 0.0:
		if _blade.visible:
			_blade.visible = false
			_body.armed = true
			_swing = 0
		if _arc.visible: _arc.visible = false
		return
	_cut -= dt
	var b := _blade.global_transform
	_tips.append([b.origin - b.basis.z * 1.4, b.origin - b.basis.z * 5.2])
	if _tips.size() > 13: _tips.pop_front()
	_ribbon()
	if _hits.is_empty() or _cut > _hits[0]: return
	_hits.clear()
	var c := chest()
	var f := -global_transform.basis.z
	var got := false
	var there := func(p: Vector3, far: float) -> bool:
		var d := (p - global_position) * Vector3(1, 0, 1)
		return d.length() < far and (d.length() < 3.0 or d.normalized().dot(f) > 0.15) and absf(p.y - c.y) < 7.0
	for u in game.units.duplicate():
		if u.up and u.team != driver.team and there.call(u.global_position, 9.5):
			u.hurt(500.0, c, driver, true); got = true
	for v in game.vehicles.duplicate():
		if v != self and v.up and there.call(v.global_position, 9.5 + v.K.hull.x * 0.5):
			v.hurt(420.0, c, driver, true); got = true
	var tip := c + f * 6.0
	for s in game.city.structures.duplicate():
		if not s.dead and s.gap(tip) < 2.0:
			s.hurt(tip, 5.0, 300.0); got = true
	for p in game.city.props.duplicate():
		if p.hp > 0.0 and there.call(p.body.global_position, 9.0): game._prop_hurt(p, 400.0, driver.team, driver); got = true
	if got:
		driver.hit_mark = 1.0
		game.fx.sparks(tip, 34, 12.0, 2.2)
		game.fx.flash(tip, 6.0, Color(0.75, 0.9, 1.0))
		game.fx.sound("saber_clash_1", tip, 3.0, 0.6, 30.0)
		game.fx.jolt(0.5, tip)

func _ribbon() -> void:            # the bright sweep the blade leaves
	var im: ImmediateMesh = _arc.mesh
	im.clear_surfaces()
	if _tips.size() < 3: return
	_arc.visible = true
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _tips.size():
		var k := float(i) / (_tips.size() - 1)
		im.surface_set_color(Color(1, 1, 1, 0.0)); im.surface_add_vertex(_tips[i][0])
		im.surface_set_color(Color(1, 1, 1, k * k * 0.5)); im.surface_add_vertex(_tips[i][1])
	im.surface_end()

# --- shooting ---------------------------------------------------------------------------------------------------
var _salvo_on := false
func _guns(dt: float) -> void:
	_cool -= dt
	lit = maxf(0.0, lit - dt)
	while not _salvo.is_empty() and _salvo[0][0] <= game.now:
		var s: Array = _salvo.pop_front()
		if driver != null:
			_salvo_on = true
			_shell(s[1], 90.0, 4.0, 90.0, 150.0)
			_salvo_on = false
	if driver == null or not game.live or not driver.up or _cut > 0.0: return
	var p = driver
	if (p.want_fire or (p.auto and p.on_target)) and _cool <= 0.0 and not (p.want_fire and p.weapon == 1 and K.has("b")):
		var a: Array = K.get("a", ["rifle", 0.12, 17.0])
		_cool = a[1]
		_side = -_side
		var from := _mouth(false)
		var to: Vector3 = p.aim_at
		var f := (to - from).normalized()
		f = (f + Vector3(randfn(0, 0.008), randfn(0, 0.008), randfn(0, 0.008))).normalized()
		game.fx.flash(from, 0.5 if a[0] == "rifle" else 0.9, Color(1.0, 0.8, 0.5))
		if a[0] == "rifle" or Engine.get_physics_frames() % 2 == 0: game.fx.sound("rifle_semi_1" if a[0] == "rifle" else ("gunship_gun" if kind == "jet" else "heavy_rifle"), from, -5.0, 1.0 if a[0] != "mini" or kind == "jet" else 1.35, 18.0)
		game.shoot(from, f, from, p.team, p, a[2], self)
		if _body != null: _body.recoil()
	if p.want_fire and p.weapon == 1 and K.has("b") and lit <= 0.0: second()

func second() -> void:
	if lit > 0.0 or driver == null or not K.has("b"): return
	lit = K.b[1]
	match K.b[0]:
		"cannon":
			game.fx.sound("walker_cannon", _mouth(true), 5.0, 1.0, 42.0)
			game.fx.vfx.emit(Vfx.FIRE, _mouth(true), Vector3.ZERO, 1.6, 3.2, 0.8, Color(0.3, 0.28, 0.27, 0.8), 0.4, 0.0, 1.0)
			game.fx.jolt(0.3, global_position)
			_shell(0.0, 150.0, 7.0, 170.0, 430.0)
		"salvo":
			for i in 6: _salvo.append([game.now + i * 0.13, 0.03])
		"missile": _shell(0.0, 130.0, 6.5, 160.0, 380.0)
		"bomb":
			game.fire_rocket(_mouth(true) + Vector3.DOWN * 0.4, (driver.aim_at - _mouth(true)).normalized(), driver.team, driver, 46.0, 6.5, 150.0, 300.0, 9.0)
			game.fx.sound("boost_whoosh", global_position, -4.0, 1.4, 14.0)

func _shell(spread: float, speed: float, r: float, dmg: float, wall: float) -> void:
	_side = -_side
	var from := _mouth(true)
	var f: Vector3 = (driver.aim_at - from).normalized()
	f = (f + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
	game.fire_rocket(from, f, driver.team, driver, speed, r, dmg, wall)

func _mouth(big: bool) -> Vector3:
	match kind:
		"walker":
			if _salvo_on: return _turret.global_transform * Vector3(1.5 * _side, 0.9, -1.4)
			return (_turret.get_child(1) as Node3D).global_transform * Vector3(0, 0, -5.8) if big else _turret.global_transform * Vector3(0, 1.75, -1.9)
		"mech": return _body.muzzle() if not big else global_transform * Vector3(1.2 * _side, 5.9, -0.6)
		"jet": return rig.global_transform * Vector3(0.66 * _side, 1.85, -5.6)
		"bike": return rig.global_transform * Vector3(0.24 * _side, 0.72, -1.4)
		"board": return rig.global_transform * Vector3(0.5 * _side, 0.3, -1.4)
	return rig.global_transform * Vector3(0.7 * _side, K.clear + K.hull.y * 0.7, -K.hull.z * 0.3)

# --- how it looks -----------------------------------------------------------------------------------------------
func _show(dt: float, was: Vector3) -> void:
	for w in _wheels: w.rotate_object_local(Vector3.RIGHT, -sp * dt / 0.42)
	if _turret != null and driver != null:
		var l: Vector3 = to_local(driver.aim_at) - _turret.position
		_turret.rotation.y = rotate_toward(_turret.rotation.y, atan2(-l.x, -l.z), dt * 2.6)
		var gun: Node3D = _turret.get_child(1)
		gun.rotation.x = rotate_toward(gun.rotation.x, clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.35, 0.8), dt * 1.5)
	for l in _legs: l.step(dt)
	if kind == "walker" and not _legs.is_empty():
		rig.position.y = lerpf(rig.position.y, sin(game.now * 1.3) * 0.05 + clampf(velocity.length(), 0, 1) * absf(sin(game.now * 7.0)) * 0.08, 0.2)
	if _body != null:
		_body.speed = sp
		var loc := global_transform.basis.inverse() * velocity
		_body.side_speed = loc.x
		_body.backwards = loc.z > 1.0
		_body.crouch = 0.0 if driver != null else 0.7
		_body.aim = 1.0 if driver != null else 0.0
		if driver != null: _body.aim_pitch = clampf(driver.pitch, -0.7, 0.9)
	if _rider != null and kind == "board" and driver != null: _rider.aim_pitch = clampf(driver.pitch, -0.7, 0.9)
	if K.way != "legs" and global_position.y < 3.0 and velocity.length() > 9.0 and _wash <= 0.0:
		_wash = 0.12
		game.fx.puff(global_position + global_transform.basis.z * K.hull.z * 0.5 + Vector3.UP * 0.3, 1.6, Color(0.55, 0.52, 0.48, 0.4), 1.4, 0.2)

func _look(skin: Material, mesh: MeshInstance3D) -> void:
	var mat: Material = skin if skin != null else _coat(game, maxi(team, 0))
	var add := func(m: Mesh, under: Node3D, at := Transform3D()) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.visibility_range_end = 230.0
		under.add_child(mi)
		mi.transform = at
		return mi
	match kind:
		"car1", "car2", "car3":
			if mesh != null:
				mesh.reparent(rig, false)
				mesh.transform = Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 1.6), Vector3.ZERO)
		"bike":
			if not _mesh.has("bike"): _mesh.bike = [Shapes.bike(), Shapes.wheel()]
			add.call(_mesh.bike[0], rig)
			for z in [-0.98, 0.92]: _wheels.append(add.call(_mesh.bike[1], rig, Transform3D(Basis(), Vector3(0, 0.44, z))))
		"board":
			if not _mesh.has("board"): _mesh.board = Shapes.board()
			add.call(_mesh.board, rig)
		"walker":
			var paint := Army.skin(preload("res://assets/machines/walker.webp"), game, maxi(team, 0), 0.72)
			var n: Node3D = preload("res://assets/machines/walker.scn").instantiate()
			for q in n.get_children(): q.material_override = paint; q.visibility_range_end = 260.0
			var take := func(k: String, under: Node3D) -> MeshInstance3D:
				var q: MeshInstance3D = n.get_node(k)
				n.remove_child(q); q.owner = null
				under.add_child(q)
				return q
			take.call("hull", rig)
			_turret = Node3D.new()
			rig.add_child(_turret)
			_turret.position = n.get_node("turret").position
			var gun_at: Vector3 = n.get_node("barrel").position - _turret.position
			(take.call("turret", _turret) as Node3D).position = Vector3.ZERO
			(take.call("barrel", _turret) as Node3D).position = gun_at
			for i in 4:
				var l := Leg.new()
				var nm: String = ["front_l", "front_r", "back_l", "back_r"][i]
				l.v = self
				l.hip = n.get_node(nm).position
				l.rest = Vector3([-2.0, 2.0, -1.4, 1.4][i], 0, [-1.0, -1.0, 2.35, 2.35][i])
				l.group = [0, 1, 1, 0][i]
				l.a = take.call(nm, self)
				l.start()
				_legs.append(l)
			n.free()
		"mech":
			_body = BodyDriver.new()
			rig.add_child(_body)
			_body.setup(load("res://assets/slim/%s.scn" % ["tan_navy", "orange"][maxi(team, 0)]), 6.4, preload("res://assets/slim/mech_gun_futuristic.scn"), 3.7)
			_body.crouch = 0.7
			for q in _body.model.find_children("*", "MeshInstance3D", true, false):
				var bm = q.get_active_material(0)
				if bm is BaseMaterial3D and bm.albedo_texture != null: q.material_override = Army.skin(bm.albedo_texture, game, maxi(team, 0), 0.5)
			# two swivelling thrusters on its back, and the sword it draws
			for x in [-0.62, 0.62]:
				var f := Flame.make(game, maxi(team, 0), 0.34, 4.6)
				_body.add_child(f)
				flames.append([f, Vector3(x, 4.5, 0.95), 1.75])
			_blade = MeshInstance3D.new()
			_blade.mesh = Shapes.sword()
			_blade.material_override = game.team_skin(maxi(team, 0))
			_body.add_child(_blade)
			_body.blade = _blade
			_blade.visible = false
			_arc = MeshInstance3D.new()
			_arc.mesh = ImmediateMesh.new()
			_arc.top_level = true
			var am := StandardMaterial3D.new()
			am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			am.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			am.cull_mode = BaseMaterial3D.CULL_DISABLED
			am.vertex_color_use_as_albedo = true
			am.albedo_color = (game.colors[maxi(team, 0)][1] as Color).lerp(Color.WHITE, 0.35)
			_arc.material_override = am
			add_child(_arc)
		"jet":
			var n: Node3D = preload("res://assets/machines/gunship.scn").instantiate()
			n.get_child(0).material_override = Army.skin(preload("res://assets/machines/gunship.webp"), game, maxi(team, 0), 0.6)
			rig.add_child(n)
			n.position.y = 0.35
			# the painted-on engine ends are covered by real bells: two big ones that swivel, two small ones that don't
			for q in [[-1.39, 3.01, 3.35, 0.66, 6.8, 1.9], [1.39, 3.01, 3.35, 0.66, 6.8, 1.9], [-1.2, 1.26, 3.95, 0.27, 3.4, 0.5], [1.2, 1.26, 3.95, 0.27, 3.4, 0.5]]:
				var f := Flame.make(game, maxi(team, 0), q[3], q[4])
				rig.add_child(f)
				f.position = Vector3(q[0], q[1], q[2])
				flames.append([f, Vector3(q[0], q[1], q[2]), q[5]])

# one walker leg, cut from the model in one piece: the foot stays planted until the body has moved on, then it steps
class Leg:
	var v: Vehicle
	var hip := Vector3.ZERO
	var rest := Vector3.ZERO
	var group := 0
	var a: Node3D
	var foot := Vector3.ZERO
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var t := 1.0
	var dead := false
	func ground(p: Vector3) -> Vector3:
		var h := v.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.6, p + Vector3.DOWN * 4.0, 1))
		return h.position if not h.is_empty() else p
	func start() -> void:
		foot = v.global_transform * rest
		from = foot; to = foot
		pose()
	func step(dt: float) -> void:
		if dead: return
		var sp := v.velocity.length()
		var want: Vector3 = v.global_transform * rest + v.velocity * 0.13
		if t >= 1.0:
			var busy := v._legs.any(func(l): return l.group != group and l.t < 0.75)
			var off := foot.distance_to(want)
			if off > 4.0 or (off > (0.8 if sp > 0.5 else 0.35) and not busy):
				from = foot; to = ground(want); t = 0.0
		else:
			t = minf(1.0, t + dt * (2.6 + sp * 0.42))
			if t < 0.6 and sp > 1.0: to = to.lerp(Vector3(want.x, to.y, want.z), 0.3)
			foot = from.lerp(to, smoothstep(0.0, 1.0, t)) + Vector3.UP * sin(t * PI) * 0.75
			if t >= 1.0:
				if group == 0: v.game.fx.sound("walker_step", foot, -5.0, 1.0, 14.0)
				v.game.fx.puff(foot + Vector3.UP * 0.15, 1.3, Color(0.55, 0.52, 0.48, 0.45), 0.9, 0.2)
				if v.driver != null: v.game.fx.jolt(0.06, foot)
		pose()
	func pose() -> void:
		# half of the reach comes from the leg swinging at the hip, half from the whole leg sliding on its mount
		var d := v.global_transform.affine_inverse() * foot - rest
		d = Vector3(clampf(d.x, -1.0, 1.0), clampf(d.y, -0.8, 1.1), clampf(d.z, -1.25, 1.25))
		var arm := rest - hip
		var q := Quaternion(arm.normalized(), (arm + d * Vector3(0.5, 0.0, 0.5)).normalized())
		a.transform = Transform3D(Basis(q), hip + Vector3(v.rig.position.x, v.rig.position.y * 0.5, 0) + d * Vector3(0.5, 0.85, 0.5))
