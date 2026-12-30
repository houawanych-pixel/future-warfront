class_name Rooms
extends Node3D
# The living parts of a building with an inside: glass that breaks, doors that open, a lift that runs.
var game: Node
var house: Structure
var glass := StaticBody3D.new()
var panes: MultiMeshInstance3D
var _pane: Array = []           # [shape, local centre, whole?]
var doors: Array = []
var cab := AnimatableBody3D.new()
var lift_to := 0.0
var _humming := 0.0
static var _gm: ShaderMaterial

func setup(g: Node, s: Structure) -> void:
	game = g; house = s
	s.add_child(self)
	var o: Dictionary = s.bag
	# all the windows of a building are drawn together; each can go on its own
	glass.collision_layer = 8
	glass.collision_mask = 0
	glass.set_meta("glass", self)
	add_child(glass)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	mm.mesh = q
	mm.instance_count = o.glass.size()
	for i in o.glass.size():
		var w: Array = o.glass[i]
		mm.set_instance_transform(i, Transform3D((w[1] as Basis) * Basis.from_scale(Vector3(w[2].x, w[2].y, 1.0)), w[0]))
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(w[2].x, w[2].y, 0.08)
		c.shape = b
		glass.add_child(c)
		c.transform = Transform3D(w[1], w[0])
		_pane.append([c, w[0], true, w[2]])
	if _gm == null:
		_gm = ShaderMaterial.new()
		_gm.shader = preload("res://shaders/glass.gdshader")
	panes = MultiMeshInstance3D.new()
	panes.multimesh = mm
	panes.material_override = _gm
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panes.visibility_range_end = 140.0
	add_child(panes)
	for d in o.doors: _door(d)
	_lift()

func _door(d: Dictionary) -> void:
	var e := {"open": false, "k": 0.0, "slide": d.slide, "leaves": [], "at": d.at}
	var n := 2 if d.slide else 1
	for i in n:
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_layer = 1
		b.collision_mask = 0
		add_child(b)
		var w := 1.5 if d.slide else 1.12
		var h := 2.68 if d.slide else 2.22
		var g := Geo.new()
		if d.slide:      # a metal frame with glass in it
			for r in [[-w * 0.5, -w * 0.5 + 0.09, 0.0, h], [w * 0.5 - 0.09, w * 0.5, 0.0, h], [-w * 0.5, w * 0.5, 0.0, 0.16], [-w * 0.5, w * 0.5, h - 0.1, h], [-w * 0.5, w * 0.5, 1.0, 1.06]]:
				g.pull(Geo.P([-0.035, r[2], 0.035, r[2], 0.035, r[3], -0.035, r[3]]), [0], r[1] - r[0], Interior.along((r[0] + r[1]) * 0.5), 0)
			var pm := MeshInstance3D.new()
			var pq := QuadMesh.new()
			pq.size = Vector2(w - 0.1, h - 0.1)
			pm.mesh = pq
			pm.material_override = _gm
			pm.position.y = h * 0.5
			b.add_child(pm)
		else:            # a heavy door with a raised panel, a light strip and a handle; hinged on its edge
			var x := w * 0.5
			g.pull(Geo.P([-0.045, 0.02, 0.045, 0.02, 0.045, h, -0.045, h]), [19, 22, 19, 22], w, Interior.along(x), 19)
			for z in [0.045, -0.045]:
				var s := signf(z)
				g.pull(Geo.P([z, 0.3, z + s * 0.02, 0.34, z + s * 0.02, 1.9, z, 1.94]), [19], w - 0.36, Interior.along(x), 0)
				g.pull(Geo.P([z, 2.02, z + s * 0.012, 2.02, z + s * 0.012, 2.07, z, 2.07]), [12], w - 0.36, Interior.along(x), 12)
				g.pull(Geo.P([z, 1.0, z + s * 0.08, 1.0, z + s * 0.08, 1.05, z, 1.05]), [21], 0.16, Interior.along(w - 0.14), 21)
		var m := MeshInstance3D.new()
		m.mesh = g.done()
		m.material_override = house.skin
		m.visibility_range_end = 90.0
		b.add_child(m)
		var c := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(w, h, 0.1)
		c.shape = bx
		c.position = Vector3(0.0 if d.slide else w * 0.5, h * 0.5, 0)
		b.add_child(c)
		var turn := Basis(Vector3.UP, d.turn)
		if d.slide: b.transform = Transform3D(turn, d.at + turn * Vector3(-0.75 if i == 0 else 0.75, 0, 0))
		else:
			turn = Basis(Vector3.UP, d.turn + PI * 0.5)
			b.transform = Transform3D(turn, d.at + turn * Vector3(-0.56, 0, 0))
		e.leaves.append([b, b.transform, i])
	doors.append(e)
	if d.slide: return             # the front doors open by themselves when you walk up
	game.uses.append({"who": self, "at": func(): return global_transform * (e.at + Vector3.UP * 1.1), "r": 2.4, "say": func(): return "CLOSE" if e.open else "OPEN", "go": func(_p): _swing(e), "ok": func(): return not e.get("off", false)})

var _look := 0.0
func _process(dt: float) -> void:
	_look -= dt
	if _look > 0.0 or house.dead: return
	_look = 0.12
	var p: Vector3 = to_local(game.player.global_position)
	for e in doors:
		if not e.slide or e.get("off", false): continue
		var near: bool = game.player.up and p.y < 2.5 and Vector2(p.x - e.at.x, p.z - e.at.z).length() < (3.4 if not e.open else 4.6)
		if near != e.open: _swing(e)

func _swing(e: Dictionary) -> void:
	e.open = not e.open
	game.fx.sound("door_open", global_transform * e.at, -2.0, 1.0 if e.open else 0.85, 14.0)
	var from: Vector3 = to_local(game.player.global_position)
	for l in e.leaves:
		var b: Node3D = l[0]
		var t: Transform3D = l[1]
		var to := t
		if e.open:
			if e.slide: to.origin += t.basis * Vector3(-1.42 if l[2] == 0 else 1.42, 0, 0.0)
			else:
				var side := signf((from - e.at).dot(t.basis.z))      # it swings away from you
				to.basis = t.basis * Basis(Vector3.UP, (1.0 if side > 0.0 else -1.0) * 1.72)
		var tw := b.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tw.tween_property(b, "transform", to, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _lift() -> void:
	cab.collision_layer = 1
	cab.collision_mask = 0
	add_child(cab)
	var g := Geo.new()
	var c := Geo.new()
	for q in [[-2.72, -0.33, -5.68, -3.5, -0.06, 0.03, 17], [-2.72, -0.33, -5.68, -3.5, 2.5, 2.6, 18], [-2.72, -2.64, -5.68, -3.5, 0.0, 2.5, 21], [-0.41, -0.33, -5.68, -3.5, 0.0, 2.5, 21], [-2.64, -0.41, -5.68, -5.6, 0.0, 2.5, 21]]:
		var o := Geo.P([q[0], q[2], q[1], q[2], q[1], q[3], q[0], q[3]])
		g.pull(o, [q[6]], q[5] - q[4], Interior.up(Vector3(0, (q[4] + q[5]) * 0.5, 0)), q[6])
		c.pull(o, [0], q[5] - q[4], Interior.up(Vector3(0, (q[4] + q[5]) * 0.5, 0)), 0)
	g.pull(Geo.P([-2.2, -4.9, -0.85, -4.9, -0.85, -4.3, -2.2, -4.3]), [15], 0.04, Interior.up(Vector3(0, 2.48, 0)), 15)
	g.pull(Geo.P([-5.6, 0.95, -5.54, 0.95, -5.54, 1.0, -5.6, 1.0]), [12], 2.1, Interior.along(-1.52), 12)
	var m := MeshInstance3D.new()
	m.mesh = g.done()
	m.material_override = house.skin
	m.visibility_range_end = 60.0
	cab.add_child(m)
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(c.done().get_faces())
	sh.backface_collision = true
	cs.shape = sh
	cab.add_child(cs)
	cab.position.y = 0.04
	lift_to = 0.04
	game.uses.append({"who": self, "at": func(): return global_transform * Vector3(-1.52, to_local(game.player.global_position).y + 1.1, -3.9), "r": 2.2, "say": func(): return _lift_say(), "go": func(p): _lift_go(p), "ok": func(): return not house.dead and absf(lift_to - cab.position.y) < 0.05})

func _inside(p: Node3D) -> bool:
	var q := to_local(p.global_position)
	return q.x > -2.75 and q.x < -0.3 and q.z < -3.5 and q.z > -5.8 and absf(q.y - cab.position.y) < 1.0

func _lift_say() -> String:
	if not _inside(game.player): return "CALL LIFT"
	return "LIFT DOWN" if cab.position.y > Interior.FH * Interior.FLOORS - 1.0 else "LIFT UP"

func _lift_go(p: Node3D) -> void:
	var fl := Interior.FH
	if _inside(p):
		lift_to = 0.04 if cab.position.y > fl * Interior.FLOORS - 1.0 else (roundf(cab.position.y / fl) + 1.0) * fl + 0.04
	else: lift_to = clampf(roundf(to_local(p.global_position).y / fl), 0, Interior.FLOORS) * fl + 0.04
	game.fx.sound("door_open", cab.global_position, -6.0, 0.7, 12.0)

func _physics_process(dt: float) -> void:
	if absf(cab.position.y - lift_to) > 0.001:
		cab.position.y = move_toward(cab.position.y, lift_to, dt * (3.4 if lift_to > cab.position.y else 5.0))
		_humming -= dt
		if _humming <= 0.0:
			_humming = 0.7
			game.fx.sound("thruster_roar_1", cab.global_position + Vector3(0, 2, 0), -20.0, 0.5, 8.0)

func smash(shape: int) -> void:
	var p: Array = _pane[shape]
	if not p[2]: return
	p[2] = false
	(p[0] as CollisionShape3D).set_deferred("disabled", true)
	panes.multimesh.set_instance_transform(shape, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	var at := global_transform * (p[1] as Vector3)
	game.fx.shards(at, p[3])
	game.fx.sound("glass_break", at, 0.0, randf_range(0.9, 1.15), 20.0)

func shock(at: Vector3, r: float) -> void:
	for i in _pane.size():
		if _pane[i][2] and (global_transform * (_pane[i][1] as Vector3)).distance_to(at) < r: smash(i)
	for e in doors:
		if not e.get("off", false) and (global_transform * (e.at as Vector3)).distance_to(at) < r * 0.55:
			e.off = true
			for l in e.leaves: (l[0] as Node).queue_free()
			e.leaves = []

func gone() -> void:
	game.uses = game.uses.filter(func(u): return u.who != self)
	shock(global_position, 60.0)
	set_physics_process(false)
	for e in doors: for l in e.leaves: if is_instance_valid(l[0]): l[0].queue_free()
	cab.queue_free()
	queue_free()
