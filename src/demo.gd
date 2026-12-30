extends Node
# Plays by itself so a real phone or computer can be checked from far away: add ?demo=1 to the address.
var game: Node
var _t := 0.0
var _i := 0
func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	game.opts["test"] = "demo"
	game.start(0)
	game.player.auto = true
func _physics_process(dt: float) -> void:
	if not game.live: return
	var p: Player = game.player
	_t -= dt
	if _t <= 0.0:
		_t = 9.0
		_i += 1
		if p.ride != null: p.ride.leave()
		var foes: Array = game.units.filter(func(u): return u.up and u.team == 1)
		if p.up and not foes.is_empty():
			var at: Vector3 = foes[randi() % foes.size()].global_position + Vector3(randf_range(-22, 22), 0, randf_range(-22, 22))
			var c: Vector2 = game.nav.a.get_point_position(game.nav.free_near(at))
			p.global_position = Vector3(c.x, 0.2, c.y)
			var k: String = ["car2", "", "walker", "bike", "", "mech", "board", "jet"][_i % 8]
			if k != "": Vehicle.put(game, k, City.T(c.x, c.y, randf() * 360.0), -1).enter(p)
			for q in ["light", "night", "laser"]: if randf() < 0.3: p.tools.toggle(q)
		p.want_move = Vector2(randf_range(-0.6, 0.6), -1)
	p.rotation.y += sin(game.now * 0.7) * dt * 0.7
	if fmod(game.now, 5.0) < dt: game.blast(p.global_position + Vector3(randf_range(-14, 14), 3, randf_range(-14, 14)), 6, 30, 380, 1, null)
	p.hp = maxf(p.hp, 60.0)
