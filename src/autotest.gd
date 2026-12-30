extends Node
# Takes pictures and checks the map plays: run with  -- --test=<what> --out=<folder>
var game: Node
var out := "/tmp/shots"
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = game.opts.get("out", out)
	DirAccess.make_dir_recursive_absolute(out)
	run.call_deferred()
func wait(s: float) -> void: await get_tree().create_timer(s).timeout
func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true   # off while waiting, so runs are quick without a graphics card
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	RenderingServer.render_loop_enabled = false
	print("SHOT ", n)
func cam(at: Vector3, to: Vector3, fov := 65.0) -> Camera3D:
	var c := Camera3D.new()
	add_child(c)
	c.fov = fov
	c.far = 900
	c.look_at_from_position(at, to)
	c.current = true
	return c
func run() -> void:
	RenderingServer.render_loop_enabled = false
	await wait(0.3)
	if has_method(game.opts.test): await call(game.opts.test)
	get_tree().quit()
func look() -> void:
	game.hud.visible = false
	game.player.gun.visible = false
	game.day.speed = 0.0
	for q in ([["night", Vector3(3, 1.7, 150), Vector3(-2, 9, 60), 23.0], ["lamps", Vector3(-6, 1.7, 100), Vector3(12, 4, 60), 0.5], ["power", Vector3(78, 3, 78), Vector3(97, 2, 99), 18.6]] if game.opts.has("few") else [["above", Vector3(150, 190, 300), Vector3(0, 0, 20), 9.5], ["street", Vector3(3, 1.7, 150), Vector3(-2, 9, 60), 9.5], ["plaza", Vector3(-17, 1.7, 24), Vector3(6, 7, -8), 16.8], ["garden", Vector3(112, 2.0, -8), Vector3(88, 3, -36), 10.0],
		["market", Vector3(-76, 1.7, 13), Vector3(-98, 2, 40), 15.0], ["power", Vector3(78, 3, 78), Vector3(97, 2, 99), 18.6], ["night", Vector3(3, 1.7, 150), Vector3(-2, 9, 60), 23.0], ["base", Vector3(30, 9, 232), Vector3(-10, 2, 190), 7.0], ["deck", Vector3(66, 12, 0), Vector3(-20, 10, 0), 12.0]]):
		game.day.hour = q[3]; game.day.apply()
		cam(q[1], q[2])
		await wait(0.25)
		await snap(q[0])
func boom() -> void:
	game.hud.visible = false
	game.player.gun.visible = false
	game.day.speed = 0.0
	game.day.hour = 10.0; game.day.apply()
	var near := func(k: String, p: Vector3):
		var l: Array = game.city.structures.filter(func(s): return s.kind == k and not s.dead)
		l.sort_custom(func(a, b): return a.global_position.distance_to(p) < b.global_position.distance_to(p))
		return l[0]
	var t = near.call("neo_c", Vector3(20, 0, 143))
	print("tower at ", t.global_position)
	cam(Vector3(56, 1.7, 119), Vector3(20, 14, 143), 78)
	for i in 6:
		if not t.dead: game.blast(t.global_position + Vector3(7.5, 7 + i * 2, -3), 6.0, 120, 320, 0, null)
		await wait(0.55)
		if i == 2: await snap("boom_0hit")
	await wait(1.0); await snap("boom_1fall")
	await wait(1.2); await snap("boom_2fall")
	await wait(1.6); await snap("boom_3dust")
	await wait(9.0); await snap("boom_4rest")
	await wait(22.0); await snap("boom_5later")
	var d = near.call("neo_d", Vector3(-22, 0, 78))
	var dp: Vector3 = d.global_position
	cam(dp + Vector3(24, 2.2, 22), dp + Vector3(0, 6, 0), 72)
	for i in 4:
		if not d.dead: game.blast(dp + Vector3(8, 5, 8), 6.0, 120, 320, 0, null)
		await wait(0.3)
	await wait(0.9); await snap("boom_6cave")
	await wait(12.0); await snap("boom_7heap")
	cam(Vector3(-20, 2, 30), Vector3(-14, 9, 0), 72)
	for i in 3: game.blast(Vector3(-20, 8.2, 4), 6.0, 120, 320, 0, null); await wait(0.3)
	await wait(0.6); await snap("boom_8span")
	await wait(9.0); await snap("boom_9span")
	print("solid rubble shapes ", game.world.find_children("*", "Rubble", true, false).size())
func war() -> void:
	game.day.hour = 15.0
	game.opts["touch"] = "1"
	await wait(0.1); await snap("war_0menu")
	game.start(1)
	var p: Player = game.player
	await wait(1.0); await snap("war_1base")
	var t0 := Time.get_ticks_msec(); var n0 := Engine.get_physics_frames()
	await wait(34.0)
	print("ms per tick ", snappedf(float(Time.get_ticks_msec() - t0) / (Engine.get_physics_frames() - n0), 0.01))
	print("flags ", game.owner_of, " tickets ", game.tickets, " up ", game.units.filter(func(u): return u.up).size())
	var best = null; var bn := 0
	for u in game.units:
		if u.up and u.team == 1 and u.kind == "soldier" and u._foe != null: best = u
	for i in 4:
		best = null
		for u in game.units:
			if u.up and u.team == 1 and u.kind == "soldier" and u._foe != null: best = u; if randf() < 0.3: break
		if best != null:
			p.global_position = best.global_position + Vector3(1.5, 0.1, 1.0)
			var d: Vector3 = best._foe.chest() - p.global_position - Vector3.UP * 1.66
			p.rotation.y = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
			p.want_fire = true
			p.hp = 100; p.velocity = Vector3.ZERO
		await wait(0.6); await snap("war_%dfight" % (i + 2))
		p.want_fire = false
		await wait(8.0)
	await wait(40.0)
	print("flags ", game.owner_of, " tickets ", game.tickets, " kills ", game.score, " structures down ", game.city.structures.filter(func(s): return s.dead).size(), " rubble cells ", game.nav.high.size())
	var lost: Array = game.units.filter(func(u): return u.kind == "robot" and not u._lost.is_empty())
	print("robots missing limbs ", lost.size())
	game.day.hour = 22.5
	await wait(3.0); await snap("war_6night")
	var moving: int = game.units.filter(func(u): return u.up and u.vel.length() > 0.5).size()
	print("moving ", moving)
func bots() -> void:
	game.hud.visible = false; game.player.gun.visible = false
	game.day.hour = 10.0; game.day.speed = 0.0
	var i := 0
	for q in [["soldier", 0], ["robot", 0], ["dog", 0], ["drone", 0], ["soldier", 1], ["robot", 1], ["dog", 1], ["drone", 1]]:
		var u := Unit.spawn(game, q[0], q[1], Vector3(-3.4 + i * 1.5, 0, 160))
		game.units.append(u); u.rotation.y = PI * 0.9 
		if q[0] == "drone": u._alt = 2.6; u._mesh.position.y = 2.6
		i += 1
	cam(Vector3(3, 1.7, 166), Vector3(1.5, 1.1, 160), 62)
	await wait(0.5); await snap("bots_0")
	for u in game.units:
		if u.kind == "robot": u.hurt(170, Vector3(0, 1, 170)); 
		if u.kind == "soldier": u.hurt(200, Vector3(0, 1, 170))
	await wait(0.4); await snap("bots_1")
	await wait(3.0); await snap("bots_2")
	# can you walk up the heap a building leaves?
	var s = game.city.structures.filter(func(s): return s.kind == "neo_d")[0]
	for k in 5:
		if not s.dead: game.blast(s.global_position + Vector3(6, 4, 7), 6.0, 0, 320, 0, null)
	await wait(12.0)
	var p: Player = game.player
	p.global_position = s.global_position + Vector3(0, 0.2, 20)
	p.rotation.y = 0.0
	p.want_move = Vector2(0, -1)
	var top := 0.0
	for k in 60:
		p.want_jump = k % 12 < 7
		await wait(0.1); top = maxf(top, p.global_position.y)
	print("over the heap: highest ", snappedf(top, 0.1), " ended at ", p.global_position - s.global_position)
	p.want_jump = true; p.want_move = Vector2.ZERO
	await wait(0.1)
func cover() -> void:
	game.hud.visible = false; game.player.gun.visible = false
	game.day.hour = 17.9; game.day.speed = 0.0; game.day.apply()
	for q in [["robot", 0, -2.6, 20.0], ["soldier", 0, 1.4, 18.6], ["soldier", 0, -4.6, 15.5], ["dog", 0, 3.0, 20.6], ["soldier", 0, 4.4, 14.5]]:
		var u := Unit.spawn(game, q[0], q[1], Vector3(q[2], 0, q[3] + 10)); u.rotation.y = 0.0
		if u._body != null: u._body.speed = 3.4 if q[0] == "soldier" else 0.0; u._body.aim = 1.0
		if u._mesh != null: u._mesh.rotation.y = PI * 0.5
	var c := cam(Vector3(0.6, 1.5, 34.5), Vector3(-0.4, 6.6, 0), 74)
	await wait(0.4)
	for i in 4: game.blast(Vector3(4, 8.5, 3), 6.0, 0, 380, 0, null); await wait(0.25)
	game.blast(Vector3(-19, 12, -40), 7.0, 0, 200, 0, null)
	await wait(0.55); await snap("cover")
func aim() -> void:
	game.start(0)
	for u in game.units: u.set_physics_process(false); u.global_position = Vector3(140, 0, 200)
	var p: Player = game.player
	var e = game.units.filter(func(u): return u.team == 1 and u.kind == "soldier")[0]
	p.global_position = Vector3(0, 0.1, 150); p.rotation.y = 0.0; p.auto = true
	e.global_position = Vector3(6, 0, 125)
	await wait(0.6); print("off target: fired ", 30 - p.ammo[0])
	p.rotation.y = -atan2(6, 25); p.pitch = -0.02
	await wait(1.0); print("on target: fired ", 30 - p.ammo[0], " enemy up ", e.up, " red crosshair ", p.on_target)
	var n: int = p.ammo[0]
	e.stand(Vector3(6, 0, 125)); p.auto = false
	await wait(0.5); print("auto off: fired ", n - p.ammo[0])
func hudpics() -> void:
	game.opts["touch"] = "1"
	game.start(0)
	await wait(24.0)
	game.player.global_position = Vector3(30, 0.1, -48); game.player.rotation.y = -2.4
	await wait(0.3); await snap("hudpics_0")
	game.hud.big = true; game.hud.mark = Plan.FLAGS[1][2]
	var s = game.city.structures[24]
	s.hurt(s.global_position + Vector3(8, 4, 0), 6, 9999)
	await wait(0.4); await snap("hudpics_1")
func measure() -> void:
	var seen := {}
	for s in game.city.structures:
		if s.kind.begins_with("neo") and not seen.has(s.kind):
			seen[s.kind] = 1
			print("M ", s.kind, " ", s.size, " ", Interior.measure(s._whole.mesh, s.S))
func rooms() -> void:
	var p: Player = game.player
	game.day.hour = 10.0; game.day.speed = 0.0
	game.hud.visible = false
	game.live = true
	p.auto = false
	var s: Structure = game.city.structures.filter(func(q): return q.kind == "office" and absf(q.position.x - 23) < 1)[0]
	var put := func(at: Vector3, yaw: float, pt := 0.0):
		p.global_position = s.global_transform * at; p.velocity = Vector3.ZERO; p.rotation.y = s.rotation.y + yaw; p.pitch = pt
	cam(s.global_transform * Vector3(17, 3, 24), s.global_transform * Vector3(0, 7, 0), 70); await wait(0.2); await snap("rooms_0front")
	p.cam.current = true
	put.call(Vector3(0, 0.1, 9), 0.0); await wait(0.4)
	print("front door open: ", s.home.doors.filter(func(d): return d.slide)[0].open)  #, game.use.say.call() if game.use != null else "none"); await snap("rooms_1door")
	p.want_move = Vector2(0, -1); await wait(0.8); print("stopped by the door at z ", s.to_local(p.global_position).z)
	p.want_move = Vector2.ZERO; put.call(Vector3(0, 0.1, 7.5), 0.0); await wait(0.2); await wait(0.5); await snap("rooms_2open")
	p.want_move = Vector2(0, -1); await wait(0.85); print("walked in to z ", s.to_local(p.global_position).z, " y ", p.global_position.y); p.want_move = Vector2.ZERO
	await snap("rooms_3lobby")
	# up the stairs, floor by floor
	put.call(Vector3(-3.6, 0.15, -3.42), PI * 0.5); await wait(0.2); await snap("rooms_4stairs")
	for k in 4:
		var y0: float = k * 3.6
		for leg in [Vector3(-7.9, y0 + 1.8, -3.42), Vector3(-7.9, y0 + 1.8, -4.98), Vector3(-3.7, y0 + 3.6, -4.98), Vector3(-3.7, y0 + 3.6, -3.42)]:
			for n in 200:
				var d: Vector3 = s.global_transform * leg - p.global_position
				if Vector2(d.x, d.z).length() < 0.25: break
				p.rotation.y = atan2(-d.x, -d.z); p.want_move = Vector2(0, -0.6); await get_tree().physics_frame
			p.want_move = Vector2.ZERO
		print("floor ", k + 1, " at height ", snappedf(p.global_position.y, 0.01), " place ", s.to_local(p.global_position).snapped(Vector3.ONE * 0.1))
		if k < 3: p.rotation.y = s.rotation.y + PI + 0.5; p.pitch = 0.0; await wait(0.3); await snap("rooms_5floor%d" % (k + 1))
	put.call(Vector3(2, 14.6, 4.2), PI, -0.2); await wait(0.3); await snap("rooms_6roof")
	# the lift down and up
	put.call(Vector3(-1.5, 0.15, -4.4), PI); await wait(0.3); print("lift: ", game.use.say.call() if game.use != null else "none"); await snap("rooms_7lift")
	for k in 4: game.do_use(); await wait(1.6); game._find_use()
	print("lift took you to ", p.global_position.y, " says ", game.use.say.call() if game.use != null else "none")
	# windows
	put.call(Vector3(-5.0, 3.7, 4.3), PI, -0.15); await wait(0.3); await snap("rooms_8window")
	for k in 2: game.shoot(p.cam.global_position, -p.cam.global_transform.basis.z.rotated(Vector3.UP, 0.05 * k), p.cam.global_position, 0, p, 25.0)
	await wait(0.25); await snap("rooms_9broken")
	print("panes gone: ", s.home._pane.filter(func(q): return not q[2]).size())
	# hook to the roof
	p.global_position = s.global_transform * Vector3(4, 0.1, 22); p.rotation.y = s.rotation.y; p.pitch = atan2(14.0 - 1.66, 16.0); await wait(0.2)
	p.hook.fire(); await wait(0.45); await snap("rooms_91hook"); var top := 0.0
	for k in 40: await wait(0.05); top = maxf(top, p.global_position.y); p.want_move = Vector2(0, -1)
	p.want_move = Vector2.ZERO; print("hook: highest ", top, " now ", s.to_local(p.global_position))
	# blow the front open, then bring it down
	var c := cam(s.global_transform * Vector3(13, 4, 20), s.global_transform * Vector3(0, 6, 0), 70)
	game.blast(s.global_transform * Vector3(5, 5, 6.3), 6.0, 0, 380, 0, null); await wait(5.0); await snap("rooms_92hole")
	for k in 3: game.blast(s.global_transform * Vector3(-4, 6, 6.3), 6.0, 0, 380, 0, null); await wait(0.2)
	await wait(1.2); await snap("rooms_93fall"); await wait(9.0); await snap("rooms_94heap")
	print("uses left ", game.uses.size(), " dead ", s.dead)
func shell() -> void:
	game.hud.visible = false; game.player.gun.visible = false
	game.day.hour = 10.0; game.day.speed = 0.0
	await wait(1.0)
	for q in [["neo_a", 21], ["neo_b", -21], ["neo_deck", -106]]:
		var s = game.city.structures.filter(func(z): return z.kind == q[0] and absf(z.position.x - q[1]) < 1 and z.position.z < -70)[0]
		s.hurt(s.global_position + Vector3(2, 4, s.size.z * 0.5), 6, 300)
		s.hurt(s.global_position + Vector3(-1, 7, s.size.z * 0.5), 6, 200)
		print(q[0], " extras ", s._extra.size(), " parts ", s._parts.size(), " hp ", s.hp, " at ", s.global_position)
		await wait(12.0)
		cam(s.global_position + Vector3(-9, 5, 24), s.global_position + Vector3(0, 5, 0), 75); await wait(0.1); await snap("shell_%s0" % q[0])
		while not s.dead: s.hurt(s.global_position + Vector3(-1, 5, s.size.z * 0.5), 6, 380); await wait(0.6)
		await wait(14.0); await snap("shell_%s1" % q[0])
func garage() -> void:
	game.hud.visible = false; game.player.gun.visible = false
	game.day.hour = 10.0; game.day.speed = 0.0
	var mine: Array = game.vehicles.filter(func(v): return v.team == 0 and v.global_position.z < -195.0)
	for k in ["bike", "board", "walker", "mech", "jet"]:
		var v: Vehicle = mine.filter(func(q): return q.kind == k)[0]
		v.global_position = Vector3(0, 0.0, 26); v.rotation.y = 0.0
		await wait(0.6)
		if k == "walker": for l in v._legs: l.start()
		var r: float = v.K.cam[0] * 0.75
		cam(Vector3(-r * 0.75, r * 0.45 + 0.6, 26 - r * 0.8), Vector3(0, v.K.clear + v.K.hull.y * 0.4, 26), 55); await wait(0.1); await snap("garage_%s0" % k)
		cam(Vector3(r * 0.75, r * 0.45 + 0.6, 26 + r * 0.8), Vector3(0, v.K.clear + v.K.hull.y * 0.4, 26), 55); await snap("garage_%s1" % k)
		v.global_position = Vector3(500, 0, 0)
func drive() -> void:
	game.opts["touch"] = "1"
	game.start(0)
	game.day.hour = 10.0; game.day.speed = 0.0
	for u in game.units: u.set_physics_process(false); u.global_position = Vector3(140, 0, 200)
	var p: Player = game.player
	p.auto = false
	var go := func(k: String, at: Vector3, yaw: float) -> Vehicle:
		var v: Vehicle = game.vehicles.filter(func(q): return q.kind == k and q.team == 0 and q.up)[0]
		v.global_position = at; v.rotation.y = yaw
		p.global_position = at + Vector3(3.4, 0.1, 0); p.velocity = Vector3.ZERO
		await wait(0.3)
		print(k, " prompt ", game.use.say.call() if game.use != null else "none")
		v.enter(p); p.rotation.y = yaw; p.want_move = Vector2.ZERO
		for l in v._legs: l.start()
		await wait(0.3)
		return v
	# a parked street car
	var pr: Dictionary = game.city.props.filter(func(q): return q.has("mesh") and q.body.global_position.distance_to(Vector3(4.8, 0, -80)) < 1.5)[0]
	p.global_position = pr.body.global_position + Vector3(2.6, 0.1, 0); await wait(0.3)
	print("street car prompt ", game.use.say.call() if game.use != null else "none")
	game.do_use(); await wait(0.2)
	var c: Vehicle = p.ride
	var a := c.global_position
	p.want_move = Vector2(0, -1); await wait(2.5); await snap("drive_0car"); print("car went ", a.distance_to(c.global_position), " m, speed ", c.sp, " y ", c.global_position.y)
	p.want_move = Vector2(1, -1); await wait(1.0); await snap("drive_1turn"); p.want_move = Vector2(0, 1); await wait(1.5); print("after brake ", c.sp)
	p.want_move = Vector2.ZERO; await wait(1.5); game.do_use(); await wait(0.3); print("out at ", p.global_position, " riding ", p.ride, " says ", game.use.say.call() if game.use != null else "none")
	var v: Vehicle = await go.call("bike", Vector3(-2, 0, -110), PI)
	p.want_move = Vector2(0, -1); await wait(1.6); await snap("drive_2bike"); p.want_move = Vector2(-0.6, -1); await wait(0.5); await snap("drive_3lean"); print("bike speed ", v.sp); v.leave()
	v = await go.call("board", Vector3(0, 0.5, 40), 0.0)
	p.want_move = Vector2(0, -1); p.pitch = 0.45; await wait(1.8); p.pitch = 0.0; await wait(0.6); await snap("drive_4board"); print("board height ", v.global_position.y)
	p.weapon = 1; p.pitch = -0.4; p.want_fire = true; await wait(0.2); p.want_fire = false; p.weapon = 0; p.want_move = Vector2.ZERO; await wait(0.7); await snap("drive_5bomb"); v.leave(); await wait(2.5); print("jumped off, now at ", p.global_position.y)
	v = await go.call("walker", Vector3(0, 0, 60), 0.0)
	p.want_move = Vector2(0, -1); await wait(2.2); await snap("drive_6walker"); print("walker moved to ", v.global_position, " feet ", v._legs.map(func(l): return snappedf(l.foot.y, 0.1)))
	p.want_move = Vector2.ZERO; var e = game.units.filter(func(u): return u.team == 1 and u.kind == "robot")[0]
	e.global_position = v.global_position + Vector3(4, 0, -26); p.rotation.y = -0.15; p.pitch = -0.12; await wait(1.2); print("on target ", p.on_target); p.auto = true
	for k in 12:
		var d: Vector3 = e.chest() - p.cam.global_position; p.rotation.y = atan2(-d.x, -d.z); p.pitch = asin(d.normalized().y); await wait(0.05)
	await snap("drive_7guns"); await wait(1.0); print("robot health ", e.hp); p.auto = false
	p.rotation.y = 0.35; p.pitch = 0.0; await wait(1.0); v.second(); await wait(0.45); await snap("drive_8cannon"); v.leave()
	v = await go.call("mech", Vector3(0, 0, 90), 0.0)
	p.want_move = Vector2(0, -1); await wait(1.6); await snap("drive_9mech"); p.want_jump = true; await wait(1.0); print("mech height ", v.global_position.y); v.second(); await wait(0.6); await snap("drive_91salvo"); p.want_jump = false; p.want_move = Vector2.ZERO; await wait(2.0); print("mech landed ", v.global_position.y); v.leave()
	v = await go.call("jet", Vector3(0, 0, -200), PI)
	p.want_jump = true; p.want_move = Vector2(0, -1); await wait(1.4); p.want_jump = false; p.pitch = 0.18; await wait(1.6); await snap("drive_92jet"); print("jet at ", v.global_position, " speed ", v.sp)
	p.pitch = -0.1; p.rotation.y += 1.0; await wait(0.6); await snap("drive_93bank"); v.second(); await wait(2.0); print("jet at ", v.global_position)
	v.leave(); await wait(1.0); print("bailed out at ", p.global_position)
	var t: Vehicle = game.vehicles.filter(func(q): return q.kind == "walker" and q.up)[0]
	cam(t.global_position + Vector3(12, 5, 12), t.global_position + Vector3(0, 2, 0)); game.hud.visible = false
	for k in 9: t.hurt(300, Vector3.ZERO, null, true)
	await wait(0.4); await snap("drive_94boom"); await wait(4.0); await snap("drive_95wreck"); print("walker up ", t.up)
func pace() -> void:
	await wait(2.0)
	game.start(0)
	await wait(3.0)
	var t := func(n: String) -> void:
		var t0 := Time.get_ticks_usec(); var n0 := Engine.get_physics_frames()
		await wait(8.0)
		print(n, " ms per tick ", snappedf(float(Time.get_ticks_usec() - t0) / 1000.0 / (Engine.get_physics_frames() - n0), 0.01), " moving vehicles ", game.vehicles.filter(func(v): return v._still <= 1.5).map(func(v): return v.kind))
	await t.call("all")
	for v in game.vehicles: v.process_mode = Node.PROCESS_MODE_DISABLED
	await t.call("no vehicles")
	for s in game.city.structures: if s.home != null: s.home.process_mode = Node.PROCESS_MODE_DISABLED
	await t.call("no rooms")
	game.uses = []
	await t.call("no uses")
	for u in game.units: u.process_mode = Node.PROCESS_MODE_DISABLED
	await t.call("no units")
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	await t.call("no player")
func crash() -> void:          # does driving into buildings cost too much?
	game.start(0)
	for u in game.units: u.process_mode = Node.PROCESS_MODE_DISABLED
	var p: Player = game.player
	for q in [["bike", Vector3(-21, 0, -125), 0.0], ["walker", Vector3(-21, 0, -125), 0.0], ["mech", Vector3(23, 0, -30), 0.0], ["car", null, 0.0]]:
		var v: Vehicle
		if q[0] == "car":
			var pr: Dictionary = game.city.props.filter(func(z): return z.has("mesh"))[0]
			v = Vehicle.put(game, "car1", City.T(-21, -125, 0), 0)
		else: v = game.vehicles.filter(func(z): return z.kind == q[0])[0]; v.global_position = q[1]; v.rotation.y = q[2]
		v.enter(p); p.rotation.y = 0.0; p.want_move = Vector2(0, -1)
		var t0 := Time.get_ticks_usec(); var n0 := Engine.get_physics_frames()
		await wait(4.0)
		print(q[0], " into a wall ms per tick ", snappedf(float(Time.get_ticks_usec() - t0) / 1000.0 / (Engine.get_physics_frames() - n0), 0.01), " at ", v.global_position)
		v.leave()
func icons() -> void:          # side views of the weapons for the cards
	RenderingServer.render_loop_enabled = true
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 256); vp.transparent_bg = true; vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var c := Camera3D.new(); vp.add_child(c); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 0.62; c.look_at_from_position(Vector3(3, 0.5, 0.2), Vector3.ZERO)
	for q in [[Vector3(-40, 60, 0), 1.6], [Vector3(-20, 130, 0), 0.9], [Vector3(30, 90, 0), 0.5]]:
		var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; vp.add_child(l)
	for i in Player.W.size():
		var n: Node3D = game.player.guns[i].duplicate(); vp.add_child(n); n.visible = true; n.transform = Transform3D()
		if i == 5: n.rotation.y = 0.9
		var b := BodyDriver.aabb_of(n) if i < 4 else (n as MeshInstance3D).mesh.get_aabb()
		c.size = maxf(maxf(b.size.z, b.size.x) * 0.54, b.size.y * 1.15)
		for k in 6: await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/w%d.png" % [out, i]); n.free()
	RenderingServer.render_loop_enabled = false
func arms() -> void:
	game.opts["touch"] = "1"
	game.start(0)
	game.day.hour = 10.0; game.day.speed = 0.0
	for u in game.units: u.set_physics_process(false); u.global_position = Vector3(140, 0, 200)
	var p: Player = game.player
	p.auto = false; p.global_position = Vector3(-1.5, 0.1, 172); p.rotation.y = 0.0
	for i in 6:
		p.swap(i); p.aiming = false; await wait(0.7); await snap("arms_%d" % i)
	var foes: Array = game.units.filter(func(u): return u.team == 1 and u.kind == "soldier")
	for i in 5: foes[i].stand(Vector3(-6 + i * 2.2, 0, 107 - i * 2))
	p.swap(5); await wait(0.6); p.rotation.y = 0.01; p.pitch = -0.008; await wait(1.0); await snap("arms_6binos"); print("marked ", foes.filter(func(u): return u.seen > game.now).size())
	p.swap(1); p.aiming = true; await wait(0.6)
	var d: Vector3 = foes[3].chest() + Vector3.UP * 0.2 - p.cam.global_position; p.rotation.y = atan2(-d.x, -d.z); p.pitch = asin(d.normalized().y); await wait(0.3); await snap("arms_7scope")
	print("on target ", p.on_target, " at ", d.length()); p.want_fire = true; await wait(0.1); p.want_fire = false; await wait(0.3); print("sniper hit: up ", foes[3].up, " ammo ", p.ammo[1]); await wait(1.0)
	p.swap(2); p.global_position = Vector3(0, 0.1, 117); p.want_fire = true; p.rotation.y = 0.05; p.pitch = 0; await wait(0.8); await snap("arms_8heavy"); print("heavy fired ", 120 - p.ammo[2]); p.want_fire = false
	foes[3].stand(Vector3(0.6, 0, 101)); p.swap(4); p.global_position = Vector3(foes[3].global_position.x, 0.1, 121); p.rotation.y = 0.0; p.pitch = 0.12; await wait(0.3); p.want_fire = true; await wait(0.05); p.want_fire = false; await wait(1.1); await snap("arms_90nade"); print("grenade left ", p.spare[4], " foes up ", foes.slice(0, 5).filter(func(u): return u.up).size())
	game.hud.pick = true; await wait(0.2); await snap("arms_91cards")
func axes() -> void:
	for n in ["minigun_b", "wpn_rail_rifle", "wpn_gunnar_rifle", "wpn_twin_cannon", "wpn_charge_cannon"]:
		var i: Node3D = load("res://assets/slim/%s.scn" % n).instantiate()
		print(n, " ", BodyDriver.aabb_of(i))
func guns() -> void:
	RenderingServer.render_loop_enabled = true
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 256); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var c := Camera3D.new(); vp.add_child(c); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.look_at_from_position(Vector3(30, 5, 2), Vector3.ZERO)
	for q in [[Vector3(-40, 60, 0), 1.6], [Vector3(-20, 130, 0), 0.9]]:
		var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; vp.add_child(l)
	var j := 0
	for n in ["wpn_gunnar_rifle", "mech_gun_futuristic", "wpn_charge_cannon", "wpn_blue_quad_cannon", "rifle", "HL_Asset_GunBattery", "acmec", "teal"]:
		var i: Node3D = load("res://assets/slim/%s.scn" % n).instantiate()
		var b := BodyDriver.aabb_of(i)
		var h := Node3D.new(); vp.add_child(h); h.add_child(i); i.position = -b.get_center()
		c.size = maxf(b.size.z * 0.55, b.size.y * 1.1)
		for k in 5: await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/guns_%d.png" % [out, j]); h.free(); j += 1
		print(n, b)
	RenderingServer.render_loop_enabled = false
func soak() -> void:           # long battles from the driver's seat, looking for anything thrown to nowhere
	game.fx.light = true
	game.start(0)
	var p: Player = game.player
	var bad := {}
	var kinds := ["car2", "walker", "bike", "car1", "mech", "board", "", ""]
	for round_ in 40:
		var k: String = kinds[round_ % kinds.size()]
		if p.ride != null: p.ride.leave()
		p.hp = 100.0; p.up = true
		var foes: Array = game.units.filter(func(u): return u.up and u.team == 1)
		var at: Vector3 = foes[randi() % foes.size()].global_position + Vector3(randf_range(-25, 25), 0, randf_range(-25, 25))
		var c: Vector2 = game.nav.a.get_point_position(game.nav.free_near(at))
		p.global_position = Vector3(c.x, 0.2, c.y)
		if k != "":
			var v := Vehicle.put(game, k, City.T(c.x, c.y, randf() * 360.0), 0 if not k.begins_with("car") else -1)
			v.enter(p)
		p.auto = true
		for i in 30:
			p.want_move = Vector2(randf_range(-1, 1), randf_range(-1, 0.4)) if randf() < 0.7 else Vector2.ZERO
			p.rotation.y += randf_range(-0.8, 0.8)
			p.want_jump = randf() < 0.3
			if i % 9 == 4: game.blast(p.global_position + Vector3(randf_range(-12, 12), 3, randf_range(-12, 12)), 6, 40, 380, 1, null)
			for f in 12:
				await get_tree().process_frame
				await get_tree().process_frame
				for u in game.units:
					if u._body != null:
						var sk: Skeleton3D = u._body.skel
						for b in sk.get_bone_count():
							if not sk.get_bone_global_pose(b).is_finite():
								var id := "bone %s %s one=%s lost=%s" % [u.kind, sk.get_bone_name(b), u._body._one, u._lost]
								if not bad.has(id) and bad.size() < 20: bad[id] = 1; print("BAD ", id, " ", sk.get_bone_pose(b))
								break
						if u._body._rifle != null and not u._body._rifle.transform.is_finite(): bad["rifle"] = 1
			for n in get_tree().root.find_children("*", "Node3D", true, false):
				var t: Transform3D = n.global_transform
				if not t.is_finite() or t.origin.length() > 1500.0 or (n is VisualInstance3D and not (n is Light3D) and absf(t.basis.determinant()) > 1e6):
					var id := "%s %s < %s < %s" % [n.get_class(), n.name, n.get_parent().get_class(), n.get_parent().get_parent().name]
					if not bad.has(id): bad[id] = 1; print("BAD ", id, " ", t, " round ", round_, " ", k)
	print("soak done, odd things: ", bad.size(), " tickets ", game.tickets)
func thin() -> void:           # the lighter drawing for slow phones must still draw the city
	game.start(0); game.player.auto = false
	game.player.global_position = Vector3(3, 0.1, 150); game.player.rotation.y = 0
	await wait(0.4); await snap("thin_0")
	get_viewport().scaling_3d_scale = 0.7; game.day.env.glow_enabled = false; await wait(0.3); await snap("thin_1glow")
	get_viewport().scaling_3d_scale = 0.45; game.day.sun.shadow_enabled = false; await wait(0.3); await snap("thin_2shadow")
func eyes() -> void:
	game.opts["touch"] = "1"
	game.start(0); game.day.speed = 0.0; game.day.hour = 10.0
	for u in game.units: u.set_physics_process(false); u.global_position = Vector3(140, 0, 200)
	var p: Player = game.player
	p.auto = false; p.global_position = Vector3(-1.5, 0.1, 172); p.rotation.y = -0.1; await wait(0.6); await snap("eyes_0cross")
	var e = game.units.filter(func(u): return u.team == 1 and u.kind == "robot")[0]
	e.stand(p.global_position - p.global_transform.basis.z * 14.0); await wait(0.5); await snap("eyes_1lock")
	p.aiming = true; await wait(0.7); await snap("eyes_2sight"); p.swap(2); p.aiming = true; await wait(0.8); await snap("eyes_3heavy"); p.swap(0)
	game.day.hour = 0.5; await wait(0.3); await snap("eyes_4night")
	p.tools.toggle("light"); await wait(0.3); await snap("eyes_5light")
	p.tools.toggle("laser"); await wait(0.2); await snap("eyes_6laser")
	p.tools.toggle("light"); p.tools.toggle("night"); await wait(0.4); await snap("eyes_7goggles")
func menu() -> void:
	game.opts["touch"] = "1"; await wait(0.3); await snap("menu_0")
	game.hud._menu(game.hud._mode_card(1).get_center()); game.hud._menu(game.hud._swatch(0, 0, 2).get_center()); game.hud._menu(game.hud._swatch(0, 1, 3).get_center()); game.hud._menu(game.hud._swatch(1, 0, 4).get_center()); game.hud._menu(game.hud._swatch(1, 0, 2).get_center())
	await wait(0.2); await snap("menu_1"); print("names ", game.names, " mode ", game.mode)
	game.hud._menu(game.hud._card(1).get_center()); await wait(1.0); await snap("menu_2bomb")
	var r: Rounds = game.rounds
	print("carrier me ", r.carrier == game.player, " units ", game.units.size())
	game.player.global_position = Rounds.SITES[r.plan] + Vector3(2, 0.2, 2); await wait(0.4); print("use ", game.use.say.call() if game.use != null else "none"); game.do_use(); await wait(1.5); await snap("menu_3plant"); await wait(2.2); print("planted ", r.planted, " ", r.head()); await snap("menu_4planted")
	game.player.global_position = Vector3(0, 0.2, 60)
	for i in 60: await wait(1.0); game.player.hp = 100; if r.phase == "end": break
	print("round over: ", r.line, " wins ", r.wins); await snap("menu_5end"); await wait(7.0); print("new round phase ", r.phase, " up ", game.units.filter(func(u): return u.up).size())
	game.picks = [[0, 0], [1, 1]]; game.choose(0, 0, 0)
func hostage() -> void:
	game.opts["touch"] = "1"; game.mode = "hostage"; game.start(0); var r: Rounds = game.rounds
	await wait(1.0); await snap("hostage_0")
	for u in game.units: if u.team == 1: u.set_physics_process(false); u.global_position = Vector3(140, 0, 200)
	game.player.global_position = Rounds.HELD[0] + Vector3(3, 0.2, 3); await wait(0.4); await snap("hostage_1"); print("use ", game.use.say.call() if game.use != null else "none"); game.do_use(); await wait(0.3); print("following ", r.people.filter(func(p): return p.lead != null).size())
	game.player.global_position = Vector3(-124, 0.2, 0); await wait(9.0); await snap("hostage_2"); print("people at ", r.people.map(func(p): return p.global_position.snapped(Vector3.ONE)))
	game.player.global_position = Rounds.SAFE + Vector3(4, 0.2, 4)
	for i in 60: await wait(1.0); if r.phase == "end": break
	print("round over: ", r.line, " wins ", r.wins)
func botround() -> void:
	for m in [game.opts.get("m", "bomb")]:
		game.mode = m; game.start(int(game.opts.get("side", "0"))); var r: Rounds = game.rounds
		game.player.global_position = Vector3(140, 0.2, 200)
		for i in 700:
			await wait(1.0); game.player.hp = 100.0
			game.player.global_position = Vector3(140, 0.2, 200)
			if r.phase == "end" and r.left > 5.0: print("round: ", r.line, " ", r.wins, " time left ")
			if not game.live: break
		print("over ", game.over, " wins ", r.wins)
func trace() -> void:
	game.mode = "bomb"; game.start(0); var r: Rounds = game.rounds
	for i in 26:
		for k in 4: await wait(1.0); game.player.hp = 100.0; game.player.global_position = Vector3(140, 0.2, 200)
		var a: Array = game.units.filter(func(u): return u.up and u.team == 0); var b: Array = game.units.filter(func(u): return u.up and u.team == 1)
		var at: Vector3 = r.bomb_at if r.planted else Rounds.SITES[r.plan]
		print(i * 4, "s blue ", a.size(), " dist ", a.map(func(u): return int(u.global_position.distance_to(at))), " red ", b.size(), " dist ", b.map(func(u): return int(u.global_position.distance_to(at))), " ", r.head(), " worker ", r.worker)
func objs() -> int:
	RenderingServer.render_loop_enabled = true
	for i in 3: await RenderingServer.frame_post_draw
	return RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
func blank() -> void:
	game.fx.light = true
	RenderingServer.render_loop_enabled = true
	var d: Node = load("res://src/demo.gd").new(); d.game = game; add_child(d)
	for i in 4000:
		await wait(0.5)
		var n := RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
		if i % 60 == 0: print("t ", i * 0.5, " objects ", n, " hour ", game.day.clock())
		if n < 3:
			print("BLANK at ", i * 0.5, " ", game.day.clock(), " ride ", game.player.ride, " cam ", game.player.cam.global_transform, " fov ", game.player.cam.fov, " far ", game.player.cam.far, " sun ", game.day.sun.global_transform, " e ", game.day.sun.light_energy)
			d.process_mode = Node.PROCESS_MODE_DISABLED
			var c := cam(Vector3(0, 60, 100), Vector3.ZERO); print("fresh camera sees ", await objs()); c.queue_free(); game.player.cam.current = true
			var stack: Array = [get_tree().root]
			while not stack.is_empty():
				var at: Node = stack.pop_back()
				for ch in at.get_children():
					if ch is Node3D and ch.visible:
						ch.visible = false; var m: int = await objs(); ch.visible = true; await objs()
						if m > 2: print("without ", ch.get_path(), " ", ch.get_class(), " objects ", m); stack = [ch]
					elif not ch is Node3D: stack.append(ch)
			return
func lineup() -> void:         # every model in a folder, side by side:  --dir=/path
	RenderingServer.render_loop_enabled = true
	var vp := SubViewport.new(); vp.size = Vector2i(1920, 1000); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var c := Camera3D.new(); vp.add_child(c); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 6.6; c.position = Vector3(0, 0, 20)
	var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color(0.35, 0.37, 0.4); we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color.WHITE; we.environment.ambient_light_energy = 0.7; vp.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, 30, 0); l.light_energy = 1.3; vp.add_child(l)
	var fs := Array(DirAccess.get_files_at(game.opts.dir)).filter(func(f): return f.ends_with(".glb"))
	fs.sort()
	for i in fs.size():
		var d := GLTFDocument.new(); var s := GLTFState.new()
		if d.append_from_file(str(game.opts.dir) + "/" + fs[i], s) != OK: print("bad ", fs[i]); continue
		var n: Node3D = d.generate_scene(s); vp.add_child(n)
		for ap in n.find_children("*", "AnimationPlayer", true, false): ap.queue_free()
		var b := BodyDriver.aabb_of(n); var k := 1.9 / maxf(b.size.y, b.size.x * 0.8)
		n.scale = Vector3.ONE * k; n.position = Vector3((i % 9) * 1.35 - 5.4, 1.15 - (i / 9) * 2.15, 0) - b.position * Vector3(0, k, 0)
		var t := Label3D.new(); t.text = (fs[i] as String).get_basename(); t.pixel_size = 0.0035; vp.add_child(t); t.position = Vector3((i % 9) * 1.35 - 5.4, 1.08 - (i / 9) * 2.15, 3)
	for k in 6: await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out + "/lineup.png")
	RenderingServer.render_loop_enabled = false

func army() -> void:           # can you see who is who, near and far, day and night?
	game.hud.visible = false; game.player.gun.visible = false
	game.day.speed = 0.0
	game.live = false
	var at := Vector3(4, 0, 128)
	for i in 5: for t in 2:
		var b := BodyDriver.new(); game.world.add_child(b)
		Army.soldier(b, game, t, i)
		b.global_position = at + Vector3(-1.4 - i * 1.15 if t == 0 else 1.4 + i * 1.15, 0, 0); b.rotation.y = PI
		b.aim = float(i % 2)
	for i in 7:
		var b := BodyDriver.new(); game.world.add_child(b); Army.folk(b, i); b.armed = false
		b.global_position = at + Vector3(-3.6 + i * 1.2, 0, -4.0); b.rotation.y = PI
	for q in [["near", 9.0, 10.0, 45.0], ["far", 38.0, 10.0, 65.0], ["night", 22.0, 23.0, 50.0]]:
		game.day.hour = q[2]; game.day.apply()
		cam(at + Vector3(0, 1.8, q[1]), at + Vector3(0, 1.1, 0), q[3])
		await wait(1.0)
		await snap("army_" + q[0])

func towers() -> void:         # each tower by itself, to find pieces that don't belong
	RenderingServer.render_loop_enabled = true
	var vp := SubViewport.new(); vp.size = Vector2i(2000, 1100); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var c := Camera3D.new(); vp.add_child(c); c.far = 900
	var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color(0.5, 0.6, 0.7); we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color.WHITE; we.environment.ambient_light_energy = 0.7; vp.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-35, 30, 0); vp.add_child(l)
	var i := 0
	var had := {}
	for q in game.city.structures:
		if had.has(q.kind) or q.kind == "span": continue
		had[q.kind] = 1
		var m: Mesh = q._whole.mesh
		ResourceSaver.save(m, "/home/claude/tw/%s.res" % q.kind)
		var ff := FileAccess.open("/home/claude/tw/%s.json" % q.kind, FileAccess.WRITE)
		var ar := []
		for s in m.get_surface_count():
			var A := m.surface_get_arrays(s)
			var V: PackedVector3Array = A[0]; var U: PackedVector2Array = A[4]; var I = A[12]
			ar.append({"v": Array(V).map(func(v): return [v.x, v.y, v.z]), "u": Array(U).map(func(v): return [v.x, v.y]), "i": Array(I) if I != null else []})
		ff.store_string(JSON.stringify(ar)); ff.close()
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = game.city.skin(1); vp.add_child(mi)
		var k: float = 46.0 / m.get_aabb().size.y
		k = minf(k, 34.0 / maxf(m.get_aabb().size.x, m.get_aabb().size.z))
		mi.scale = Vector3.ONE * k; mi.position = Vector3((i % 6) * 40.0 - 100.0, -(i / 6) * 60.0, 0); mi.rotation.y = 0.5
		var t := Label3D.new(); t.text = q.kind; t.pixel_size = 0.09; vp.add_child(t); t.position = mi.position + Vector3(0, -4, 20)
		i += 1
	c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 125.0; c.position = Vector3(0, -5, 300)
	for k in 6: await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out + "/towers.png")
	RenderingServer.render_loop_enabled = false

func fly() -> void:            # the new machines: thrust every way, the flames, the sword
	game.opts["touch"] = "1"
	game.start(0)
	game.day.hour = 10.0; game.day.speed = 0.0
	for u in game.units: u.set_physics_process(false); u.global_position = Vector3(140, 0, 200)
	var p: Player = game.player
	p.auto = false
	for k in ["jet", "mech"]:
		var v: Vehicle = game.vehicles.filter(func(q): return q.kind == k and q.team == 0 and q.up)[0]
		v.global_position = Vector3(0, 0.1, 60); v.rotation.y = 0.0
		p.global_position = v.global_position + Vector3(3, 0, 0); await wait(0.2)
		v.enter(p); p.rotation.y = 0.0; p.pitch = -0.05; await wait(0.4)
		var was := v.global_position
		var tell := func(n: String):
			var l: Vector3 = v.global_position - was
			print(k, " ", n, ": forward ", snappedf(-l.z, 0.1), " right ", snappedf(l.x, 0.1), " up ", snappedf(l.y, 0.1)); was = v.global_position
		p.want_move = Vector2.ZERO; p.want_jump = true; await wait(1.6); tell.call("thrust, no stick"); await snap("fly_%s0up" % k)
		p.want_move = Vector2(1, 0); await wait(1.0); tell.call("thrust right"); await snap("fly_%s1side" % k)
		p.want_move = Vector2(0, 1); await wait(1.2); tell.call("thrust back"); await snap("fly_%s2back" % k)
		v.fuel = 1.0; p.want_move = Vector2(0, -1); await wait(1.4); tell.call("thrust ahead"); await snap("fly_%s3ahead" % k)
		p.want_move = Vector2.ZERO; p.want_jump = false
		for i in 3: await wait(1.0); tell.call("off %d s, height %.1f" % [i + 1, v.global_position.y])
		v.leave(); await wait(0.2)
		if k == "mech":
			v.global_position = Vector3(0, 0, 40); v.enter(p); p.rotation.y = 0.0; await wait(0.6)
			var e = game.units.filter(func(u): return u.team == 1 and u.kind == "robot")[0]
			e.global_position = v.global_position + Vector3(1.5, 0, -7.0); await wait(0.2)
			for i in 3:
				v.third(); await wait([0.2, 0.26, 0.42][i]); await snap("fly_sword%d" % i); await wait([0.4, 0.45, 0.8][i])
			print("robot in reach: health ", e.hp, "  blade away ", not v._blade.visible, "  rifle back ", v._body.armed)
			v.leave()
		v.global_position = Vector3(500, 0, 0)

func close() -> void:          # the new machines up close, both colours
	game.hud.visible = false
	game.start(0)
	game.day.hour = 10.0; game.day.speed = 0.0
	var p: Player = game.player
	for u in game.units: u.set_physics_process(false); u.global_position = Vector3(140, 0, 200)
	for t in 2:
		for k in ["walker", "jet", "mech"]:
			var v: Vehicle = game.vehicles.filter(func(q): return q.kind == k and q.team == t and q.up)[0]
			v.global_position = Vector3(0, 0.1, 60); v.rotation.y = 0.0
			await wait(0.3)
			for l in v._legs: l.start()
			if k == "walker":
				cam(Vector3(-7, 4.5, 50), Vector3(0, 2.4, 59), 60); await wait(0.1); await snap("close_%d%s0" % [t, k])
				v.enter(p); p.rotation.y = 0.0; p.want_move = Vector2(0, -1); await wait(1.3)
				cam(v.global_position + Vector3(9, 3.5, 7), v.global_position + Vector3(0, 2.2, 0), 60); await wait(0.03); await snap("close_%d%s1" % [t, k])
			else:
				v.enter(p); p.rotation.y = 0.0; p.want_jump = k == "jet"; p.want_move = Vector2.ZERO
				if k == "jet":
					await wait(0.9); p.want_move = Vector2(0, -1); await wait(0.6)
					cam(v.global_position + Vector3(7, 3, 11), v.global_position + Vector3(0, 1, 1), 60); await wait(0.02); await snap("close_%d%s0" % [t, k])
				else:
					for i in 2: v.third(); await wait(0.3); cam(v.global_position + Vector3(-9 + i * 18, 4, -8), v.global_position + Vector3(0, 3.4, 0), 60); await wait(0.02); await snap("close_%d%s%d" % [t, k, i]); await wait(0.5)
			p.want_jump = false; p.want_move = Vector2.ZERO
			v.leave(); v.global_position = Vector3(500 + t * 40, 0, 0)

func stage() -> void:          # --map=foundry or lab or mesa: walk round it, then let the bots play
	var m: String = {"foundry": "bomb", "lab": "hostage", "carriers": game.opts.get("m", "bomb")}.get(Plan.level, "conquest")
	game.day.speed = 0.0; game.day.hour = 10.0; game.day.apply()
	game.hud.visible = false; game.player.gun.visible = false
	await wait(0.2)
	var spots := []
	if Plan.level == "carriers":
		spots = [[Vector3(-60, 60, -30), Vector3(10, 8, -150)], [Vector3(-56, 22, -122), Vector3(-56, 9, -141)], [Vector3(122, 14, -96), Vector3(40, 10, -146)], [Vector3(-52, 0, -100), Vector3(-90, 9, -128)], [Vector3(-70, 0, 40), Vector3(-70, 5, -120)], [Vector3(0, 0, -50), Vector3(0, 8, -140)], [Vector3(-20, 11, -140), Vector3(-56, 11, -141)], [Vector3(30, 11, -128), Vector3(-30, 14, -158)], [Vector3(-34, 0, -112), Vector3(-30, 4, -145)], [Vector3(70, 0, -56), Vector3(66, 2, 40)], [Vector3(35, 0, -26), Vector3(35, 2, -60)]]
	elif m == "bomb":
		var a: Vector3 = Rounds.SITES[0]; var b: Vector3 = Rounds.SITES[1]
		spots = [[Vector3(-70, 80, 0), Vector3(0, 0, 0)], [Stage.pos(21, 17), Stage.pos(12, 17)], [Stage.pos(9, 11), Stage.pos(17, 12)], [Stage.pos(6, 25), a], [Stage.pos(6, 5), b], [Stage.pos(14, 10), Stage.pos(13, 18)], [Stage.pos(11, 4), Stage.pos(19, 5)], [Stage.pos(5, 14), Stage.pos(12, 15)]]
	elif m == "hostage": spots = [[Vector3(-60, 80, 0), Vector3(0, 0, 0)], [Stage.pos(20, 6), Stage.pos(16, 14)], [Stage.pos(8, 3), Stage.pos(8, 22)], [Stage.pos(5, 1), Stage.pos(2, 6)], [Stage.pos(13, 9), Stage.pos(13, 14)], [Stage.pos(12, 19), Stage.pos(14, 26)], [Stage.pos(9, 14), Stage.pos(3, 14)], [Stage.pos(15, 8), Stage.pos(9, 9)]]
	else: spots = [[Vector3(130, 130, 220), Vector3(0, 0, 0)], [Vector3(4, 0, 120), Vector3(-4, 0, 0)], [Vector3(-60, 0, -80), Vector3(-90, 0, -106)], [Vector3(30, 0, 14), Vector3(0, 0, -30)], [Vector3(70, 0, -40), Vector3(94, 0, -52)], [Vector3(0, 0, 200), Vector3(0, 0, 100)]]
	for i in spots.size():
		cam((spots[i][0] as Vector3) + Vector3.UP * 1.7, (spots[i][1] as Vector3) + Vector3.UP * 1.6, 75); await wait(0.15); await snap("stage_%s%d" % [Plan.level, i])
	print("objects ", game.world.find_children("*", "GeometryInstance3D", true, false).size())
	game.mode = m
	game.hud.visible = true; game.player.gun.visible = true; game.opts["touch"] = "1"
	game.start(0)
	game.player.cam.current = true
	await wait(0.5); await snap("stage_%s8" % Plan.level)
	game.hud._open(true); await wait(0.1); await snap("stage_%s9" % Plan.level); game.hud._open(false)
	if game.opts.has("quick"): return
	if m == "conquest": await wait(60.0); print("flags ", game.owner_of, " tickets ", game.tickets); return
	for k in 300:
		await wait(2.0)
		if game.opts.has("tell") and k % 6 == 0: print(k, " ", game.units.filter(func(u): return u.up).map(func(u): return "%s%d,%d,%d" % ["BR"[u.team], u.global_position.x, u.global_position.y, u.global_position.z]))
		if game.rounds.phase == "end":
			print("round: ", game.rounds.line, " ", game.rounds.wins, " left ", snappedf(game.rounds.left, 1)); await wait(6.5)
			game.player.hurt(500, Vector3.ZERO)
		if game.over >= 0 or game.rounds.wins[0] + game.rounds.wins[1] >= 5: break
	print("score ", game.rounds.wins)

func hull() -> void:           # shoot the side of the ship open and look in
	game.hud.visible = false; game.player.gun.visible = false; game.day.speed = 0.0; game.day.hour = 10.0; game.day.apply()
	var l: Array = game.city.structures.filter(func(q): return q.kind.begins_with("shell") and q.global_position.z < 0 and q.global_position.z > -140)
	l.sort_custom(func(a, b): return absf(a.global_position.x - 52) < absf(b.global_position.x - 52))
	var s = l[0]; print("panel ", s.global_position, " parts ", s._parts.size(), " of ", l.size())
	var c := cam(s.global_position + Vector3(-9, 4, 26), s.global_position + Vector3(0, 4, 0), 70)
	await wait(0.2); await snap("hull_0")
	s.hurt(s.global_position + Vector3(0, 4, 3), 6, 300); await wait(5.0); await snap("hull_1")
	s.hurt(s.global_position + Vector3(2, 4, 3), 6, 900); await wait(9.0); await snap("hull_2")
	c.look_at_from_position(Vector3(35, 2, -128), Vector3(0, 4, -150)); await wait(0.1); await snap("hull_3")
	var w: Array = game.city.structures.filter(func(q): return q.kind == "breach"); var b = w[0]
	c.look_at_from_position(b.global_position + b.global_transform.basis * Vector3(4, 3, 13), b.global_position + Vector3.UP * 2.0); await wait(0.1); await snap("hull_4")
	b.hurt(b.global_position + Vector3.UP * 2, 5, 380); await wait(8.0); await snap("hull_5"); print("wall gone ", b.dead, " way open ", not game.nav.a.is_point_solid(game.nav.cell(b.global_position)))

func feet() -> void:           # draw the walking grid as letters round the blue ship's ramps
	var a = game.nav.a
	for z in range(-128, -44, 2):
		var l := ""
		for x in range(-108, 108, 2):
			var c: Vector2i = game.nav.cell(Vector3(x + 1, 0, z + 1))
			l += "#" if a.is_point_solid(c) else ("^" if game.nav.high.has(c) else ".")
		print("%4d %s" % [z, l])
	var p: PackedVector2Array = game.nav.path(Vector3(4, 0, -146), Vector3(70, 0, 0)); print("path ", p.size(), " ends ", p[p.size() - 1] if p.size() > 0 else "")
