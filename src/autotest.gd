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
