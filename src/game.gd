extends Node3D
# Future Warfront: the match. Conquest rules: hold flags, bleed the other side's tickets.
const VERSION := "v0.11.0"
const TICKETS := 250
var world := Node3D.new()
var day := DayNight.new()
var fx := Fx.new()
var nav := Nav.new()
var city := City.new()
var player: Player
var hud: Hud
var units: Array = []
var now := 0.0
var live := false
var over := -1
var tickets := [TICKETS, TICKETS]
var rounds: Rounds = null      # set in the bomb and hostage games
var mode := "conquest"
var names := ["BLUE", "RED"]
var picks := [[0, 0], [1, 1]]   # each side's main and second color, as numbers in PAINT
var _bleed := 0.0
# primary, secondary, tracer
var colors := [[Color(0.12, 0.34, 0.72), Color(0.45, 0.85, 1.0), Color(0.4, 0.78, 1.0)], [Color(0.62, 0.08, 0.06), Color(1.0, 0.62, 0.2), Color(1.0, 0.5, 0.25)]]
var hold := [-1.0, -1.0, 0.0, 1.0, 1.0]     # -1 all blue, +1 all red
var owner_of := [-1, -1, -1, -1, -1]
var path_budget := 0
var feed: Array = []
var score := {"kills": 0, "deaths": 0, "flags": 0}
var _team_skins := []
var _rockets: Array = []
var _limbs := {}
var _grid := {}
var _tick := 0.0
var _music := AudioStreamPlayer.new()
var opts := {}
var squad := 8
var tight := false             # a small indoor stage: no flying, no hook, no machines
var maps := {}                 # which map is picked for each kind of game
var bridge: Node = null
var vehicles: Array = []
var uses: Array = []           # things you can open, ride or call: {who, at, r, say, go, ok}
var use = null                 # the one in front of you now

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var q := a.trim_prefix("--").split("=")
		opts[q[0]] = q[1] if q.size() > 1 else "1"
	randomize()
	if opts.has("test"): seed(int(opts.get("seed", "5")))
	if opts.has("map"): Plan.set_level(opts.map)
	nav = Nav.new()
	tight = Plan.staged()
	if not Plan.last.is_empty(): mode = Plan.last[0]; maps = Plan.last[1]
	add_child(world)
	add_child(day)
	add_child(fx)
	day.vfx_mat = fx.vfx._mat
	world.add_child(city)
	city.build(self)
	hold = [0.0, 0.0, 0.0, 0.0, 0.0]
	player = Player.new()
	player.game = self
	world.add_child(player)
	player.spawn(spawn_point(0, true))
	hud = Hud.new()
	hud.game = self
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	add_child(_music)
	_music.volume_db = -14.0
	var cfg := ConfigFile.new()
	if cfg.load("user://warfront.cfg") == OK:
		var was: Array = cfg.get_value("look", "picks", picks)
		if was.size() == 2 and was[0] is Array and was[0][0] != was[1][0] and was.all(func(q): return q.size() == 2 and q[0] in range(8) and q[1] in range(8)): picks = was
	dress()
	if not tight: _garage(); Interior.warm(self)
	var br: Node = load("res://src/bridge.gd").new()
	br.game = self
	add_child(br)
	bridge = br
	if not Plan.go.is_empty():
		mode = Plan.go[0]; maps = Plan.go[2]
		var side: int = Plan.go[1]
		Plan.go = []
		start.call_deferred(side)
	if opts.has("hour"): day.hour = float(opts.hour)
	if opts.has("test"):
		var t: Node = load("res://src/autotest.gd").new()
		t.game = self
		add_child(t)

# the colors a side can wear: [name, main, the bright version for lights, bands and tracers]
const PAINT := [["BLUE", Color(0.12, 0.34, 0.72), Color(0.45, 0.85, 1.0)], ["RED", Color(0.62, 0.08, 0.06), Color(1.0, 0.5, 0.25)], ["GREEN", Color(0.08, 0.42, 0.17), Color(0.45, 1.0, 0.5)],
	["GOLD", Color(0.66, 0.44, 0.05), Color(1.0, 0.84, 0.3)], ["PURPLE", Color(0.36, 0.14, 0.62), Color(0.8, 0.55, 1.0)], ["TEAL", Color(0.03, 0.42, 0.44), Color(0.3, 1.0, 0.92)],
	["WHITE", Color(0.62, 0.65, 0.68), Color(0.95, 0.98, 1.0)], ["BLACK", Color(0.1, 0.11, 0.13), Color(0.62, 0.66, 0.72)]]

func choose(t: int, slot: int, i: int) -> void:
	if slot == 0 and picks[1 - t][0] == i: return          # the two sides can't look the same
	picks[t][slot] = i
	var c := ConfigFile.new()
	c.set_value("look", "picks", picks)
	c.save("user://warfront.cfg")
	dress()

func dress() -> void:
	for t in 2:
		names[t] = PAINT[picks[t][0]][0]
		colors[t] = [PAINT[picks[t][0]][1], PAINT[picks[t][1]][2], PAINT[picks[t][1]][2]]
	for i in _team_skins.size(): _wear(_team_skins[i], i)
	for i in Vehicle._coats.size(): Vehicle._coats[i].set_shader_parameter("accent", colors[i][1])
	Army.dress(self)
	_flags_paint()

func _wear(m: ShaderMaterial, i: int) -> void:
	m.set_shader_parameter("paint", (colors[i][0] as Color).lerp(Color(0.13, 0.14, 0.15), 0.78))
	m.set_shader_parameter("accent", colors[i][1])
	m.set_shader_parameter("wall", (colors[i][0] as Color).lerp(Color(0.42, 0.43, 0.44), 0.85))

func map_for(m: String) -> String:       # the map picked for this kind of game
	var l: Array = Plan.LEVELS[m]
	return l[clampi(maps.get(m, 0), 0, l.size() - 1)][0]

func start(team: int) -> void:
	if not opts.has("test") and map_for(mode) != Plan.level:      # another map: build it, then come straight back here
		Plan.go = [mode, team, maps]
		Plan.set_level(map_for(mode))
		Vehicle._coats = []
		hud.busy = true
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		get_tree().reload_current_scene()
		return
	Plan.last = [mode, maps]
	player.team = team
	if tight: day.speed = 0.12; day.hour = 9.4 if Plan.level == "foundry" else 11.0; day.apply()
	if mode != "conquest":
		live = true
		if Plan.level == "carriers": Carriers.mark(city, mode)
		for t in 2:
			var side := ["soldier", "soldier", "soldier", "soldier", "soldier", "robot", "robot", "robot"] if t == 0 else ["soldier", "soldier", "soldier", "soldier", "soldier", "soldier", "robot", "robot"]
			if Plan.level == "carriers": side.append_array(["soldier", "soldier", "soldier", "robot"])      # a bigger field, a bigger fight
			squad = side.size()
			for k in side.slice(1 if t == team else 0):
				var u := Unit.spawn(self, k, t, spawn_point(t))
				u.rocket = Plan.level == "carriers" and k == "soldier" and units.size() % 3 == 0
				units.append(u)
		rounds = Rounds.new()
		rounds.begin(self, mode)
		_song()
		return
	player.spawn(spawn_point(team, true))
	live = true
	for t in 2:
		for i in (19 if t == team else 20):
			var u := Unit.spawn(self, "soldier", t, spawn_point(t))
			u.rocket = i % 6 == 0
			units.append(u)
		for k in ["robot", "robot", "robot", "dog", "dog", "drone", "drone"]: units.append(Unit.spawn(self, k, t, spawn_point(t)))
	_song()

func _song() -> void:
	_music.stream = load("res://assets/audio/WF_MUSIC_%s.ogg" % Plan.level)       # every map has its own song
	if not _music.finished.is_connected(_music.play): _music.finished.connect(_music.play)
	if _music.stream != null: _music.play()

# what stands ready: each base has a walker, a mech, a fighter, two bikes and two gliders; a few more wait in the city
func _garage() -> void:
	if Plan.level == "carriers": Carriers.garage(self); return
	for t in 2:
		var turn := Transform3D(Basis(Vector3.UP, PI * t), Vector3.ZERO)
		for q in [["bike", 7.0, -205.0], ["bike", 9.5, -205.0], ["board", -7.0, -205.0], ["board", -11.0, -205.0], ["walker", 25.0, -227.0], ["jet", 26.0, -210.0], ["mech", -30.0, -208.0],
			["bike", -82.0, -83.0], ["board", 30.0, -21.0], ["bike", 80.0, -24.0]]:
			var at := turn * City.T(q[1], q[2], 180)
			if absf(q[2]) < 195.0:             # out in the city: the nearest open ground
				var c := nav.a.get_point_position(nav.free_near(at.origin))
				at.origin = Vector3(c.x, 0, c.y)
			Vehicle.put(self, q[0], at, t)

func team_skin(t: int) -> ShaderMaterial:
	if _team_skins.is_empty():
		for i in 2:
			var m := city.skin(1)
			_wear(m, i)
			_team_skins.append(m)
	return _team_skins[t]

func spawn_point(t: int, me := false) -> Vector3:
	var held := []
	for i in 5: if owner_of[i] == t: held.append(i)
	var at: Vector3 = Plan.HQ[t]
	if not held.is_empty() and randf() < (0.55 if not me else 0.0): at = Plan.FLAGS[held[randi() % held.size()]][2]
	for n in 12:
		var a := randf() * TAU
		var p := at + Vector3(cos(a) * randf_range(3, 26 if at.z * at.z > 40000 else 15), 0, sin(a) * randf_range(3, 11))
		if not nav.a.is_point_solid(nav.cell(p)): return p
	return at

func _physics_process(dt: float) -> void:
	now += dt
	path_budget = 3
	_grid.clear()
	for u in units:
		if u.up:
			var c := Vector2i(int(floor(u.global_position.x / 3.0)), int(floor(u.global_position.z / 3.0)))
			if not _grid.has(c): _grid[c] = []
			_grid[c].append(u)
	_fly(dt)
	if not live: return
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25
		if rounds == null: _conquest(0.25)
	if Engine.get_physics_frames() % 6 == 0: _find_use()
	if Engine.get_physics_frames() % 5 == 0: _notice()

# enemies you could see for yourself get a small red mark: one look at a time, a few people per tick
var _look_i := 0
func _notice() -> void:
	if units.is_empty() or not player.up: return
	var from := player.cam.global_position
	var f := -player.cam.global_transform.basis.z
	for k in 5:
		_look_i = (_look_i + 1) % units.size()
		var u = units[_look_i]
		if not u.up or u.team == player.team: continue
		var d: Vector3 = u.chest() - from
		if d.length() < 90.0 and d.normalized().dot(f) > 0.45 and sees(from, u.chest()): u.seen = maxf(u.seen, now + 1.1)

func _find_use() -> void:
	use = null
	if not player.up or not live: return
	if player.ride != null:
		use = {"who": player, "say": func(): return "EXIT", "go": func(_p): if player.ride != null: player.ride.leave()}
		return
	var best := INF
	var me := player.chest()
	var f := -player.cam.global_transform.basis.z
	for u in uses:
		if not is_instance_valid(u.who) or not u.ok.call(): continue
		var d: Vector3 = u.at.call() - me
		if d.length() > u.r: continue
		var s: float = d.length() - d.normalized().dot(f) * 2.0
		if s < best: best = s; use = u

func can_restock(p) -> bool:
	if rounds != null: return false
	if p.global_position.distance_to(Plan.HQ[p.team]) < 45.0: return true
	for i in 5: if owner_of[i] == p.team and p.global_position.distance_to(Plan.FLAGS[i][2]) < 17.0: return true
	return false

func spot(c: Camera3D) -> void:       # everyone you find with the binoculars is marked for your side
	var f := -c.global_transform.basis.z
	for u in units:
		if not u.up or u.team == player.team: continue
		var d: Vector3 = u.chest() - c.global_position
		if d.normalized().dot(f) > 0.9945 and d.length() < 380.0 and sees(c.global_position, u.chest()):
			if u.seen < now: fx.sound("GMS_SFX_ui_select", player.global_position, -8.0, 1.4)
			u.seen = now + 12.0

func do_use() -> void:
	if use != null and is_instance_valid(use.who):
		use.go.call(player)
		_find_use()

func near_units(u: Unit) -> Array:
	return _grid.get(Vector2i(int(floor(u.global_position.x / 3.0)), int(floor(u.global_position.z / 3.0))), []).filter(func(q): return q != u)

func eye_near(p: Vector3, d: float) -> bool:
	return player.cam.global_position.distance_squared_to(p) < d * d

# --- conquest ---------------------------------------------------------------------------------------------------
func _conquest(dt: float) -> void:
	for i in 5:
		var f: Vector3 = Plan.FLAGS[i][2]
		var n := [0, 0]
		for u in units:
			if u.up and u.kind != "drone" and u.global_position.distance_to(f) < 17.0: n[u.team] += 1
		if player.up and (player.global_position - f).length() < 17.0: n[player.team] += 2
		var pull: int = clampi(n[1] - n[0], -4, 4)
		if pull != 0: hold[i] = clampf(hold[i] + pull * dt * 0.035, -1.0, 1.0)
		var was: int = owner_of[i]
		if hold[i] >= 1.0: owner_of[i] = 1
		elif hold[i] <= -1.0: owner_of[i] = 0
		elif (was == 1 and hold[i] <= 0.0) or (was == 0 and hold[i] >= 0.0): owner_of[i] = -1
		if was != owner_of[i] and owner_of[i] >= 0:
			say("%s takes %s %s" % [names[owner_of[i]], Plan.FLAGS[i][0], Plan.FLAGS[i][1]], colors[owner_of[i]][1])
			fx.sound("GMS_SFX_ui_confirm", player.global_position, -4.0)
	_flags_paint()
	_bleed += dt
	if _bleed > 4.0:
		_bleed = 0.0
		var a := owner_of.count(0); var b := owner_of.count(1)
		if a > b and a >= 3: tickets[1] -= 1
		elif b > a and b >= 3: tickets[0] -= 1
	for t in 2:
		if tickets[t] <= 0 and over < 0:
			tickets[t] = 0
			over = 1 - t
			live = false

func _flags_paint() -> void:
	for i in city.ship_tops.size(): city.ship_tops[i].set_shader_parameter("mark", (colors[i][1] as Color).lerp(Color(0.9, 0.7, 0.3), 0.35))
	if city.flags.size() < 5: return
	var fc := PackedVector4Array()
	for i in 5:
		var o: int = owner_of[i]
		var c: Color = Color(0.55, 0.58, 0.6) if o < 0 else colors[o][0]
		var g: Color = Color(0.4, 0.45, 0.5) if o < 0 else colors[o][1]
		city.flags[i].material_override.set_shader_parameter("main", c)
		city.flags[i].material_override.set_shader_parameter("trim", Color(0.2, 0.22, 0.25) if o < 0 else g)
		city.flags[i].position.y = 3.6 + 5.9 * (absf(hold[i]) if o >= 0 or absf(hold[i]) > 0.01 else 1.0)
		fc.append(Vector4(g.r, g.g, g.b, 1))
	city.ground.set_shader_parameter("flag_col", fc)

func pick_flag(u: Unit) -> int:
	var best := 0; var bs := -INF
	for i in 5:
		var s := -u.global_position.distance_to(Plan.FLAGS[i][2]) * 0.012 + randf() * 1.7
		if owner_of[i] == u.team: s -= 1.3
		if s > bs: bs = s; best = i
	return best

func flag_done(i: int, t: int, u: Unit) -> bool:
	return owner_of[i] == t and absf(hold[i]) >= 1.0 and u.global_position.distance_to(Plan.FLAGS[i][2]) < 16.0 and randf() < 0.12

func killed(who, by) -> void:
	if rounds == null: tickets[who.team] = maxi(0, tickets[who.team] - (1 if who.kind != "drone" and who.kind != "dog" else 0))
	if by == player and who != player:
		score.kills += 1
		say("You took out a %s %s" % [(names[who.team] as String).to_lower(), who.kind], colors[player.team][1])
	if who == player:
		score.deaths += 1
		say("You were taken out" + (" by a %s" % by.kind if by != null and by != player else ""), Color(1, 0.5, 0.4))

func say(t: String, c: Color) -> void:
	feed.push_front([t, c, now])
	if feed.size() > 5: feed.pop_back()

# --- seeing and shooting ----------------------------------------------------------------------------------------
func sees(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

func find_foe(u: Unit):
	var list := []
	var r: float = u.K.range * (1.0 - 0.3 * day.night)      # the dark shortens everyone's sight
	for q in units:
		if q.up and q.team != u.team:
			var d: float = u.global_position.distance_squared_to(q.global_position)
			if d < r * r: list.append([d, q])
	if player.up and player.team != u.team:
		var d := u.global_position.distance_squared_to(player.global_position)
		if d < r * r: list.append([d, player])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(3, list.size()):
		if sees(u.eye(), list[i][1].chest()): return list[i][1]
	return null

func wall_by(p: Vector3):       # the building someone is using for cover
	for s in city.structures:
		if not s.dead and s.hp < 5000.0 and s.kind != "span" and s.gap(p) < 9.0: return s
	return null

func enemy_under(from: Vector3, dir: Vector3, team: int, far: float, spare := 0.12) -> bool:
	for u in units:
		if u.up and u.team != team:
			var d: float = u.struck(from, dir, far, spare)
			if d >= 0.0 and sees(from, from + dir * maxf(0.0, d - 0.5)): return true
	return false

func shoot(from: Vector3, dir: Vector3, muzzle: Vector3, team: int, who, dmg: float, not_me = null, far := 260.0) -> void:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * far, 29)
	var mine = not_me if not_me != null else who
	if mine is CollisionObject3D: q.exclude = [mine.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	for i in 4:                       # windows break and the shot carries on
		if hit.is_empty() or not hit.collider.has_meta("glass"): break
		hit.collider.get_meta("glass").smash(hit.shape)
		q.from = hit.position + dir * 0.12
		hit = get_world_3d().direct_space_state.intersect_ray(q)
	var d := far if hit.is_empty() else from.distance_to(hit.position)
	var best = null
	for u in units:
		if u.up and u.team != team:
			var k: float = u.struck(from, dir, d)
			if k >= 0.0 and k < d: d = k; best = u
	var end := from + dir * d
	fx.tracer(muzzle, end, colors[team][2])
	if best != null:
		var head: bool = best.kind == "soldier" and end.y > best.global_position.y + 1.52
		best.hurt(dmg * (2.2 if head else 1.0), from, who)
		if who == player: player.hit_mark = 1.0
	elif not hit.is_empty():
		fx.hit(end, hit.normal)
		if hit.collider is Vehicle:
			hit.collider.hurt(dmg, from, who)
			if who == player: player.hit_mark = 1.0
		for p in city.props:
			if p.body == hit.collider: _prop_hurt(p, dmg, team, who)

func fire_rocket(from: Vector3, dir: Vector3, team: int, who, speed := 78.0, r := 6.0, dmg := 120.0, wall := 380.0, drop := 2.0) -> void:
	fx.sound("missile_launch", from, 0.0, 1.0, 24.0)
	fx.flash(from, 1.6, Color(1.0, 0.8, 0.5))
	_rockets.append({"p": from, "v": dir * speed, "r": r, "dmg": dmg, "wall": wall, "drop": drop, "t": 0.0, "team": team, "who": who, "last": from})

func _fly(dt: float) -> void:
	for i in range(_rockets.size() - 1, -1, -1):
		var r: Dictionary = _rockets[i]
		r.t += dt
		r.v.y -= r.drop * dt
		var to: Vector3 = r.p + r.v * dt
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(r.p, to, 29, [r.who.ride.get_rid()] if r.who == player and player.ride != null else []))
		if not hit.is_empty() and hit.collider.has_meta("glass"):
			hit.collider.get_meta("glass").smash(hit.shape)
			hit = {}
		var bang: bool = not hit.is_empty() or r.t > 4.5
		if not bang:
			for u in units:
				if u.up and u.team != r.team and u.chest().distance_to(to) < 1.2: bang = true
		if bang:
			var at: Vector3 = to if hit.is_empty() else hit.position + hit.normal * 0.3
			_rockets.remove_at(i)
			blast(at, r.r, r.dmg, r.wall, r.team, r.who)
			continue
		r.p = to
		if r.last.distance_to(to) > 3.0:
			fx.vfx.emit(Vfx.TRAIL, (r.last + to) * 0.5, to - r.last, 0.35, 1.1, 2.6, Color(0.8, 0.79, 0.78, 0.6), 0.15)
			fx.flash(to, 0.9, Color(1.0, 0.7, 0.35))
			r.last = to

func blast(at: Vector3, r: float, dmg: float, wall: float, team: int, who) -> void:
	fx.explosion(at, r)
	for u in units.duplicate():
		if u.up and (u.team != team or team < 0):
			var d: float = u.chest().distance_to(at)
			if d < r:
				u.hurt(dmg * (1.15 - d / r), at, who, true)
				if who == player: player.hit_mark = 1.0
	for v in vehicles.duplicate():
		if v.up:
			var d: float = maxf(0.0, v.chest().distance_to(at) - v.K.hull.x * 0.5)
			if d < r and not (v.driver != null and v.driver.team == team and who != v.driver): v.hurt(dmg * 1.6 * (1.1 - d / r), at, who, true)
	if player.up and player.ride == null:
		var d := player.chest().distance_to(at)
		if d < r and (player.team != team or who == player): player.hurt(dmg * (1.0 - d / r) * 0.75, at, who, true)
	for s in city.structures.duplicate():
		if not s.dead and s.gap(at) < 1.6: s.hurt(at, r, wall)
	for p in city.props.duplicate():
		if p.hp > 0.0 and p.body.global_position.distance_to(at) < r + 1.5: _prop_hurt(p, dmg, team, who)

func knock(from_s, at: Vector3, r: float, dmg: float) -> void:     # something big fell on its neighbours
	for s in city.structures.duplicate():
		if s != from_s and not s.dead and s.gap(at) < r: s.hurt(at + Vector3.UP * 4.0, 8.0, dmg)
	crush(at, r, 200.0)

func crush(at: Vector3, r: float, dmg: float) -> void:
	for u in units.duplicate():
		if u.up and u.chest().distance_to(at) < r: u.hurt(dmg, at, null, true)
	if player.up and player.chest().distance_to(at) < r: player.hurt(dmg * 0.4, at, null, true)

func _prop_hurt(p: Dictionary, dmg: float, team: int, who) -> void:
	if p.hp <= 0.0: return
	p.hp -= dmg
	if p.hp > 0.0: return
	var at: Vector3 = p.body.global_position + Vector3.UP * 0.8
	get_tree().create_timer(randf_range(0.05, 0.25)).timeout.connect(func():
		blast(at, p.r, p.dmg, 220.0, team, who)
		fx.burn(at - Vector3.UP * 0.5, 45.0, 1.6)
		if p.has("mesh"):
			var m: MeshInstance3D = p.mesh
			var w := city.skin(4)
			w.set_shader_parameter("soot", 1.0)
			m.material_override = w
			var t := create_tween()
			t.tween_property(p.body, "position:y", 1.6, 0.22).set_ease(Tween.EASE_OUT)
			t.tween_property(p.body, "position:y", 0.0, 0.25).set_ease(Tween.EASE_IN)
			t.parallel().tween_property(m, "rotation", Vector3(randf_range(-0.12, 0.12), randf_range(-0.3, 0.3), randf_range(-0.1, 0.1)), 0.4))

func ash(at: Vector3, r: float, k: float) -> void: city.stain(at, r, k)

func fell(s: Structure) -> void:
	if s.kind != "span": city.shade(s.transform, Vector2(s.size.x, s.size.z), 5.5, 1.0, false)
	if s.kind == "span":
		for b in city.deck.duplicate():
			if absf(b.global_position.x - s.global_position.x) < 10.5:
				city.deck.erase(b)
				var t := create_tween()
				t.tween_property(b, "position:y", 0.3, 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				t.parallel().tween_property(b, "rotation", b.rotation + Vector3(randf_range(-0.4, 0.4), 0.3, randf_range(-0.4, 0.4)), 1.1)
	say("Skyway down" if s.kind == "span" else "Building down", Color(0.95, 0.85, 0.6))

# a robot's arm or leg, cut out of its own model once and thrown
func fly_limb(u: Unit, bone: String, at: Vector3, push: Vector3) -> void:
	if not _limbs.has(bone): _limbs[bone] = _cut_limb(u, bone)
	var q: Array = _limbs[bone]
	if q.is_empty(): return
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = 4.0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = (q[0] as Mesh).get_aabb().size * u._body.k_model * 0.8
	cs.shape = bx
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = q[0]
	mi.material_override = u._body.model.find_children("*", "MeshInstance3D", true, false)[0].get_active_material(0)
	mi.scale = Vector3.ONE * u._body.k_model
	b.add_child(mi)
	world.add_child(b)
	b.global_position = at
	b.rotation = u.global_rotation
	b.linear_velocity = push + Vector3.UP * randf_range(2.5, 5.0)
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	get_tree().create_timer(60.0).timeout.connect(b.queue_free)

func _cut_limb(u: Unit, bone: String) -> Array:
	var sk: Skeleton3D = u._body.skel
	var root: int = u._body.drv.idx[bone]
	var mine := {root: true}
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		if mine.has(p): mine[i] = true
	var mi: MeshInstance3D = u._body.model.find_children("*", "MeshInstance3D", true, false)[0]
	var a := mi.mesh.surface_get_arrays(0)
	var bones = a[Mesh.ARRAY_BONES]; var w = a[Mesh.ARRAY_WEIGHTS]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if bones == null: return []
	var per: int = bones.size() / v.size()
	var skin := mi.skin
	var is_mine := func(i: int) -> bool:
		var s := 0.0
		for j in per:
			var bi: int = bones[i * per + j]
			if skin != null:
				var nb := skin.get_bind_bone(bi)
				bi = nb if nb >= 0 else sk.find_bone(skin.get_bind_name(bi))
			if mine.has(bi): s += w[i * per + j]
		return s > 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var mid := Vector3.ZERO; var n := 0
	var keep := []
	for t in range(0, ix.size(), 3):
		if is_mine.call(ix[t]) and is_mine.call(ix[t + 1]): keep.append_array([ix[t], ix[t + 1], ix[t + 2]])
	for i in keep: mid += v[i]; n += 1
	if n == 0: return []
	mid /= n
	for i in keep:
		st.set_normal(a[Mesh.ARRAY_NORMAL][i])
		st.set_uv(a[Mesh.ARRAY_TEX_UV][i])
		st.add_vertex(v[i] - mid)
	return [st.commit()]
