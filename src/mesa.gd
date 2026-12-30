class_name Mesa
extends RefCounted
# The second Conquest map: a desert pass between red rocks. Same rules as the city: whatever stands in one half
# stands turned round in the other. Few buildings, long views, rocks for cover, room for machines.
const ROCKS := [       # mesh, x, z, turn, size
	["mesa_1", -46, -122, 20, 2.3], ["mesa_3", -118, -148, 70, 2.4], ["mesa_2", -20, -92, 40, 1.7], ["mesa_3", 46, -128, 10, 2.1], ["mesa_1", 112, -112, 95, 2.4], ["mesa_2", 62, -88, 0, 2.2],
	["mesa_3", 34, -52, 60, 1.5], ["mesa_2", -52, -62, 80, 2.0], ["mesa_1", -118, -50, 35, 2.0], ["mesa_3", -34, -24, 15, 1.5], ["mesa_2", 130, -18, 0, 2.6], ["mesa_3", 56, -14, 120, 1.7], ["mesa_2", 18, -150, 25, 1.4],
	["mesa_3", -78, -168, 0, 1.6], ["mesa_1", 86, -168, 40, 1.7]]
const HOUSES := [["office", -108, -100, 90], ["neo_hub", -70, -92, 20], ["office", 112, -62, -90], ["neo_deck", 74, -40, 0], ["neo_dome", 0, -62, 0], ["neo_pad", -76, -128, 0], ["office", -24, -128, 0], ["neo_hub", 26, -104, 40]]
const BOXES := [[-90, -90, 15], [-82, -112, 80], [-98, -114, 0], [84, -60, 30], [96, -38, 95], [102, -68, 0], [-10, -34, 30], [12, -26, 100], [-6, -10, 60], [44, -70, 0], [-60, -30, 45], [6, -118, 90], [-36, -150, 10], [60, -148, 80]]
const BARS := [[-94, -98, 40], [-80, -102, 95], [88, -46, 20], [98, -56, 80], [-9, -5, 70], [8, -9, 20], [-3, -44, 90], [4, -78, 85], [-5, -108, 95], [5, -140, 88], [-60, -100, 0], [34, -84, 40], [-26, -56, 30], [70, -60, 70], [-14, -20, 45], [18, -8, 0]]

static func build(city: City) -> void:
	var game: Node = city.game
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://shaders/rock.gdshader")
	rock.set_shader_parameter("dirt", load("res://assets/homelancer/ground/dirt.jpg"))
	for i in city._skins.size():      # everything out here has been sandblasted
		city._skins[i].set_shader_parameter("wall", [Color(0.62, 0.55, 0.46), Color(0.55, 0.49, 0.42), Color(0.66, 0.58, 0.48)][i % 3])
		city._skins[i].set_shader_parameter("paint", [Color(0.5, 0.26, 0.1), Color(0.3, 0.32, 0.26), Color(0.42, 0.36, 0.26)][i % 3])
	var by := {}
	for q in ROCKS:
		for s in 2:
			var t := Transform3D(Basis(Vector3.UP, PI * s)) * City.T(q[1], q[2], q[3]).scaled_local(Vector3.ONE * q[4])
			if not by.has(q[0]): by[q[0]] = []
			by[q[0]].append(t)
	# stone arches over the middle of the pass, one each side
	by["arch"] = [City.T(0, -34, 0).scaled_local(Vector3(2.3, 2.6, 2.3)), City.T(0, 34, 180).scaled_local(Vector3(2.3, 2.6, 2.3))]
	for k in by:
		var m: Mesh = load(City.N + k + ".res")
		city.many(m, rock, by[k])
		var f := m.get_faces()
		for t: Transform3D in by[k]:
			var b := StaticBody3D.new()
			b.collision_layer = 1; b.collision_mask = 0
			var sh := ConcavePolygonShape3D.new()
			var g := f.duplicate()
			for i in g.size(): g[i] = t.basis * g[i]
			sh.set_faces(g)
			sh.backface_collision = true
			var cs := CollisionShape3D.new()
			cs.shape = sh
			b.add_child(cs)
			city.add_child(b)
			b.position = t.origin
			var done := {}               # close the ground under it, square by square, up to head height
			for i in range(0, g.size(), 3):
				if minf(g[i].y, minf(g[i + 1].y, g[i + 2].y)) > 2.2: continue
				for a in 7:
					for c in 7 - a:
						var p: Vector3 = g[i] + (g[i + 1] - g[i]) * a / 6.0 + (g[i + 2] - g[i]) * c / 6.0
						if p.y < -0.6 or p.y > 2.4: continue
						var cell: Vector2i = game.nav.cell(p + t.origin)
						if not done.has(cell): done[cell] = 1; game.nav.a.set_point_solid(cell)
			if k != "arch":
				var ab := m.get_aabb()
				var e := t.basis.get_scale().x
				game.nav.block_box(Transform3D(t.basis.orthonormalized(), t.origin), Vector2(ab.size.x, ab.size.z) * e * 0.62, 0.0)
				city.shade(Transform3D(t.basis.orthonormalized(), t.origin), Vector2(ab.size.x, ab.size.z) * e * 0.8, 7.0, 0.8)
	var scenes := {}
	var i := 0
	for q in HOUSES:
		for s in 2:
			var h := [q[0], q[1] * (1 - 2 * s), q[2] * (1 - 2 * s), q[3] + 180 * s]
			i += 1
			if q[0] == "office": city._office(h, i); continue
			if not scenes.has(q[0]): scenes[q[0]] = load("res://assets/ruins/%s.scn" % q[0])
			var b := Structure.new()
			city.add_child(b)
			b.transform = City.T(h[1], h[2], h[3])
			var k: Array = Plan.KIND[q[0]]
			b.raise(game, q[0], scenes[q[0]].instantiate(), city._skins[i % 9], k[0], k[1], Plan.S)
			city.structures.append(b)
			game.nav.block_box(b.transform, Vector2(b.size.x, b.size.z) * 0.94, 0.6, b)
			city.shade(b.transform, Vector2(b.size.x, b.size.z), 5.5)
	var box := []
	for q in BOXES: box.append(City.T(q[0], q[1], q[2]))
	city._boxes(city.both(box), 1)
	var top := []
	for q in [BOXES[1], BOXES[4], BOXES[8]]: top.append(City.T(q[0], q[1], q[2] + 8, 2.72))
	city._boxes(city.both(top), 3)
	var bars := []
	for q in BARS: bars.append(City.T(q[0], q[1], q[2]))
	bars = city.both(bars)
	city.many(Geo.barrier(), city._skins[7], bars)
	for t in bars: city.box(t, Vector3(0.8, 1.06, 3.0))
	# fuel by the wells and the depot: it goes up
	var tanks := city.both([City.T(86, -66), City.T(100, -44), City.T(-96, -90), City.T(-76, -112), City.T(40, -100)])
	city.many(Geo.tank(), city._skins[0], tanks)
	for t in tanks: city.props.append({"body": city.box(t, Vector3(3.3, 5.2, 3.3)), "hp": 160.0, "r": 9.0, "dmg": 170.0, "mm": null})
	# growth, and small stones
	var r := RandomNumberGenerator.new(); r.seed = 4
	var green := city._bark("BirchTree_Bark", Color(0.2, 0.32, 0.14))
	var c := {"cactus_1": [], "cactus_2": [], "cactus_3": []}
	var stones := []
	for n in 420:
		var p := Vector3(r.randf_range(-146, 146), 0, r.randf_range(-196, 196))
		if absf(p.x) < 8.0 or game.nav.a.is_point_solid(game.nav.cell(p)): continue
		if n % 3 == 0:
			var k: String = ["cactus_1", "cactus_2", "cactus_3"][r.randi() % 3]
			var s := r.randf_range(0.8, 1.7)
			c[k].append(City.T(p.x, p.z, r.randf() * 360).scaled_local(Vector3.ONE * s))
			if s > 1.1: city.box(City.T(p.x, p.z), Vector3(0.5, 3.0, 0.5), true)
		else: stones.append(City.T(p.x, p.z, r.randf() * 360, 0.02).scaled_local(Vector3(1.0, r.randf_range(0.5, 1.0), 1.2) * r.randf_range(0.04, 0.16)))
	for k in c: city.many(load(City.N + k + ".res"), green, c[k], true, 130.0)
	city.many(load(City.N + "mesa_3.res"), rock, stones, false, 70.0)
	# the far country
	var far := rock.duplicate()
	far.set_shader_parameter("haze", 0.4)
	var away := {"mesa_1": [], "mesa_2": [], "mesa_3": []}
	for n in 46:
		var a := n * TAU / 46.0 + r.randf_range(-0.05, 0.05)
		var k: String = ["mesa_1", "mesa_2", "mesa_3"][r.randi() % 3]
		var d := r.randf_range(1.0, 1.7)
		var s := r.randf_range(6.0, 11.0)
		away[k].append(City.T(cos(a) * 235.0 * d, sin(a) * 325.0 * d, r.randf() * 360, -2.0).scaled_local(Vector3(s * 1.25, s, s * 1.25)))
	for k in away: city.many(load(City.N + k + ".res"), far, away[k], false)
	city._masts()
