class_name Carriers
extends RefCounted
# The carrier stage. Two warships have come down at the two ends of a broken city. Three wide lanes run between them,
# big enough for a mech, with two cross streets and a middle. The blocks between the lanes are walled off, but every
# building and every breach wall can be blown open to make a new way through. The bomb goes on top of the blue ship,
# the hostages are on top of the red one. The sides of both ships are shells: shoot them open and the hangar is inside.
const DECK := 11.0
const AT := 146.0               # how far each ship lies from the middle
const HULL := [-100.0, -12.0, -86.0, -20.0, 80.0, -20.0, 100.0, -8.0, 100.0, 8.0, 80.0, 20.0, -86.0, 20.0, -100.0, 12.0]    # the deck seen from above, bow to +x
const LANES := [-70.0, 0.0, 70.0]
const RAMP := 34.0
const HALF_CITY := [           # the blocks, one half. kind, x, z, turn
	["office", 23, -45, 90], ["neo_b", 47, -46, 0], ["neo_d", 24, -19, 90], ["office", 47, -18, -90],
	["neo_f", -23, -46, 0], ["office", -47, -45, -90], ["neo_e", -24, -19, 0], ["neo_a", -47, -18, 90],
	["neo_c", 93, -48, 0], ["neo_hub", 94, -20, 0], ["neo_b", -94, -47, 90], ["neo_dome", -94, -19, 0],
	["neo_deck", 93, -78, 90], ["neo_hub", -94, -78, 0]]
const BREACH := [[35, -54, 0], [35, -31.5, 0], [11.5, -32, 90], [58.5, -32, 90], [35, -9.5, 0], [-35, -54, 0], [-11.5, -32, 90], [-58.5, -32, 90], [-35, -9.5, 0], [-35, -31.5, 0]]

static func plan() -> void:            # the numbers the rounds need
	Rounds.SITES = [Vector3(-56, DECK, -AT + 5.0), Vector3(56, DECK, -AT + 5.0)]
	Rounds.HELD = [Vector3(-56, DECK, AT - 5.0), Vector3(56, DECK, AT - 5.0), Vector3(12, DECK, AT + 6.0)]
	Rounds.SAFE = Vector3(0, DECK, -AT + 8.0)
	Rounds.STARTS = [[], []]
	for x in range(-5, 6):
		if absi(x) == 0: continue
		for z in [2.0, 7.0]:
			Rounds.STARTS[0].append(Vector3(x * 3.6, DECK, -AT + z)); Rounds.STARTS[1].append(Vector3(-x * 3.6, DECK, AT - z))

static func ship(t: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, PI * t), Vector3(0, 0, -AT if t == 0 else AT))

static func build(city: City) -> void:
	_nav(city)
	for t in 2: _ship(city, t)
	_town(city)

# --- where feet can go: the deck, the ramps, and nothing through the hull ------------------------------------------
static func _nav(city: City) -> void:
	var nav: Nav = city.game.nav
	var o := Geo.P(HULL)
	for t in 2:
		var inv := ship(t).affine_inverse()
		for y in nav.a.region.size.y:
			for x in nav.a.region.size.x:
				var c := Vector2i(x, y)
				var w := nav.a.get_point_position(c)
				var p := inv * Vector3(w.x, 0, w.y)
				var q := Vector2(p.x, p.z)
				if q.y > 22.0 + RAMP or q.y < -30.0: continue
				var lane := 99.0
				for l in LANES: lane = minf(lane, absf(q.x - l))
				if Geometry2D.is_point_in_polygon(q, o):
					nav.high[c] = true
					var edge := 99.0
					for i in o.size():
						var n := Geometry2D.get_closest_point_to_segment(q, o[i], o[(i + 1) % o.size()])
						edge = minf(edge, n.distance_to(q))
					if edge < 1.6 and not (q.y > 0.0 and lane < 4.8): nav.a.set_point_solid(c)
				elif q.y > 0.0 and q.y < 20.5 + RAMP:
					if lane < 4.8: nav.high[c] = true
					elif lane < 7.4 or q.y < 24.5: nav.a.set_point_solid(c)
				elif q.y > -24.0 and q.y <= 0.0 and absf(q.x) < 104.0: nav.a.set_point_solid(c)

# what is painted on the blue deck: two bomb sites, or the pad the hostages have to reach
static func mark(city: City, mode: String) -> void:
	city.ship_tops[0].set_shader_parameter("site", [Vector4(-56, -AT + 5.0, 7.0, 1.0), Vector4(56, -AT + 5.0, 7.0, 2.0)] if mode == "bomb" else [Vector4(0, -AT + 8.0, 12.0, 3.0), Vector4(0, 0, 0, 0)])

# --- one ship -----------------------------------------------------------------------------------------------------
static func _shell(l: float, windows: bool) -> ArrayMesh:       # a length of hull side; +z is out
	var g := Geo.new()
	var a := Interior.along(0.0)
	g.pull(Geo.P([0.1, 0.25, 0.7, 0.25, 1.1, 0.9, 2.9, 3.4, 3.1, 3.6, 3.1, 4.05, 3.3, 4.2, 3.3, 6.6, 3.05, 6.75, 3.05, 7.1, 2.9, 7.3, 1.5, 9.9, 0.7, 9.9, 2.2, 7.1, 2.4, 3.9, 0.1, 0.95]), [0, 0, 0, 1, 0, 12, 0, 1, 0, 14, 0, 1, 0, 19, 19, 19], l, a, 0)
	g.pull(Geo.P([3.28, 6.05, 3.36, 6.05, 3.36, 6.5, 3.28, 6.5]), [11], l, a, 0)          # the ship wears its side's colour
	for x in [-l * 0.5 + 0.35, l * 0.5 - 0.35]:                    # frames where two lengths meet
		g.pull(Geo.P([0.6, 0.2, 1.2, 0.8, 3.05, 3.4, 3.5, 4.1, 3.5, 6.75, 3.05, 7.5, 1.7, 10.0, 0.9, 10.0, 2.6, 7.2, 2.7, 4.0, 0.6, 0.9]), [0, 1, 1, 1, 1, 1, 0, 0], 0.7, Interior.along(x), 0)
	if windows:
		for i in 5: g.pull(Geo.P([3.28, 4.9, 3.4, 4.95, 3.4, 5.65, 3.28, 5.7]), [0, 9, 0, 0], 1.5, Interior.along(-4.4 + i * 2.2), 0)
	else:                                                          # a gun blister and cooling louvres
		g.pull(Geo.P([3.2, 4.5, 4.3, 4.8, 4.5, 5.2, 4.3, 5.9, 3.2, 6.3]), [0, 0, 1, 1, 0], 2.6, Interior.along(-2.6), 0)
		for s in [-0.4, 0.4]: g.pull(Geo.P([s - 0.12, 0, s + 0.12, 0, s + 0.12, 0.24, s - 0.12, 0.24]), [0], 2.4, Transform3D(Basis(), Vector3(-2.6, 5.2, 5.4)), 10)
		for i in 5: g.pull(Geo.P([3.28, 4.6 + i * 0.36, 3.46, 4.5 + i * 0.36, 3.46, 4.62 + i * 0.36, 3.28, 4.8 + i * 0.36]), [0, 1, 0, 0], 3.4, Interior.along(2.8), 0)
	return g.done()

static func _ship(city: City, t: int) -> void:
	var game: Node = city.game
	var at := ship(t)
	var hull := city.skin(1)
	hull.set_shader_parameter("wall", Color(0.27, 0.29, 0.32))
	hull.set_shader_parameter("paint", (game.colors[t][0] as Color).lerp(Color(0.2, 0.2, 0.2), 0.15))
	hull.set_shader_parameter("accent", game.colors[t][1])
	hull.set_shader_parameter("neon", game.colors[t][1])
	var o := Geo.P(HULL)
	var up := func(y: float) -> Transform3D: return at * Interior.up(Vector3(0, y, 0))
	# deck and keel plate
	var g := Geo.new()
	g.pull(o, [0, 1, 0, 1, 0, 1, 0, 1], 1.1, Interior.up(Vector3(0, DECK - 0.56, 0)), 0, 1.0, 0.0, 18)
	g.pull(o, [0], 0.1, Interior.up(Vector3(0, 0.06, 0)), 17, 1.0, 0.0, 0)
	for x in range(-6, 7):                                          # lamps and girders over the hangar
		g.pull(Geo.P([x * 14.0 - 0.3, 9.1, x * 14.0 + 0.3, 9.1, x * 14.0 + 0.5, 9.95, x * 14.0 - 0.5, 9.95]), [0], 37.0, Transform3D(), 0)
		for z in [-9.0, 9.0]: g.pull(Geo.P([-2.6, -0.3, 2.6, -0.3, 2.6, 0.3, -2.6, 0.3]), [0], 0.12, Interior.up(Vector3(x * 14.0 + 7.0 * (0.0 if x == 6 else 1.0), 9.8, z)), 15, 1.0, 0.0, 15)
		for z in [-18.6, 18.6]: g.pull(Geo.P([-0.5, -0.4, 0.5, -0.4, 0.7, 0.0, 0.5, 0.4, -0.5, 0.4, -0.7, 0.0]), [0, 1, 1], 9.8, Interior.up(Vector3(x * 14.0 - 7.0, 4.9, z)), 0)
	var pts := PackedVector3Array()
	for q in o: pts.append(Vector3(q.x, DECK, q.y)); pts.append(Vector3(q.x, DECK - 1.2, q.y))
	var body := StaticBody3D.new()
	body.collision_layer = 1; body.collision_mask = 0
	var cs := CollisionShape3D.new(); var cv := ConvexPolygonShape3D.new()
	cv.points = pts; cs.shape = cv; body.add_child(cs)
	city.add_child(body); body.global_transform = at
	# ends of the hull: the same section, bent round bow and stern. These hold; only the long sides open
	for i in o.size():
		var a := o[i]; var b := o[(i + 1) % o.size()]
		if absf(a.y - b.y) < 0.1 and absf(a.y) > 19.0: continue
		var m := (a + b) * 0.5
		var n := Vector2(b.y - a.y, a.x - b.x).normalized()
		if n.dot(m) < 0.0: n = -n
		var xf := Transform3D(Basis(Vector3.UP, atan2(n.x, n.y)), Vector3(m.x, 0, m.y))
		var sm := _shell(a.distance_to(b) + 1.2, false)
		g.st.append_from(sm, 0, xf)
		_box(city, at * xf * Transform3D(Basis(), Vector3(0, 0, 1.4)), Vector3(a.distance_to(b) + 1.0, 10.0, 2.6))
	# the rim of the deck, open where the ramps meet it
	for s in [-1.0, 1.0]:
		var x := -86.0
		while x < 79.0:
			var gap: bool = s > 0.0 and LANES.any(func(l): return absf(x + 2.0 - l) < 7.0)
			if not gap:
				g.pull(Geo.P([-0.3, 0, 0.35, 0, 0.45, 0.2, 0.3, 0.62, -0.1, 0.7, -0.3, 0.6]), [0, 1, 12, 1, 0, 0], 4.0, Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(x + 2.0, DECK - 0.02, 19.6 * s)) * Interior.along(0.0), 0)
				_box(city, at * Transform3D(Basis(), Vector3(x + 2.0, DECK, 19.6 * s)), Vector3(4.0, 0.7, 0.6))
			x += 4.0
	_island(city, g, at)
	_lines(city, g, at)
	var mi := MeshInstance3D.new()
	mi.mesh = g.done(); mi.material_override = hull
	city.add_child(mi); mi.global_transform = at
	# painted deck
	var dm := ShaderMaterial.new()
	dm.shader = preload("res://shaders/field.gdshader")
	dm.set_shader_parameter("style", 2.0)
	dm.set_shader_parameter("mark", (game.colors[t][1] as Color).lerp(Color(0.9, 0.7, 0.3), 0.35))
	dm.set_shader_parameter("deck_z", at.origin.z)
	var top := MeshInstance3D.new()
	var tg := Geo.new()
	tg.pull(o, [0], 0.02, Interior.up(Vector3(0, DECK + 0.005, 0)), 0)
	top.mesh = tg.done(); top.material_override = dm
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(top); top.global_transform = at
	city.ship_tops.append(dm)
	# the sides, in lengths you can blow out
	var sides := [_shell(14.0, true), _shell(14.0, false)]
	var cut := []
	var r := RandomNumberGenerator.new(); r.seed = 3
	for m in sides:
		var soup := Shatter.soup(m, 0, Transform3D())
		var seeds := []
		for i in 9: seeds.append(Vector3(-6.0 + (i % 3) * 5.0 + r.randf_range(-1.6, 1.6), 1.6 + (i / 3) * 3.3 + r.randf_range(-0.8, 0.8), 2.0 + r.randf_range(-0.6, 0.6)))
		cut.append(Shatter.cells(soup, seeds))
	for s in [1.0, -1.0]:
		for i in range(-6, 6):
			var x := i * 14.0 + 7.0 - 7.0 * 0.0
			if x > 80.0 or x < -86.0: continue
			var open: bool = s > 0.0 and LANES.any(func(l): return absf(x - l) < 11.0)
			var door: bool = s > 0.0 and absf(absf(x) - 35.0) < 2.0       # two hangar mouths stand open
			if open or door: continue
			var k := absi(i) % 2
			var root := Node3D.new()
			var w := MeshInstance3D.new()
			w.name = "whole"; w.mesh = sides[k]; root.add_child(w)
			for c in cut[k]:
				var m := MeshInstance3D.new()
				m.mesh = c.mesh; m.position = c.center
				root.add_child(m)
			var st := Structure.new()
			city.add_child(st)
			st.transform = at * Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(x, 0, 19.0 * s))
			st.raise(game, "shell%d" % k, root, hull, 900.0, false, 1.0)
			city.structures.append(st)
	# plates that close the hull beside the ramps, and the frames of the hangar mouths
	var fr := Geo.new()
	for l in LANES:
		for s in [-1.0, 1.0]:
			var x: float = l + s * 8.6
			fr.pull(Geo.P([-3.0, -0.6, 3.0, -0.6, 3.0, 0.5, 2.4, 1.0, -2.4, 1.0, -3.0, 0.5]), [0, 1, 1, 1, 1, 1], DECK - 1.0, Interior.up(Vector3(x, (DECK - 1.0) * 0.5, 19.4)), 0)
			_box(city, at * Transform3D(Basis(), Vector3(x, 0, 19.6)), Vector3(6.0, DECK - 1.0, 1.6))
	for x in [-35.0, 35.0]:
		for s in [-1.0, 1.0]: fr.pull(Geo.P([-0.7, -1.0, 0.7, -1.0, 0.9, 1.6, 0.4, 2.4, -0.4, 2.4, -0.9, 1.6]), [0, 12, 0, 1, 0, 12], 9.9, Interior.up(Vector3(x + s * 6.6, 4.95, 19.6)), 0)
		fr.pull(Geo.P([0.0, 8.4, 2.2, 8.4, 2.6, 8.9, 2.0, 9.9, 0.0, 9.9]), [14, 0, 1, 1, 0], 13.0, Transform3D(Basis(), Vector3(x, 0, 19.4)) * Interior.along(0.0), 0)
	var fm := MeshInstance3D.new()
	fm.mesh = fr.done(); fm.material_override = hull
	city.add_child(fm); fm.global_transform = at
	# ramps down to the three lanes
	var rm := Geo.ramp(RAMP, DECK)
	var sh := ConcavePolygonShape3D.new(); sh.set_faces(rm.get_faces())
	for l in LANES:
		var b := StaticBody3D.new(); b.collision_layer = 1
		var q := MeshInstance3D.new(); q.mesh = rm; q.material_override = hull
		var c := CollisionShape3D.new(); c.shape = sh
		b.add_child(q); b.add_child(c); city.add_child(b)
		b.transform = at * Transform3D(Basis(), Vector3(l, 0, 20.0 + RAMP * 0.5))
	# engines at the stern, still warm
	for z in [-6.5, 0.0, 6.5]:
		var f := Flame.make(game, t, 2.7 if z == 0.0 else 2.2, 6.0)
		city.add_child(f)
		f.global_transform = at * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-103.6, 5.0, z))
		f.burn(0.1)
	# guns on the corners of the deck
	var tb := []
	for q in [[-80.0, 14.0], [74.0, 14.0], [-80.0, -14.0], [74.0, -14.0]]: tb.append(at * City.T(q[0], q[1], -90.0, DECK).scaled_local(Vector3.ONE * 1.8))
	city.many(load(City.C + "turret_base.res"), hull, tb)
	for q in tb: _box(city, Transform3D(Basis(), q.origin), Vector3(2.6, 2.4, 2.6)); game.nav.block_box(Transform3D(Basis(), q.origin * Vector3(1, 0, 1)), Vector2(2.6, 2.6), 0.6)
	# cover on deck and stores in the hangar
	var bars := []; var box := []
	for q in [[-66, 12, 0], [-46, 13, 90], [-30, 8, 0], [-14, 14, 90], [14, 14, 90], [30, 8, 0], [46, 13, 90], [66, 12, 0], [-38, 15, 90], [38, 15, 90], [-60, -10, 0], [50, -12, 0]]: bars.append(at * City.T(q[0], q[1], q[2], DECK))
	for q in [[-50, 2, 20], [44, 0, 80], [64, -2, 10], [-68, -4, 95], [24, 1, 0]]: box.append(at * City.T(q[0], q[1], q[2], DECK))
	city.many(Geo.barrier(), city._skins[7], bars)
	for b in bars: _on(city, b, Vector3(0.8, 1.06, 3.0))
	city.many(Geo.container(), city._skins[1 + t], box)
	for b in box: _on(city, b, Vector3(2.5, 2.7, 6.0))
	var low := []
	for q in [[-55, 6, 0], [-52, -8, 80], [52, 8, 10], [58, -10, 90], [10, -12, 0], [-12, -10, 40], [2, 6, 95]]: low.append(at * City.T(q[0], q[1], q[2]))
	city.many(Geo.container(), city._skins[3], low)
	for b in low: _box(city, b, Vector3(2.5, 2.7, 6.0))
	for q in [[-26, -6, 25], [28, -8, -20], [74, 0, 90]]:            # more ships parked inside
		var n: Node3D = preload("res://assets/machines/gunship.scn").instantiate()
		n.get_child(0).material_override = Army.skin(preload("res://assets/machines/gunship.webp"), game, t, 0.6)
		n.get_child(0).visibility_range_end = 160.0
		city.add_child(n)
		n.global_transform = at * City.T(q[0], q[1], q[2], 0.15)
		_box(city, n.global_transform, Vector3(4.6, 3.0, 9.6))

# what makes it a ship and not a wall: a long prow, engine housings, swept tail fins, launch rails, belly keels
static func _lines(city: City, g: Geo, at: Transform3D) -> void:
	# the prow runs out past the deck in two horns with a keel between them
	for s in [-1.0, 1.0]:
		g.pull(Geo.P([96, 4.6 * s, 100, 9.4 * s, 122, 5.4 * s, 127, 3.2 * s, 122, 2.2 * s, 101, 2.6 * s]), [0, 1, 1, 11, 1, 0], 4.6, Interior.up(Vector3(0, 6.6, 0)), 1)
		_box(city, at * Transform3D(Basis(), Vector3(110, 4.0, 5.2 * s)), Vector3(26, 5.0, 5.0))
	g.pull(Geo.P([92, 0.3, 101, 0.3, 114, 4.4, 117, 6.6, 100, 9.4, 92, 9.4]), [0, 0, 12, 1, 1, 0], 4.6, Transform3D(), 1)
	# engine housings either side of the stern, higher than the deck
	for s in [-1.0, 1.0]:
		var o := PackedVector2Array()
		for i in 12: o.append(Vector2(cos((i + 0.5) * TAU / 12.0), sin((i + 0.5) * TAU / 12.0)) * Vector2(5.0, 4.8))
		for q in [[-88.0, 14.0, 0.0], [-103.0, 12.0, 0.4]]: g.pull(o, [1, 1, 11, 1, 1, 0], q[1], Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(q[0], 11.6, 21.5 * s)), 0)
		g.pull(o, [0, 14, 0], 1.0, Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3(1.0, 0.9, 0.9)), Vector3(-95.6, 11.6, 21.5 * s)), 0)
		g.pull(Geo.P([-81.2, 7.2, -74.0, 9.4, -70.0, 11.0, -74.0, 14.0, -81.2, 16.0]), [0, 1, 1, 1, 0], 7.0, Transform3D(Basis(), Vector3(0, 0, 21.5 * s)), 1)
		g.pull(o, [0, 14, 0, 0, 0], 3.0, Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 0.9), Vector3(-110.4, 11.6, 21.5 * s)), 10)
		_box(city, at * Transform3D(Basis(), Vector3(-97.0, 7.2, 21.5 * s)), Vector3(32, 8.6, 9.4))
		# a tail fin swept back over each housing
		g.pull(Geo.P([15, 0, -7, 0, -17, 13, -18, 15.5, -12, 15.5, 6, 3]), [0, 1, 1, 14, 1, 1], 1.1, Transform3D(Basis(Vector3.RIGHT, 0.28 * s), Vector3(-101, 15.4, 21.5 * s)), 1)
		g.pull(Geo.P([-8, 8.0, -12.2, 8.0, -15.4, 12.2, -11.4, 12.2]), [11], 1.2, Transform3D(Basis(Vector3.RIGHT, 0.28 * s), Vector3(-101, 15.4, 21.5 * s)), 11)
	# launch rails along the front half of the deck
	for z in [-3.2, 3.2]: g.pull(Geo.P([-0.28, 0, 0.28, 0, 0.2, 0.14, -0.2, 0.14]), [0, 0, 12, 0], 62.0, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(48.0, DECK + 0.01, z)), 0)
	# landing feet, splayed along both sides
	for x in [-77.0, -21.0, 21.0, 77.0]:
		for s in [-1.0, 1.0]:
			if s > 0.0 and absf(absf(x) - 77.0) < 1.0: continue
			g.pull(Geo.P([1.0 * s, 4.2, 3.2 * s, 4.4, 6.2 * s, 0.7, 7.4 * s, 0.6, 7.6 * s, 0.0, 4.4 * s, 0.0, 4.2 * s, 0.8]), [0, 1, 0, 1, 0, 0, 1], 1.9, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x, 0, 19.0 * s)) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) if false else Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(x, 0, 19.0 * s)), 0)

static func _island(city: City, g: Geo, at: Transform3D) -> void:      # the command tower, at the back edge of the deck
	var x := -22.0
	g.pull(Geo.P([-19.0, DECK, -9.0, DECK, -8.6, DECK + 0.8, -9.4, DECK + 5.4, -10.0, DECK + 6.0, -18.2, DECK + 6.0, -19.0, DECK + 5.0]), [0, 0, 1, 0, 0, 1, 1], 26.0, Interior.along(x), 1)
	g.pull(Geo.P([-18.4, DECK + 6.0, -10.4, DECK + 6.0, -9.0, DECK + 8.0, -8.7, DECK + 8.2, -9.6, DECK + 10.2, -10.2, DECK + 10.6, -17.6, DECK + 10.6, -18.4, DECK + 9.8]), [0, 0, 12, 3, 0, 1, 1, 1], 17.0, Interior.along(x + 2.0), 1)
	g.pull(Geo.P([-17.0, DECK + 10.6, -11.6, DECK + 10.6, -12.2, DECK + 13.6, -13.0, DECK + 14.0, -16.4, DECK + 14.0]), [0, 1, 0, 1, 1], 8.0, Interior.along(x - 1.0), 1)
	for q in [[-24.0, 9.0, 0.22], [-20.0, 6.0, 0.14], [-27.0, 4.0, 0.3]]: g.pull(Geo.P([-q[2], -q[2], q[2], -q[2], q[2], q[2], -q[2], q[2]]), [0, 1], q[1], Interior.up(Vector3(q[0], DECK + 14.0 + q[1] * 0.5, -14.4)), 14, 0.5)
	for q in [[-31.0, 7.0], [-13.0, 5.5]]: g.pull(Geo.P([-18.6, DECK + 5.8, -9.8, DECK + 5.8, -10.6, DECK + 5.8 + q[1], -12.4, DECK + 6.4 + q[1], -17.8, DECK + 5.4 + q[1]]), [0, 0, 11, 1, 1], 2.2, Interior.along(q[0]), 1)
	g.pull(Geo.P([-4.2, -0.2, 4.2, -0.2, 4.6, 0.3, 4.2, 1.5, -4.2, 1.5, -4.6, 0.3]), [0, 1, 0, 14, 0, 1], 0.5, Transform3D(Basis(Vector3.UP, 0.5), Vector3(-22.0, DECK + 17.5, -14.4)), 0)
	for q in [[26.0, 6.0, 9.6, 0.0, -14.0], [17.0, 4.6, 9.0, 6.0, -14.0], [8.0, 3.4, 5.4, 10.6, -14.4]]: _box(city, at * Transform3D(Basis(), Vector3(x, DECK + q[3], q[4])), Vector3(q[0], q[1], q[2]))
	city.game.nav.block_box(at * Transform3D(Basis(), Vector3(x, 0, -14.0)), Vector2(26.5, 10.6), 0.8)

static func _box(city: City, t: Transform3D, size: Vector3) -> void: city.box(t, size, true)
static func _on(city: City, t: Transform3D, size: Vector3) -> void:      # stands on the deck and people walk round it
	city.box(t, size, true)
	city.game.nav.block_box(Transform3D(t.basis, t.origin * Vector3(1, 0, 1)), Vector2(size.x, size.z), 0.5)

# --- the streets between them ---------------------------------------------------------------------------------------
static func _breach_mesh() -> ArrayMesh:        # a wall thrown across a gap, marked where it is weak
	var g := Geo.new()
	var a := Interior.along(0.0)
	g.pull(Geo.P([-0.75, 0, 0.75, 0, 0.8, 0.5, 0.45, 0.8, 0.42, 4.8, 0.62, 5.0, 0.62, 5.4, -0.62, 5.4, -0.62, 5.0, -0.42, 4.8, -0.45, 0.8, -0.8, 0.5]), [0, 0, 0, 1, 0, 14, 0, 14, 0, 1, 0, 0], 11.0, a, 1)
	for s in [-1.0, 1.0]:
		for i in 5: g.pull(Geo.P([-0.5, 0, 0.1, 0, 0.75, 1.1, 0.15, 1.1]), [11], 0.04, Transform3D(Basis(), Vector3(-3.4 + i * 1.6, 2.1, 0.46 * s)), 11)
		for x in [-5.1, 0.0, 5.1]: g.pull(Geo.P([x - 0.25, 0, x + 0.25, 0, x + 0.2, 0.3 , x - 0.2, 0.3]), [0, 1, 0, 1], 5.0, Transform3D(Interior.up(Vector3.ZERO).basis, Vector3(0, 2.5, 0.42 if s > 0.0 else -0.72)), 0)
	return g.done()

static func _town(city: City) -> void:
	var game: Node = city.game
	var list := HALF_CITY.duplicate()
	for q in HALF_CITY: list.append([q[0], -q[1], -q[2], q[3] + 180])
	city.place(list)
	var wm := _breach_mesh()
	var r := RandomNumberGenerator.new(); r.seed = 8
	var seeds := []
	for i in 12: seeds.append(Vector3(-4.6 + (i % 6) * 1.85 + r.randf_range(-0.6, 0.6), 1.3 + (i / 6) * 2.7 + r.randf_range(-0.7, 0.7), 0))
	var cells := Shatter.cells(Shatter.soup(wm, 0, Transform3D()), seeds)
	var ws := []
	for q in BREACH: ws.append(City.T(q[0], q[1], q[2]))
	for t in city.both(ws):
		var root := Node3D.new()
		var w := MeshInstance3D.new()
		w.name = "whole"; w.mesh = wm; root.add_child(w)
		for c in cells:
			var m := MeshInstance3D.new()
			m.mesh = c.mesh; m.position = c.center; root.add_child(m)
		var s := Structure.new()
		city.add_child(s)
		s.transform = t
		s.raise(game, "breach", root, city._skins[7], 330.0, false, 1.0)
		city.structures.append(s)
		game.nav.block_box(t, Vector2(11.0, 1.6), 0.6, s)
	city.place([["neo_pad", 0, 0, 0]])
	# the outer walls
	var bast := []
	for i in 28:
		var z := -108.0 + i * 8.0
		bast.append(City.T(106.0, z, 0)); bast.append(City.T(-106.0, z, 180))
	city.many(Geo.bastion(), city._skins[4], bast)
	for t in bast: city.box(t, Vector3(2.4, 4.4, 8.0))
	# cover down the lanes: long left lane for the sniper, wrecks in the middle, a crooked right lane
	var box := []; var bars := []; var plant := []
	for q in [[-76, -30, 0], [-64, -44, 90], [-66, -12, 20], [63, -40, 0], [77, -26, 0], [66, -14, 90], [74, -50, 80], [-5, -48, 90], [6, -30, 0], [-34, -74, 90], [34, -76, 0], [30, -68, 90], [-52, -84, 0], [52, -82, 20], [35, -40, 40], [-36, -40, 100], [-34, -22, 10], [34, -22, 80]]: box.append(City.T(q[0], q[1], q[2]))
	for q in [[-73, -58, 90], [-67, -36, 84], [-74, -20, 95], [-70, -4, 90], [68, -58, 90], [73, -38, 86], [66, -30, 92], [71, -6, 90], [-4, -60, 90], [4, -56, 84], [-6, -38, 95], [5, -20, 90], [-3, -70, 88], [-30, -62, 0], [30, -62, 4], [-52, -64, 0], [50, -60, 0], [-45, 0, 0], [-25, -2, 5], [82, -62, 0], [-82, -62, 0], [14, -78, 0], [-14, -76, 0], [-60, -90, 90], [60, -92, 90], [12, -90, 0]]: bars.append(City.T(q[0], q[1], q[2]))
	for q in [[-12, -68.5, 90], [13, -69, 90], [-57.8, -57, 0], [57.8, -57, 0]]: plant.append(City.T(q[0], q[1], q[2]))
	box = city.both(box); bars = city.both(bars); plant = city.both(plant)
	city._boxes(box, 1)
	var top := []
	for i in [0, 3, 7, 10, 18, 21, 25, 28]: top.append(box[i] * Transform3D(Basis(Vector3.UP, 0.12), Vector3(0, 2.72, 0)))
	city._boxes(top, 3)
	city.many(Geo.barrier(), city._skins[7], bars)
	for t in bars: city.box(t, Vector3(0.8, 1.06, 3.0))
	city.many(Geo.planter(), city._skins[2], plant)
	for t in plant: city.box(t, Vector3(2.2, 0.78, 4.0))
	Stage._trees(city, plant)
	# fuel cells: they go up and take what's beside them along
	var tanks := city.both([City.T(80, -40), City.T(-61, -26), City.T(9, -44), City.T(-22, -66), City.T(44, -68), City.T(-79, -70)])
	city.many(Geo.tank(), city._skins[0], tanks)
	for t in tanks: city.props.append({"body": city.box(t, Vector3(3.3, 5.2, 3.3)), "hp": 160.0, "r": 10.0, "dmg": 190.0, "mm": null})
	# lamps along the lanes
	var lamps := []
	for l in LANES:
		for i in range(-4, 5):
			var z := i * 26.0 + 13.0
			if absf(z) > 90.0 or absf(absf(z) - 62.0) < 7.0 or absf(z) < 9.0: continue
			for s in [-1.0, 1.0]: lamps.append(City.T(l + s * 9.0, z, 180 if s > 0 else 0).scaled_local(Vector3.ONE * 2.2))
	var lm := city.skin(2); lm.set_shader_parameter("accent", Color(1.0, 0.86, 0.62))
	city.many(load(City.C + "lamp.res"), lm, lamps, false, 170.0)

# what each ship launches: [kind, x, z, height] in the ship's own space
const GARAGE := [["jet", 62.0, -8.0, DECK], ["jet", 40.0, -10.0, DECK], ["mech", -35.0, 31.0, 0.0], ["walker", 35.0, 33.0, 0.0], ["bike", -22.0, 28.0, 0.0], ["bike", 22.0, 28.0, 0.0], ["board", -46.0, -8.0, DECK], ["board", 10.0, -12.0, DECK]]
static func garage(g: Node) -> void:
	for t in 2:
		for q in GARAGE: Vehicle.put(g, q[0], ship(t) * City.T(q[1], q[2], 180, q[3]), t)
