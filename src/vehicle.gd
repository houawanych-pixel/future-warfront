class_name Vehicle
extends CharacterBody3D
# Everything you can climb into: street cars, the bike, the hover board, the six-legged walker, the mech and the fighter.
# Forward is -z. The body you see hangs under `rig`, which leans and tilts; the hull only turns left and right.
# way: wheel = steer it like a car, legs = walk any direction, board = fly where you look, jet = nose follows your view.
const KINDS := {
	"car1": {"name": "CAR", "way": "wheel", "hull": Vector3(2.5, 1.2, 4.9), "clear": 0.55, "hp": 260.0, "top": 27.0, "acc": 15.0, "turn": 1.9, "cam": [8.0, 2.9], "say": "DRIVE", "loop": "engine_car"},
	"car2": {"name": "VAN", "way": "wheel", "hull": Vector3(2.8, 2.2, 7.7), "clear": 0.6, "hp": 420.0, "top": 20.0, "acc": 9.0, "turn": 1.35, "cam": [11.5, 4.4], "say": "DRIVE", "loop": "engine_car"},
	"car3": {"name": "TANKER", "way": "wheel", "hull": Vector3(2.8, 2.6, 8.2), "clear": 0.6, "hp": 340.0, "top": 17.0, "acc": 7.0, "turn": 1.2, "cam": [12.5, 5.0], "say": "DRIVE", "loop": "engine_car"},
	"bike": {"name": "BIKE", "way": "wheel", "hull": Vector3(0.9, 1.2, 2.5), "clear": 0.45, "hp": 170.0, "top": 38.0, "acc": 22.0, "turn": 2.3, "cam": [5.6, 2.2], "say": "RIDE", "loop": "engine_bike", "open": true, "a": ["mg", 0.1, 15.0], "seat": Vector3(0, 0.42, 0.28)},
	"board": {"name": "GLIDER", "way": "board", "hull": Vector3(1.6, 1.6, 2.0), "clear": 0.3, "hp": 190.0, "top": 26.0, "acc": 3.0, "turn": 5.0, "cam": [6.4, 2.5], "say": "RIDE", "loop": "engine_hover", "open": true, "a": ["mg", 0.1, 15.0], "b": ["bomb", 1.4], "seat": Vector3(0, 0.36, 0.05)},
	"walker": {"name": "WALKER", "way": "legs", "hull": Vector3(4.2, 2.4, 5.2), "clear": 1.9, "hp": 1500.0, "top": 10.0, "acc": 3.0, "turn": 1.6, "cam": [13.5, 6.4], "say": "CLIMB IN", "loop": "engine_car", "a": ["mg", 0.08, 19.0], "b": ["cannon", 2.2]},
	"mech": {"name": "MECH", "way": "legs", "hull": Vector3(2.6, 5.0, 2.4), "clear": 1.4, "hp": 1200.0, "top": 9.5, "acc": 4.0, "turn": 3.0, "cam": [10.5, 6.6], "say": "CLIMB IN", "loop": "engine_hover", "a": ["mini", 0.055, 17.0], "b": ["salvo", 4.0]},
	"jet": {"name": "FIGHTER", "way": "jet", "hull": Vector3(4.0, 1.8, 9.0), "clear": 0.8, "hp": 420.0, "top": 78.0, "acc": 1.2, "turn": 1.7, "cam": [17.0, 4.6], "say": "FLY", "loop": "engine_hover", "a": ["mini", 0.06, 20.0], "b": ["missile", 1.6]}}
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
		_rider.setup(preload("res://assets/slim/future_soldier.scn"), 1.8)
		_rider.paint([Color(0.2, 0.225, 0.25), Color(0.3, 0.255, 0.2)][p.team], Color(0.055, 0.058, 0.062), game.colors[p.team][1])
		_rider.position = K.seat
		if kind == "bike": _rider.loop_clip = "ual_sit"
		else: _rider.crouch = 1.0; _rider.aim = 1.0

func leave() -> void:
	var p = driver
	if p == null: return
	driver = null
	_hum.stop()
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
	var r: float = {"walker": 9.0, "mech": 8.0, "jet": 8.0, "car3": 11.0}.get(kind, 6.0)
	if p != null: p.hurt(200.0 if kind != "bike" and kind != "board" else 60.0, at, who)
	game.blast(at, r, 130.0, 240.0, -1, who)
	if kind in ["walker", "mech"]: game.fx.sound("HLRTS_SFX_mech_destroyed", at, 4.0, 1.0, 40.0)
	game.fx.burn(at - Vector3.UP * 0.6, 40.0, 1.7)
	var w: ShaderMaterial = game.city.skin(4)
	w.set_shader_parameter("soot", 1.0)
	for m in rig.find_children("*", "GeometryInstance3D", true, false): m.material_override = w
	if _body != null: _body.play("ual_death", 0.8, true)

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
			if kind == "mech" and jump and fuel > 0.0 and driver != null:
				fuel -= dt * 0.35
				_vy = move_toward(_vy, 9.0, dt * 34.0)
				if _wash <= 0.0:
					_wash = 0.08
					game.fx.vfx.emit(Vfx.FIRE, global_position + Vector3.UP * 1.2, Vector3.DOWN * 5.0, 0.8, 1.6, 0.4, Color(0.3, 0.3, 0.3, 0.5), 0.0, 0.0, 1.0, 0.0, 100.0)
				velocity.y = _vy
			else:
				_fall(g, dt)
				if global_position.y - g < 0.3: fuel = minf(1.0, fuel + dt * 0.5)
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
			if driver == null: sp = move_toward(sp, 0.0, 20.0 * dt)
			else: sp = clampf(sp - m.y * dt * 26.0, 0.0, top)
			var fast := clampf(sp / 26.0, 0.0, 1.0)
			var out := Vector2(maxf(0.0, absf(global_position.x) - 190.0), maxf(0.0, absf(global_position.z) - 280.0))
			if out.length() > 0.0 and driver != null:        # past the edge of the fight it swings you back round
				view = atan2(global_position.x, global_position.z)
				driver.rotation.y = lerp_angle(driver.rotation.y, view, 1.0 - exp(-1.6 * dt))
			var bend := wrapf(view - rotation.y, -PI, PI)
			rotation.y += clampf(bend, -1.0, 1.0) * K.turn * dt
			rig.rotation.x = lerpf(rig.rotation.x, tilt * fast, 1.0 - exp(-3.0 * dt))
			rig.rotation.z = lerpf(rig.rotation.z, clampf(bend * 1.6, -1.1, 1.1) * fast - m.x * 0.5 * fast, 1.0 - exp(-3.5 * dt))
			var dir := Basis(Vector3.UP, rotation.y) * Basis(Vector3.RIGHT, rig.rotation.x) * Vector3.FORWARD
			var lift := 0.0
			if jump: lift = 14.0
			elif driver == null or sp < 9.0: lift = -5.0 if driver == null else 0.0
			velocity = velocity.lerp(dir * sp + global_transform.basis.x * m.x * 9.0 + Vector3.UP * lift, 1.0 - exp(-3.0 * dt))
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
	_show(dt, was)
	if _hum.playing:
		_hum.pitch_scale = clampf(0.7 + absf(sp) / top * 0.9, 0.5, 2.0) * (0.6 if kind in ["walker", "jet"] else 1.0)
		_hum.volume_db = -14.0 + 6.0 * absf(sp) / top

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

# --- shooting ---------------------------------------------------------------------------------------------------
func _guns(dt: float) -> void:
	_cool -= dt
	lit = maxf(0.0, lit - dt)
	while not _salvo.is_empty() and _salvo[0][0] <= game.now:
		var s: Array = _salvo.pop_front()
		if driver != null: _shell(s[1], 90.0, 4.0, 90.0, 150.0)
	if driver == null or not game.live or not driver.up: return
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
		if a[0] == "rifle" or Engine.get_physics_frames() % 2 == 0: game.fx.sound("rifle_semi_1" if a[0] == "rifle" else "heavy_rifle", from, -5.0, 1.0 if a[0] != "mini" else 1.35, 18.0)
		game.shoot(from, f, from, p.team, p, a[2], self)
		if _body != null: _body.recoil()
	if p.want_fire and p.weapon == 1 and K.has("b") and lit <= 0.0: second()

func second() -> void:
	if lit > 0.0 or driver == null or not K.has("b"): return
	lit = K.b[1]
	match K.b[0]:
		"cannon":
			game.fx.sound("heavy_cannon", _mouth(true), 4.0, 0.9, 40.0)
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
		"walker": return _turret.global_transform * (Vector3(0, 0.25, -4.5) if big else Vector3(0.95, 0.5, -1.9))
		"mech": return _body.muzzle() if not big else global_transform * Vector3(1.2 * _side, 5.9, -0.6)
		"jet": return rig.global_transform * Vector3(1.6 * _side, 1.3, -5.0)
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
	if kind == "jet" and sp > 8.0 and _wash <= 0.0:
		_wash = 0.05
		for s in [-1.0, 1.0]: game.fx.vfx.emit(Vfx.GLOW, rig.global_transform * Vector3(0.7 * s, 1.3, 5.2), velocity * 0.6, 1.3, 0.5, 0.12, Color(0.4, 0.75, 1.0))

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
			if not _mesh.has("walker"): _mesh.walker = [Shapes.walker_body(), Shapes.walker_turret(), Shapes.walker_gun(), Shapes.leg(2.5, 0.46), Shapes.leg(3.3, 0.36)]
			add.call(_mesh.walker[0], rig)
			_turret = Node3D.new()
			rig.add_child(_turret)
			_turret.position = Vector3(0, 4.05, 0.2)
			add.call(_mesh.walker[1], _turret)
			add.call(_mesh.walker[2], _turret, Transform3D(Basis(), Vector3(0, 0.3, -1.1)))
			for i in 6:
				var l := Leg.new()
				l.v = self
				l.side = -1.0 if i % 2 == 0 else 1.0
				l.hip = Vector3(l.side * 1.75, 3.0, (i / 2 - 1) * 1.75)
				l.rest = Vector3(l.side * 4.3, 0, (i / 2 - 1) * 2.9)
				l.group = (i / 2 + i) % 2
				l.a = add.call(_mesh.walker[3], self)
				l.b = add.call(_mesh.walker[4], self)
				l.start()
				_legs.append(l)
		"mech":
			_body = BodyDriver.new()
			rig.add_child(_body)
			_body.setup(load("res://assets/slim/%s.scn" % ["tan_navy", "orange"][maxi(team, 0)]), 6.4, preload("res://assets/slim/mech_gun_futuristic.scn"), 3.7)
			_body.crouch = 0.7
		"jet":
			var n: Node3D = load("res://assets/slim/%s.scn" % ["HL_Unity_Fighter_L3", "HL_Imperium_Fighter_L3"][maxi(team, 0)]).instantiate()
			var b := BodyDriver.aabb_of(n)
			var h := Node3D.new()
			rig.add_child(h)
			h.add_child(n)
			var k := 11.0 / maxf(b.size.z, b.size.x)
			n.transform = Transform3D(Basis().scaled(Vector3.ONE * k), Vector3.ZERO) * Transform3D(Basis(), -b.get_center())
			h.position.y = 0.75 + b.size.y * k * 0.5

# one walker leg: the foot stays planted until the body has moved on, then it swings to the next spot
class Leg:
	var v: Vehicle
	var side := 1.0
	var hip := Vector3.ZERO
	var rest := Vector3.ZERO
	var group := 0
	var a: Node3D
	var b: Node3D
	var foot := Vector3.ZERO
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var t := 1.0
	var dead := false
	static var last := 0
	func ground(p: Vector3) -> Vector3:
		var h := v.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.2, p + Vector3.DOWN * 6.0, 1))
		return h.position if not h.is_empty() else p
	func start() -> void:
		foot = v.global_transform * rest
		from = foot; to = foot
		pose()
	func step(dt: float) -> void:
		if dead: return
		var want: Vector3 = v.global_transform * rest + v.velocity * 0.28
		if t >= 1.0:
			var busy := v._legs.any(func(l): return l.group != group and l.t < 0.7)
			var off := foot.distance_to(want)
			if off > 7.0 or (off > (1.3 if v.velocity.length() > 0.5 else 0.6) and not busy):
				from = foot; to = ground(want); t = 0.0
		else:
			t = minf(1.0, t + dt * (3.2 + v.velocity.length() * 0.22))
			foot = from.lerp(to, smoothstep(0.0, 1.0, t)) + Vector3.UP * sin(t * PI) * 1.1
			if t >= 1.0:
				if side > 0.0 or v.velocity.length() > 5.0: v.game.fx.sound("HLRTS_SFX_mech_landing", foot, -15.0, 1.7, 12.0)
				v.game.fx.puff(foot + Vector3.UP * 0.15, 0.9, Color(0.55, 0.52, 0.48, 0.5), 0.9, 0.2)
				if v.driver != null: v.game.fx.jolt(0.05, foot)
		pose()
	func pose() -> void:
		var h: Vector3 = v.rig.global_transform * hip
		var d := foot - h
		var l := clampf(d.length(), 0.9, 5.7)
		var n := d.normalized()
		var x := (2.5 * 2.5 - 3.3 * 3.3 + l * l) / (2.0 * l)
		var y := sqrt(maxf(0.0, 2.5 * 2.5 - x * x))
		var o: Vector3 = v.global_transform.basis * Vector3(side * 0.55, 1.0, 0)
		o = (o - n * o.dot(n)).normalized()
		var knee := h + n * x + o * y
		a.global_transform = Transform3D(Basis.looking_at((knee - h).normalized(), Vector3.UP if absf((knee - h).normalized().y) < 0.97 else Vector3.RIGHT), h)
		var e := (foot - knee).normalized()
		b.global_transform = Transform3D(Basis.looking_at(e, o if absf(e.dot(o)) < 0.97 else Vector3.UP), knee)
