class_name Rounds
extends Node3D
# The two round games, Counter-Strike rules on this map. One life a round, eight against eight, first side to four.
# Bomb: red carries it to site A or B and guards it for 40 seconds; blue stops them or takes it apart.
# Hostage: red holds three people at the market; blue walks them out to the transit yard.
const NEED := 4
static var SITES := [Vector3(-93, 0, -93), Vector3(93, 0, -31)]
static var HELD := [Vector3(-93, 0, 31)]        # where people are being kept
static var SAFE := Vector3(-93, 0, -93)
static var STARTS := []                          # the tight stages mark every start by hand
var game: Node
var kind := "bomb"
var wins := [0, 0]
var phase := "play"            # play, end
var left := 150.0
var plan := 0                  # the site red goes for this round
var planted := false
var bomb_at := Vector3.ZERO
var bomb_t := 0.0
var carrier = null             # Unit or Player
var work := 0.0                # planting or defusing, in seconds done
var worker = null
var people: Array = []
var saved := 0
var _beep := 0.0
var _case: MeshInstance3D
var line := ""

func begin(g: Node, k: String) -> void:
	game = g; kind = k
	g.world.add_child(self)
	_case = MeshInstance3D.new()
	_case.mesh = Shapes.bomb()
	_case.material_override = g.team_skin(1)
	add_child(_case)
	g.uses.append({"who": self, "r": 3.4, "at": func(): return _spot(), "say": func(): return _say_use(), "go": func(p): _start(p), "ok": func(): return _can(game.player)})
	round_on()

func round_on() -> void:
	phase = "play"; left = 150.0 if Plan.level != "carriers" else 210.0; planted = false; work = 0.0; worker = null; saved = 0; carrier = null
	plan = randi() % 2
	if Plan.level == "carriers" and wins != [0, 0]:       # fresh machines on both ships
		for v in game.vehicles.duplicate():
			if v.driver != null: v.leave()
			if v.team >= 0: v.renew()
	for h in people: h.gone()
	people.clear()
	for u in game.units:
		u.stand(start_at(u.team))
	game.player.ride = null if game.player.ride == null else game.player.ride
	if game.player.ride != null: game.player.ride.leave()
	game.player.spawn(start_at(game.player.team))
	game.player.rotation.y = atan2(-(aim().x - game.player.global_position.x), -(aim().z - game.player.global_position.z))
	if kind == "bomb":
		carrier = game.player if game.player.team == 1 else game.units.filter(func(u): return u.team == 1 and u.kind == "soldier")[0]
		game.say("Round %d" % (wins[0] + wins[1] + 1), Color.WHITE)
	else:
		for i in 3:
			var p := Person.new()
			p.game = game; p.home = self; p.who = i + randi() % 2 * 3
			game.world.add_child(p)
			p.put(HELD[i % HELD.size()] + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * (2.6 if HELD.size() == 1 else 1.0))
			people.append(p)

func aim() -> Vector3: return SITES[plan] if kind == "bomb" else HELD[0]

func start_at(t: int) -> Vector3:
	if not STARTS.is_empty():
		var q: Vector3 = STARTS[t][randi() % STARTS[t].size()]
		return q + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-1.4, 1.4))
	var at: Vector3
	if kind == "bomb": at = Vector3(0, 0, -86) if t == 0 else Vector3(0, 0, 100)
	else: at = Vector3(-62, 0, -125) if t == 0 else HELD[0] + Vector3(20, 0, 32)
	for n in 20:
		var p := at + Vector3(randf_range(-20, 20), 0, randf_range(-5, 5))
		if not game.nav.a.is_point_solid(game.nav.cell(p)): return p
	return at

# where a computer fighter should be heading
func goal(u) -> Vector3:
	if Plan.level == "carriers":
		var i: int = game.units.find(u)
		var ahead: int = 1 if kind == "bomb" else 0           # the side that has to cross
		var s := 1.0 if u.team == 1 else -1.0
		if u.team == ahead and not planted and (u.global_position.z * s > 12.0 or (absf(u.global_position.z) < 22.0 and left > 135.0 and _here(u.team, 24.0) < 0.6)): return Vector3(Carriers.LANES[(i + plan) % 3], 0, 0)      # each takes a lane to the middle first
		if u.team == ahead and not planted and u.global_position.z * s > -84.0 and left > 95.0 and people.all(func(p): return p.lead == null) and _here(u.team, -50.0) < 0.7:
			return Vector3(Carriers.LANES[(i + plan) % 3] + 12.0, 0, s * -74.0)      # then they gather at the foot of the ramps and go up together
		if u.team != ahead and i % 3 == 0 and not planted and people.all(func(p): return p.lead == null): return Vector3(Carriers.LANES[(i / 3) % 3], 0, s * 56.0)      # a few hold the cross streets
	if kind == "bomb":
		if planted: return bomb_at
		if u.team == 1: return SITES[plan] if u == carrier or carrier == null or game.units.find(u) % 3 > 0 else carrier.global_position
		# they watch both sites, and all come running once the attack shows itself
		var seen: bool = game.units.filter(func(q): return q.up and q.team == 1 and q.global_position.distance_to(SITES[plan]) < (62.0 if not game.tight else 34.0)).size() >= 2
		return SITES[plan] if seen else SITES[game.units.find(u) % 2]
	var room: Vector3 = HELD[game.units.find(u) % HELD.size()]
	if u.team == 1: return room if game.units.find(u) % 4 > 0 else (SAFE.lerp(room, 0.55) if not game.tight else HQ_MID())
	for p in people: if p.up and p.lead == u: return SAFE
	var held := people.filter(func(p): return p.up and p.lead == null)
	return held[game.units.find(u) % held.size()].global_position if not held.is_empty() else SAFE

func _here(t: int, line: float) -> float:             # how much of a side is past a line across the lanes
	var mine: Array = game.units.filter(func(q): return q.up and q.team == t)
	var s := 1.0 if t == 1 else -1.0
	return mine.filter(func(q): return q.global_position.z * s < line).size() / maxf(1.0, mine.size())

func HQ_MID() -> Vector3: return Vector3(HELD[0].x - 18.0, 0, 0)      # the hall every way out leads through

# --- your hand on it ------------------------------------------------------------------------------------------
func _spot() -> Vector3:
	var me: Vector3 = game.player.global_position
	if kind == "bomb": return bomb_at + Vector3.UP * 0.4 if planted else me + Vector3.UP
	for p in people: if p.up and p.lead == null and p.global_position.distance_to(me) < 3.4: return p.global_position + Vector3.UP
	return Vector3(0, -99, 0)

func _can(p) -> bool:
	if phase != "play" or not p.up or worker == p: return false
	if kind == "hostage": return p.team == 0
	if planted: return p.team == 0
	return carrier == p and near_site(p.global_position) >= 0

func near_site(p: Vector3) -> int:
	for i in 2: if p.distance_to(SITES[i]) < (9.0 if not game.tight else 7.5): return i
	return -1

func _say_use() -> String:
	if kind == "hostage": return "FOLLOW ME"
	return "DEFUSE" if planted else "PLANT"

func _start(p) -> void:
	if kind == "hostage":
		for q in people:
			if q.up and q.lead == null and q.global_position.distance_to(p.global_position) < 8.0: q.lead = p
		game.fx.sound("GMS_SFX_ui_confirm", p.global_position, -4.0)
		return
	worker = p
	work = 0.0
	game.fx.sound("GMS_SFX_ui_select", p.global_position, -2.0, 0.8)

# --- the round --------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if not game.live: return
	left -= dt
	if phase == "end":
		if left <= 0.0: round_on()
		return
	if kind == "bomb": _bomb(dt)
	else: _hostage(dt)
	if phase != "play": return
	var alive := [0, 0]
	for u in game.units: if u.up: alive[u.team] += 1
	if game.player.up: alive[game.player.team] += 1
	if alive[0] == 0: _won(1, "%s is out" % game.names[0])
	elif alive[1] == 0 and not planted: _won(0, "%s is out" % game.names[1])
	elif left <= 0.0 and not planted: _won(0 if kind == "bomb" else 1, "Time is up")

func _bomb(dt: float) -> void:
	if not planted:
		if carrier != null and not carrier.up:            # it lies where its carrier fell until a teammate reaches it
			bomb_at = carrier.global_position
			carrier = null
			game.say("The bomb is on the ground", game.colors[1][1])
		if carrier == null:
			var near := game.units.filter(func(u): return u.up and u.team == 1 and u.global_position.distance_to(bomb_at) < 2.5) as Array
			if game.player.up and game.player.team == 1 and game.player.global_position.distance_to(bomb_at) < 2.5: near = [game.player]
			if not near.is_empty(): carrier = near[0]
		if carrier is Unit and worker == null and carrier.global_position.distance_to(SITES[plan]) < 6.0:
			worker = carrier
			work = 0.0
	else:
		bomb_t -= dt
		_beep -= dt
		if _beep <= 0.0:
			_beep = clampf(bomb_t * 0.03, 0.1, 1.0)
			game.fx.sound("HLRTS_SFX_bomb_beep", bomb_at, 0.0, 1.0, 22.0)
			game.fx.flash(bomb_at + Vector3.UP * 0.4, 1.0, Color(1.0, 0.25, 0.15))
		if worker == null:
			for u in game.units:
				if u.up and u.team == 0 and u.kind in ["soldier", "robot"] and u.global_position.distance_to(bomb_at) < 2.8:
					worker = u; work = 0.0
					break
		if bomb_t <= 0.0:
			_case.visible = false
			game.blast(bomb_at + Vector3.UP, 16.0, 400.0, 900.0, -1, null)
			game.fx.dust_wall(bomb_at, 18.0)
			_won(1, "The bomb went off")
			return
	if worker != null:
		var where: Vector3 = bomb_at if planted else worker.global_position
		var need := 5.0 if planted else 3.0
		var moved: bool = worker == game.player and (game.player.velocity * Vector3(1, 0, 1)).length() > 1.5 and work > 0.4
		if not worker.up or worker.global_position.distance_to(where) > 3.6 or moved: worker = null; work = 0.0
		else:
			if worker is Unit: worker.hold = 0.3
			work += dt
			if work >= need:
				if planted:
					worker = null
					_won(0, "Bomb defused")
				else:
					planted = true
					bomb_at = worker.global_position * Vector3(1, 0, 1) - worker.global_transform.basis.z * 0.8 + Vector3.UP * maxf(0.0, worker.global_position.y)
					bomb_t = 40.0
					worker = null; work = 0.0; carrier = null
					game.say("The bomb is planted", game.colors[1][1])
					for u in game.units: u._path = PackedVector2Array(); u._flag = -1
	_case.visible = planted or carrier == null
	_case.global_position = bomb_at

func _hostage(_dt: float) -> void:
	_case.visible = false
	for p in people.duplicate():
		if p.lead == null:
			for u in game.units:
				if u.up and u.team == 0 and u.kind == "soldier" and u.global_position.distance_to(p.global_position) < 3.0:
					p.lead = u
					break
		elif not p.lead.up: p.lead = null
		if p.global_position.distance_to(SAFE) < (13.0 if not game.tight else 6.5):
			people.erase(p)
			p.gone(); saved += 1
			game.say("Hostage safe, %d of 3" % saved, game.colors[0][1])
			game.fx.sound("GMS_SFX_ui_confirm", game.player.global_position, -2.0)
	if people.is_empty(): _won(0 if saved > 0 else 1, "%d hostages out" % saved)

func _won(t: int, why: String) -> void:
	phase = "end"
	left = 6.0
	wins[t] += 1
	line = "%s wins the round. %s" % [game.names[t], why]
	game.say(line, game.colors[t][1])
	game.fx.sound("GMS_SFX_ui_confirm", game.player.global_position, 0.0, 0.8)
	if wins[t] >= NEED:
		game.over = t
		game.live = false

func head() -> String:         # the line under the score
	if phase == "end": return line
	var me: int = game.player.team
	if kind == "bomb":
		if planted: return "Bomb %d. %s" % [ceili(bomb_t), "Take it apart" if me == 0 else "Guard it"]
		if me == 0: return "Guard sites A and B"
		return "You have the bomb. Plant it at A or B" if carrier == game.player else "Cover the bomb carrier"
	return "Lead the hostages to the green mark, %d of 3" % saved if me == 0 else "Hold the hostages, %d got out" % saved

# someone being held: stands scared, then follows whoever frees them
class Person:
	extends Node3D
	var game: Node
	var home: Node
	var up := true
	var lead = null
	var who := 0
	var _b := BodyDriver.new()
	var _path := PackedVector2Array()
	var _i := 0
	var _t := 0.0
	func put(at: Vector3) -> void:
		add_child(_b)
		Army.folk(_b, who)
		_b.armed = false
		_b.crouch = 1.0
		global_position = at
	func gone() -> void:
		up = false
		queue_free()
	func _physics_process(dt: float) -> void:
		_b.crouch = 1.0 if lead == null else 0.0
		_b.speed = 0.0
		if lead == null or not is_instance_valid(lead): return
		var d: Vector3 = (lead.global_position - global_position) * Vector3(1, 0, 1)
		if d.length() < 2.6: return
		_t -= dt
		if _t <= 0.0:
			_t = 0.7
			_path = game.nav.path(global_position, lead.global_position)
			_i = 1
		if _i < _path.size():
			var q := Vector3(_path[_i].x - global_position.x, 0, _path[_i].y - global_position.z)
			if q.length() < 0.8: _i += 1
			else: d = q
		var sp := 5.2 if d.length() > 1.0 else 3.5
		global_position += d.normalized() * sp * dt
		if game.nav.high.has(game.nav.cell(global_position)):
			var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 2.0, global_position + Vector3.DOWN * 3.0, 1))
			if not h.is_empty(): global_position.y = move_toward(global_position.y, h.position.y, dt * 6.0)
		else: global_position.y = move_toward(global_position.y, 0.0, dt * 6.0)
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-8.0 * dt))
		_b.speed = sp
