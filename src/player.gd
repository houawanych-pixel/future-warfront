class_name Player
extends CharacterBody3D
# You: first person on foot, in an exosuit. Higher jump, hold jump to hover on the backpack, let it run down to glide.
# the six things you carry, in the order of the number keys. scope: how far it magnifies when you aim
const W := [
	{"name": "RIFLE", "model": "wpn_gunnar_rifle", "len": 0.86, "clip": 30, "spare": 240, "gap": 0.092, "dmg": 25.0, "load": 1.7, "hip": 0.016, "aim": 0.004, "zoom": 46.0, "kick": 0.0045, "snd": ["rifle_semi_1", -5.0, 1.0], "at": Vector3(0.24, -0.25, -0.58), "sight": 0.2},
	{"name": "SNIPER", "model": "wpn_rail_rifle", "flip": true, "len": 1.35, "clip": 5, "spare": 40, "gap": 1.25, "dmg": 120.0, "load": 2.6, "hip": 0.045, "aim": 0.0, "zoom": 9.0, "kick": 0.035, "snd": ["sniper_shot", 2.0, 1.0], "at": Vector3(0.22, -0.24, -0.72), "scope": true, "far": 420.0},
	{"name": "HEAVY GUN", "model": "mech_gun_futuristic", "len": 0.98, "clip": 120, "spare": 360, "gap": 0.05, "dmg": 17.0, "load": 3.6, "hip": 0.026, "aim": 0.014, "zoom": 58.0, "kick": 0.003, "snd": ["heavy_rifle", -5.0, 1.35], "at": Vector3(0.28, -0.36, -0.6), "slow": 0.72, "sight": 0.225},
	{"name": "ROCKET", "model": "wpn_twin_cannon", "flip": true, "len": 1.0, "clip": 4, "spare": 28, "gap": 0.7, "dmg": 0.0, "load": 2.2, "hip": 0.0, "aim": 0.0, "zoom": 46.0, "kick": 0.02, "at": Vector3(0.24, -0.25, -0.58)},
	{"name": "GRENADE", "model": "", "len": 0.0, "clip": 1, "spare": 9, "gap": 0.6, "dmg": 0.0, "load": 0.8, "hip": 0.0, "aim": 0.0, "zoom": 60.0, "kick": 0.0, "at": Vector3(0.2, -0.22, -0.42)},
	{"name": "BINOCULARS", "model": "", "len": 0.0, "clip": 1, "spare": 0, "gap": 0.5, "dmg": 0.0, "load": 0.1, "hip": 0.0, "aim": 0.0, "zoom": 7.0, "kick": 0.0, "at": Vector3(0.0, -0.13, -0.3), "scope": true}]
var game: Node
var last_weapon := 3
var fresh := 0.0               # topping up at a base or a flag you hold
var team := 0
var hp := 100.0
var up := true
var kind := "soldier"
var K := {"h": 1.8, "r": 0.45}
var cam := Camera3D.new()
var gun := Node3D.new()
var guns: Array = []
var sights: Array = []
var weapon := 0
var ammo := []
var spare := []
var reload := 0.0
var fuel := 1.0
var pitch := 0.0
var last_hit := -99.0
var hurt_from := Vector3.ZERO
var want_move := Vector2.ZERO
var want_jump := false
var want_fire := false
var want_sprint := false
var aiming := false
var auto := DisplayServer.is_touchscreen_available()   # shoots by itself when the crosshair is on an enemy
var on_target := false
var _seek := 0.0
var _jumped := false
var _cool := 0.0
var _kick := 0.0
var _bob := 0.0
var _step := 0.0
var _down := 0.0
var _hiss := 0.0
var hit_mark := 0.0
var speed_k := 1.0
var hook := Grapple.new()
var ride: Vehicle = null
var tools := Tools.new()
var aim_at := Vector3.ZERO     # the spot in the world under the crosshair, while riding
var _cs: CollisionShape3D
var _turned := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 8 | 16            # walls, and window glass until it's broken
	hook.me = self
	add_child(hook)
	tools.me = self
	add_child(tools)
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.5
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.38; c.height = 1.8
	cs.shape = c
	cs.position.y = 0.9
	add_child(cs)
	_cs = cs
	add_child(cam)
	cam.position.y = 1.66
	cam.fov = 72.0
	cam.near = 0.04
	cam.far = 700.0
	cam.add_child(gun)
	fill()
	for q in W:
		if q.model == "":
			var mi := MeshInstance3D.new()
			mi.mesh = Shapes.grenade() if q.name == "GRENADE" else Shapes.binoculars()
			mi.material_override = game.team_skin(0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gun.add_child(mi)
			guns.append(mi)
			continue
		var n: Node3D = load("res://assets/slim/%s.scn" % q.model).instantiate()
		var b := BodyDriver.aabb_of(n)
		var h := Node3D.new()
		h.add_child(n)
		var k: float = q.len / b.size.z
		n.transform = Transform3D(Basis(Vector3.UP, 0.0 if q.has("flip") else PI).scaled(Vector3.ONE * k), Vector3.ZERO) * Transform3D(Basis(), -b.get_center())
		for m in n.find_children("*", "GeometryInstance3D", true, false): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if q.has("sight"):              # a holographic sight on the rail; it lines up with your eye when you aim
			var si := MeshInstance3D.new()
			si.mesh = Shapes.sight()
			si.material_override = game.team_skin(0)
			si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			h.add_child(si)
			sights.append(si)
			si.position = Vector3(0, q.sight, 0.02)
		gun.add_child(h)
		guns.append(h)
	swap(0)

func glass() -> bool:         # looking through a scope or the binoculars
	return up and ride == null and aiming and W[weapon].has("scope") and cam.fov < 24.0

func fill() -> void:
	ammo = W.map(func(q): return q.clip)
	spare = W.map(func(q): return q.spare)

func swap(i: int) -> void:
	if i != weapon: last_weapon = weapon
	weapon = i
	aiming = W[i].name == "BINOCULARS"          # they come straight up to your eyes
	reload = 0.0
	for j in guns.size(): guns[j].visible = j == i
	_kick = 1.4

# --- riding: the camera moves out behind the machine and your view aims its guns
func board(v: Vehicle) -> void:
	_cs.disabled = true
	aiming = false
	weapon = 0
	cam.top_level = true
	if v.K.way != "legs": rotation.y = v.rotation.y
	pitch = -0.08
	velocity = Vector3.ZERO
	if hook.state > 0: hook.drop()

func unboard(at: Vector3, v: Vector3) -> void:
	global_position = at
	velocity = v * 0.6
	_cs.disabled = false
	cam.top_level = false
	cam.transform = Transform3D(Basis(), Vector3(0, 1.66, 0))
	swap(0)

func _ride(dt: float) -> void:
	hit_mark = maxf(0.0, hit_mark - dt * 4.0)
	if game.now - last_hit > 5.0: hp = minf(100.0, hp + dt * 14.0)
	global_position = ride.global_position
	velocity = ride.velocity
	_turned += dt
	# on wheels the view swings back behind you when you leave it alone
	if ride.K.way == "wheel" and _turned > 0.9 and absf(ride.sp) > 3.0 and not on_target:
		rotation.y = lerp_angle(rotation.y, ride.rotation.y, 1.0 - exp(-2.6 * dt))
		pitch = lerpf(pitch, -0.1, 1.0 - exp(-1.5 * dt))
	var b := Basis(Vector3.UP, rotation.y) * Basis(Vector3.RIGHT, pitch)
	var far: float = ride.K.cam[0] * (0.62 if aiming else 1.0)
	var pivot: Vector3 = ride.global_position + Vector3.UP * (ride.K.cam[1] + 0.4) + b.x * (2.4 if ride.kind == "mech" else 0.0)     # over the mech's shoulder
	var to := pivot + b.z * far
	var space := get_world_3d().direct_space_state
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(pivot, to, 1))
	if not h.is_empty(): to = h.position + (pivot - to).normalized() * 0.4
	to.y = maxf(to.y, 0.5)
	var s: float = game.fx.shake
	cam.global_transform = Transform3D(b * Basis.from_euler(Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * s * 0.03), to)
	cam.fov = lerpf(cam.fov, 48.0 if aiming else 72.0 + 12.0 * clampf(absf(ride.sp) / ride.K.top, 0.0, 1.0), 1.0 - exp(-6.0 * dt))
	var f := -b.z
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + f * far, to + f * 300.0, 1 | 16, [ride.get_rid()]))
	aim_at = to + f * 300.0 if hit.is_empty() else hit.position
	for u in game.units:
		if u.up and u.team != team:
			var d: float = u.struck(to, f, to.distance_to(aim_at), 0.25)
			if d > far: aim_at = to + f * d
	_seek -= dt
	if _seek <= 0.0:
		_seek = 0.06
		on_target = game.enemy_under(to + f * far, f, team, 130.0, 0.35)

func chest() -> Vector3:
	return ride.chest() if ride != null else global_position + Vector3.UP * 1.2
func _chest() -> Vector3: return global_position + Vector3.UP * 1.2
func eye() -> Vector3: return cam.global_position

func look(d: Vector2) -> void:
	var k := clampf(cam.fov / 80.0, 0.09, 1.0) if aiming else 1.0
	_turned = 0.0
	rotation.y -= d.x * k
	pitch = clampf(pitch - d.y * k, -1.45, 1.45)

func spawn(at: Vector3) -> void:
	global_position = at + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	rotation.y = 0.0 if at.z > 0 else PI
	hp = 100.0; up = true; fuel = 1.0
	fill()
	cam.top_level = false
	cam.transform = Transform3D(Basis(), Vector3(0, 1.66, 0))
	gun.visible = true
	pitch = 0.0

func hurt(d: float, from: Vector3, who = null, _blast := false) -> void:
	if not up: return
	if ride != null and ride.up:
		ride.hurt(d * 0.75, from, who, _blast)
		if not up or ride == null: return
		d *= 0.3 if ride.K.get("open", false) else 0.0
	hp -= d
	last_hit = game.now
	hurt_from = from
	game.fx.shake = maxf(game.fx.shake, 0.18)
	if hp <= 0.0:
		if ride != null: ride.leave()
		up = false
		_down = 0.0
		gun.visible = false
		game.killed(self, who)

func _physics_process(dt: float) -> void:
	if ride != null:
		_ride(dt)
		return
	if not up:
		_down += dt
		cam.position.y = lerpf(cam.position.y, 0.35, 1.0 - exp(-4.0 * dt))
		cam.rotation.z = lerpf(cam.rotation.z, 1.1, 1.0 - exp(-4.0 * dt))
		velocity = Vector3(0, velocity.y - 20 * dt, 0)
		move_and_slide()
		if game.rounds != null and _down > 2.5: _follow(dt)
		elif _down > 5.0 and game.live: spawn(game.spawn_point(team, true))
		return
	if game.now - last_hit > 5.0: hp = minf(100.0, hp + dt * 14.0)
	var m := want_move.limit_length(1.0)
	var dir := (global_transform.basis * Vector3(m.x, 0, m.y))
	var top = (9.0 if want_sprint and m.y < -0.5 and not aiming else 5.6) * (0.6 if aiming else 1.0) * speed_k * W[weapon].get("slow", 1.0)
	var flat := Vector3(velocity.x, 0, velocity.z)
	flat = flat.lerp(dir * top, 1.0 - exp(-(11.0 if is_on_floor() else 3.0) * dt))
	var vy := velocity.y
	var fx: Fx = game.fx
	if is_on_floor():
		fuel = minf(1.0, fuel + dt * 0.9)
		if want_jump and not _jumped:
			vy = 9.6 if not game.tight else 7.2                       # the suit's legs: about four and a half metres
			fx.sound("boost_whoosh", global_position, -10.0, 1.2, 10.0)
			fx.puff(global_position + Vector3.UP * 0.2, 1.2, Color(0.6, 0.57, 0.53, 0.7), 1.4, 0.2)
		if vy < 0.0: vy = -1.0
	else:
		if want_jump and vy < 5.0 and fuel > 0.0 and not game.tight:      # hover pack
			fuel -= dt * 0.42
			vy = move_toward(vy, 4.2, dt * 30.0)
			_hiss -= dt
			if _hiss <= 0.0:
				_hiss = 0.5
				fx.sound("thruster_roar_1", global_position, -16.0, 1.5, 8.0)
		else:
			vy -= 19.0 * dt
			if want_jump and not game.tight: vy = maxf(vy, -3.0)          # glide
	_jumped = want_jump
	var tow = hook.pull(dt)
	velocity = Vector3(flat.x, vy, flat.z) if tow == null else tow
	if hook.state == 2: _break_glass()
	var fall := vy
	var was := is_on_floor()
	move_and_slide()
	if is_on_floor() and not was and fall < -7.0:
		fx.jolt(0.2, global_position)
		fx.sound("HLRTS_SFX_mech_landing", global_position, -16.0, 1.6, 8.0)
	global_position.x = clampf(global_position.x, -Plan.HALF.x, Plan.HALF.x)
	global_position.z = clampf(global_position.z, -Plan.HALF.y, Plan.HALF.y)
	if global_position.y < -5.0: spawn(game.spawn_point(team, true))
	if fresh <= 0.0 and game.can_restock(self):
		fresh = 1.5
		for i in W.size(): spare[i] = mini(W[i].spare, spare[i] + maxi(1, W[i].clip / 2))
	fresh -= dt
	_shoot(dt)
	_view(dt, flat.length())

func _follow(dt: float) -> void:      # out for this round: watch a teammate
	var m = game.units.filter(func(u): return u.up and u.team == team and u.kind != "drone")
	if m.is_empty(): return
	cam.top_level = true
	var b := Basis(Vector3.UP, rotation.y) * Basis(Vector3.RIGHT, pitch)
	var eye_at: Vector3 = m[0].global_position + Vector3.UP * 2.0
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye_at, eye_at + b.z * 4.5, 1))
	cam.global_transform = Transform3D(b, cam.global_position.lerp(eye_at + b.z * 4.5 if h.is_empty() else h.position - b.z * 0.3, 1.0 - exp(-10.0 * dt)))

func _break_glass() -> void:      # swinging in through a window
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest(), chest() + velocity.normalized() * 2.2, 8))
	if not h.is_empty() and h.collider.has_meta("glass"): h.collider.get_meta("glass").smash(h.shape)

func _shoot(dt: float) -> void:
	_cool -= dt
	_seek -= dt
	if _seek <= 0.0:
		_seek = 0.06
		on_target = game.enemy_under(cam.global_position, -cam.global_transform.basis.z, team, W[weapon].get("far", 110.0))
		if aiming and weapon == 5: game.spot(cam)
	if reload > 0.0:
		reload -= dt
		if reload <= 0.0:
			var full: int = W[weapon].clip
			var n := mini(full - ammo[weapon], spare[weapon])
			ammo[weapon] += n; spare[weapon] -= n
		return
	if ammo[weapon] <= 0:
		if spare[weapon] > 0: reload = W[weapon].load
		return
	if weapon == 5: return
	var q: Dictionary = W[weapon]
	if not (want_fire or (auto and on_target and (weapon in [0, 2] or (weapon == 1 and aiming)))) or _cool > 0.0 or not game.live: return
	var from := cam.global_position
	var f := -cam.global_transform.basis.z
	ammo[weapon] -= 1
	_kick = 1.0
	_cool = q.gap
	if weapon == 4:
		game.fx.sound("saber_swing_1", from, -6.0, 1.2, 10.0)
		game.fire_rocket(from + f * 0.6 + Vector3.UP * 0.1, (f + Vector3.UP * 0.16).normalized(), team, self, 27.0, 7.0, 180.0, 240.0, 17.0)
		return
	if weapon == 3:
		game.fire_rocket(from + f * 1.0 + cam.global_transform.basis.x * 0.2, f, team, self)
		return
	var sp: float = (q.aim if aiming else q.hip) + velocity.length() * 0.0011 * (0.3 if q.has("scope") and aiming else 1.0)
	f = (f + cam.global_transform.basis.x * randfn(0, sp) + cam.global_transform.basis.y * randfn(0, sp)).normalized()
	pitch = minf(1.45, pitch + q.kick)
	var muzzle: Vector3 = gun.global_transform * Vector3(0, 0.03, -0.5)
	if weapon != 2 or ammo[2] % 2 == 0: game.fx.sound(q.snd[0], muzzle, q.snd[1], q.snd[2], 18.0 if weapon != 1 else 45.0)
	game.fx.flash(muzzle, 0.34, Color(1.0, 0.8, 0.5))
	if weapon == 1:
		game.fx.flash(muzzle, 1.6, Color(0.7, 0.9, 1.0))
		game.fx.shake = maxf(game.fx.shake, 0.3)
		_kick = 2.6
	game.shoot(from, f, muzzle, team, self, q.dmg, null, q.get("far", 260.0))

func _view(dt: float, sp: float) -> void:
	cam.position.y = lerpf(cam.position.y, 1.66, 1.0 - exp(-12.0 * dt))
	_kick = maxf(0.0, _kick - dt * 7.0)
	for q in sights: q.visible = aiming          # only up when you look through it: it hid what was in front of you
	hit_mark = maxf(0.0, hit_mark - dt * 4.0)
	if is_on_floor(): _bob += dt * sp * 1.25
	_step += dt * sp if is_on_floor() else 0.0
	var a := clampf(sp / 9.0, 0, 1) * (0.2 if aiming else 1.0)
	var s: float = game.fx.shake
	cam.rotation = Vector3(pitch + randf_range(-1, 1) * s * 0.03, randf_range(-1, 1) * s * 0.03, randf_range(-1, 1) * s * 0.03)
	cam.fov = lerpf(cam.fov, W[weapon].zoom if aiming else (78.0 if want_sprint and sp > 7 else 72.0), 1.0 - exp(-12.0 * dt))
	var rest: Vector3 = Vector3(0.0, -W[weapon].get("sight", 0.17), -0.42) if aiming else W[weapon].at
	if reload > 0.0: rest += Vector3(0, -0.16, 0.06)
	rest += Vector3(sin(_bob) * 0.014, -absf(cos(_bob)) * 0.014, 0) * a + Vector3(0, 0, 0.06) * _kick
	gun.position = gun.position.lerp(rest, 1.0 - exp(-18.0 * dt))
	gun.rotation.x = lerpf(gun.rotation.x, (0.5 if reload > 0.0 else 0.0) + _kick * 0.04, 1.0 - exp(-14.0 * dt))
