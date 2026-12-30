class_name Structure
extends StaticBody3D
# A building (or a stretch of the skyway) that can be blown open and brought down. It comes ready cut into
# pieces: a hit knocks out the pieces round it, and when it has lost too much the rest topples or caves in.
var game: Node
var kind := ""
var hp := 1000.0
var hp_max := 1000.0
var tower := true
var dead := false
var size := Vector3.ONE        # real size
var skin: ShaderMaterial
var torn: ShaderMaterial
var S := 3.0
var _whole: MeshInstance3D
var _parts: Array = []         # {n, hull, size, col}
var _open := false
var _top: Node3D
var _dir := Vector3.FORWARD
var bag := {}                  # an Interior, if this one has rooms
var home: Rooms                 # its glass, doors and lift
var _extra: Array = []         # furniture and such, gone when it falls
static var _stand := {}
var _angle := 0.0
var _omega := 0.0
static var _solid := {}
# two of the towers came with square light rings wider than their rounded walls: loose lines in the air. They come off.
const RINGS := {"neo_b": [Vector2(3.24, 3.7), Vector2(6.25, 6.68)], "neo_f": [Vector2(4.3, 4.6), Vector2(7.9, 8.38)]}
static var _bare := {}
static func _strip(m: Mesh, y: float, rings: Array) -> Mesh:
	if _bare.has(m): return _bare[m]
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix = a[Mesh.ARRAY_INDEX]
		if ix == null or ix.is_empty(): ix = PackedInt32Array(range(v.size()))
		var keep := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			var lo := minf(v[ix[i]].y, minf(v[ix[i + 1]].y, v[ix[i + 2]].y)) + y
			var hi := maxf(v[ix[i]].y, maxf(v[ix[i + 1]].y, v[ix[i + 2]].y)) + y
			var off := false
			for r in rings: off = off or (lo > r.x and hi < r.y)
			if not off: for j in 3: keep.append(ix[i + j])
		if keep.is_empty(): continue
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_bare[m] = out if out.get_surface_count() > 0 else m
	return _bare[m]
static var _hulls := {}

func raise(g: Node, a_kind: String, scene_root: Node3D, a_skin: ShaderMaterial, a_hp: float, is_tower: bool, scale_by: float) -> void:
	if a_kind.begins_with("neo"): a_hp *= 1.25      # time to use the open building before it comes down
	game = g; kind = a_kind; skin = a_skin; hp = a_hp; hp_max = a_hp; tower = is_tower; S = scale_by
	collision_layer = 1
	collision_mask = 0
	add_child(scene_root)
	scene_root.scale = Vector3.ONE * S
	_whole = scene_root.get_node("whole")
	_whole.material_override = skin
	if RINGS.has(kind):
		for c in scene_root.get_children():
			if c is MeshInstance3D: c.mesh = _strip(c.mesh, c.position.y, RINGS[kind])
	size = _whole.mesh.get_aabb().size * S
	for c in scene_root.get_children():
		if c != _whole and c is MeshInstance3D:
			c.visible = false
			_parts.append({"n": c})
	if not _solid.has(kind):
		var f := _whole.mesh.get_faces()
		for i in f.size(): f[i] *= S
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(f)
		_solid[kind] = sh
	if bag.has("faces") and not _solid.has(kind + "!"):
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(bag.faces)
		sh.backface_collision = true
		_solid[kind] = sh
		_solid[kind + "!"] = sh
	var cs := CollisionShape3D.new()
	cs.name = "solid"
	cs.shape = _solid[kind]
	add_child(cs)
	set_physics_process(false)

func _hull(i: int, mesh: Mesh) -> ConvexPolygonShape3D:
	var key := "%s/%d" % [kind, i]
	if not _hulls.has(key):
		var c: ConvexPolygonShape3D = mesh.create_convex_shape(true, true)
		var p := c.points
		for j in p.size(): p[j] *= S * 0.97
		var out := ConvexPolygonShape3D.new()
		out.points = p
		_hulls[key] = out
	return _hulls[key]

# walls you can stand beside from both sides, with their windows still open
func _wall_shape(i: int, mesh: Mesh) -> ConcavePolygonShape3D:
	var key := "%s/%d" % [kind, i]
	if not _stand.has(key):
		var f: PackedVector3Array = mesh.get_faces()
		if bag.has("parts"): f = bag.parts[i].faces
		else:
			for j in f.size(): f[j] *= S
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(f)
		sh.backface_collision = true
		_stand[key] = sh
	return _stand[key]

func _open_up() -> void:
	if _open: return
	_open = true
	torn = skin.duplicate()
	game.day.watch(torn)
	var raw := ShaderMaterial.new()
	raw.shader = preload("res://shaders/torn.gdshader")
	torn.next_pass = raw
	_whole.visible = false
	get_node("solid").queue_free()
	for i in _parts.size():
		var q: Dictionary = _parts[i]
		var n: MeshInstance3D = q.n
		n.visible = true
		n.material_override = torn
		q.hull = _hull(i, n.mesh)
		q.size = n.mesh.get_aabb().size * S
		q.col = CollisionShape3D.new()
		q.col.shape = _wall_shape(i, n.mesh)
		add_child(q.col)
		q.col.global_transform = Transform3D(n.global_transform.basis.orthonormalized(), n.global_position)
	if bag.has("parts"):
		for e in bag.extra: _stuff(e)
	elif kind.begins_with("neo") and hp > 0.0:      # the shell is open now: there are floors and stairs behind it
		for e in Interior.guts(kind): _stuff(e)

func _stuff(e: Dictionary) -> void:
	var m := MeshInstance3D.new()
	m.mesh = e.mesh
	m.material_override = skin
	m.visibility_range_end = 170.0
	if OS.has_feature("web"): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = e.center
	_extra.append(m)
	if (e.faces as PackedVector3Array).is_empty(): return
	var c := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(e.faces)
	sh.backface_collision = true
	c.shape = sh
	add_child(c)
	c.position = e.center
	_extra.append(c)

func gap(p: Vector3) -> float:      # how far a point is from the building's box
	var q := (global_transform.affine_inverse() * p).abs() - Vector3(size.x * 0.5, size.y, size.z * 0.5)
	return Vector3(maxf(q.x, 0), maxf(q.y, 0), maxf(q.z, 0)).length()

func hurt(at: Vector3, r: float, dmg: float) -> void:
	if dead: return
	hp -= dmg
	if hp <= 0.0:
		_fall(at)
		return
	if dmg < 60.0: return
	var first := not _open
	_open_up()
	torn.set_shader_parameter("soot", clampf(1.0 - hp / hp_max, 0.0, 0.75))
	# knock out what the blast reached, but leave it something to stand on
	var near := _parts.filter(func(q): return q.n.global_position.distance_to(at) < r * 0.75 + maxf(q.size.x, q.size.y) * 0.45)
	near.sort_custom(func(a, b): return a.n.global_position.distance_to(at) < b.n.global_position.distance_to(at))
	# the hit that opens the shell always leaves a way in at street level, on the side it was hit from
	if first and kind.begins_with("neo"):
		var low := _parts.filter(func(q): return q.n.global_position.y - q.size.y * 0.5 < 1.6 and q.size.y > 2.0)
		low.sort_custom(func(a, b): return (a.n.global_position * Vector3(1, 0, 1)).distance_to(at * Vector3(1, 0, 1)) < (b.n.global_position * Vector3(1, 0, 1)).distance_to(at * Vector3(1, 0, 1)))
		if not low.is_empty():
			near.erase(low[0]); near.push_front(low[0])
	var many := mini(near.size(), mini(3 if bag.has("parts") or first else 2, _parts.size() - 6))
	if home != null: home.shock(at, r + 5.0)
	if many <= 0: return
	var rub := Rubble.make(game, 5.0)
	for i in many:
		var q: Dictionary = near[i]
		_parts.erase(q)
		q.col.queue_free()
		var out: Vector3 = ((q.n.global_position - global_position) * Vector3(1, 0, 1)).normalized()
		rub.add(q.n, q.hull, q.size, out * randf_range(2.5, 4.5) + Vector3.UP * randf_range(0.5, 2.5), Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2)))
	if kind.begins_with("shell"): game.fx.sound("hull_breach", at, 4.0, 1.0, 40.0)
	game.fx.dust_wall(Vector3(at.x, maxf(0.0, at.y - 2.0), at.z), 5.0)
	game.ash(at, 9.0, 0.5)
	if randf() < 0.6: game.fx.burn(at, 24.0, 1.3)

func _fall(from: Vector3) -> void:
	dead = true
	_open_up()
	for e in _extra:
		if e is MeshInstance3D: for i in 5: game.fx.debris(global_position + Vector3(randf_range(-4, 4), 2.0 + i * 2.5, randf_range(-4, 4)), 5.0, 6, Color(0.45, 0.43, 0.4), 0.3, 80.0)
		e.queue_free()
	_extra.clear()
	if home != null: home.gone()
	torn.set_shader_parameter("soot", 0.6)
	collision_layer = 0
	_dir = ((global_position - from) * Vector3(1, 0, 1)).normalized()
	if _dir.length() < 0.5: _dir = Vector3.BACK
	var fx: Fx = game.fx
	fx.explosion(Vector3(from.x, minf(from.y, 4.0), from.z), 7.0)
	fx.sound("battleship_destroyed", global_position, 6.0, 0.8, 55.0)
	fx.jolt(0.7, global_position)
	game.nav.clear_block(self)
	game.fell(self)
	if tower:
		_top = Node3D.new()
		game.world.add_child(_top)
		_top.global_position = global_position * Vector3(1, 0, 1) + _dir * minf(size.x, size.z) * 0.3 + Vector3.UP * size.y * 0.14
		for q in _parts:
			if q.n.global_position.y > size.y * 0.18:
				q.n.reparent(_top)
				q.up = true
		_omega = 0.12
		set_physics_process(true)
		for i in 10:
			fx.puff(global_position + Vector3(randf_range(-1, 1) * size.x * 0.6, 1.0, randf_range(-1, 1) * size.z * 0.6), 4.0, Color(0.55, 0.52, 0.48, 0.75), 4.0, 1.5, 2.2)
	else:
		_cave_in(from)

func _physics_process(dt: float) -> void:
	_omega += 9.8 / (size.y * 0.62) * sin(_angle + 0.06) * 1.35 * dt
	var axis := Vector3.UP.cross(_dir).normalized()
	_angle += _omega * dt
	_top.global_transform.basis = Basis(axis, _angle)
	if Engine.get_physics_frames() % 9 == 0:
		game.fx.puff(_top.global_position + _dir * 3.0 + Vector3.UP * randf_range(0, 5), 3.0, Color(0.55, 0.52, 0.48, 0.7), 3.5, 1.0, 2.0)
	if _angle < 0.85: return
	set_physics_process(false)
	var r := Rubble.make(game, 8.0)
	var pivot := _top.global_position
	for q in _parts:
		if q.get("up", false):
			var v: Vector3 = (axis * _omega).cross(q.n.global_position - pivot)
			r.add(q.n, q.hull, q.size, v * 0.85 + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)), axis * _omega * 0.6 + Vector3(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7), randf_range(-0.7, 0.7)))
		else:
			r.add(q.n, q.hull, q.size, Vector3.DOWN, Vector3.ZERO)
	_top.queue_free()
	var end := pivot * Vector3(1, 0, 1) + _dir * size.y * 0.55
	var keep := game
	get_tree().create_timer(0.7).timeout.connect(func():
		keep.fx.dust_wall(end, size.y * 0.5)
		keep.fx.dust_wall(pivot * Vector3(1, 0, 1), size.x * 0.8)
		keep.fx.sound("explosion_big", end, 7.0, 0.6, 50.0)
		keep.fx.jolt(1.0, end)
		keep.fx.burn(end, 40.0, 2.0)
		for i in 4: keep.ash(pivot.lerp(end, i / 2.0), size.x * 0.95, 1.0)
		keep.knock(self, end, size.y * 0.32, 420.0))
	_parts.clear()

func _cave_in(from: Vector3) -> void:
	var fx: Fx = game.fx
	fx.dust_wall(global_position, maxf(size.x, size.z) * 0.8)
	fx.burn(global_position + Vector3.UP, 40.0, 2.0)
	game.ash(global_position, maxf(size.x, size.z) * 1.1, 1.0)
	var r := Rubble.make(game, 8.0)
	var order := _parts.duplicate()
	if order.size() > 34:
		order.shuffle()
		for q in order.slice(34):
			fx.debris(q.n.global_position, 3.0, 5, Color(0.5, 0.49, 0.47), 0.35, 90.0)
			q.col.queue_free()
			q.n.queue_free()
		order = order.slice(0, 34)
	order.sort_custom(func(a, b): return a.n.global_position.distance_to(from) - a.n.global_position.y * 0.4 < b.n.global_position.distance_to(from) - b.n.global_position.y * 0.4)
	for i in order.size():
		var q: Dictionary = order[i]
		get_tree().create_timer(0.05 + 0.07 * i, true, true).timeout.connect(func():
			var out: Vector3 = ((q.n.global_position - global_position) * Vector3(1, 0, 1)).normalized()
			if i % 5 == 0: fx.small(q.n.global_position)
			q.col.queue_free()
			r.add(q.n, q.hull, q.size, out * randf_range(0.8, 3.4) + Vector3.UP * randf_range(-1.0, 1.0), Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1))))
	_parts.clear()
