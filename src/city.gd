class_name City
extends Node3D
# Builds the battlefield from Plan: streets, towers, skyway, bases, gardens, market, power yard, cars and cover.
const WALLS := [Color(0.6, 0.615, 0.63), Color(0.53, 0.56, 0.595), Color(0.62, 0.61, 0.585), Color(0.56, 0.575, 0.585), Color(0.6, 0.62, 0.65)]
const BRICKS := [Color(0.3, 0.11, 0.075), Color(0.2, 0.125, 0.1), Color(0.36, 0.2, 0.12), Color(0.17, 0.17, 0.19)]
const NEON := [Color(0.1, 0.65, 1.0), Color(1.0, 0.16, 0.4), Color(1.0, 0.5, 0.08), Color(0.15, 0.95, 0.6), Color(0.62, 0.28, 1.0)]
const PAINTS := [Color(0.62, 0.64, 0.67), Color(0.05, 0.16, 0.36), Color(0.03, 0.035, 0.045), Color(0.7, 0.26, 0.03), Color(0.5, 0.52, 0.55)]
const C := "res://assets/city/"
const N := "res://assets/nature/"
var game: Node
var structures: Array = []
var props: Array = []          # {body, hp, kind, ...} things that blow up on their own
var ground: ShaderMaterial
var beam: ShaderMaterial
var flags: Array = []
var ship_tops: Array = []      # painted decks of the two carriers
var deck: Array = []           # things standing on the skyway; they drop when it goes
var ash_img: Image
var ash_tex: ImageTexture
var _r := RandomNumberGenerator.new()
var _skins: Array = []

func skin(i: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/city.gdshader")
	m.set_shader_parameter("wall", WALLS[i % 5])
	m.set_shader_parameter("brick", BRICKS[(i * 3) % 4])
	m.set_shader_parameter("paint", PAINTS[(i * 2) % 5])
	m.set_shader_parameter("neon", NEON[(i * 2 + 1) % 5])
	m.set_shader_parameter("roof", Color(0.11, 0.12, 0.14))
	m.set_shader_parameter("accent", Color(0.08, 0.78, 1.0) if i % 3 != 2 else Color(1.0, 0.4, 0.07))
	m.set_shader_parameter("seed", i * 3.7 + 1.0)
	return game.day.watch(m)

func many(mesh: Mesh, mat: Material, xf: Array, shadow := true, far := 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	if far > 0.0: mi.visibility_range_end = far
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func box(at: Transform3D, size: Vector3, soft := false) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position.y = size.y * 0.5
	b.add_child(cs)
	add_child(b)
	b.global_transform = at
	if not soft: game.nav.block_box(at, Vector2(size.x, size.z), 0.5, b)
	if at.origin.y < 0.5: shade(at, Vector2(size.x, size.z), 1.9, 0.75)
	return b

static func T(x: float, z: float, deg := 0.0, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), Vector3(x, y, z))

func both(list: Array) -> Array:       # the same things for the other team, turned half round
	var out := list.duplicate()
	for t in list: out.append(Transform3D(Basis(Vector3.UP, PI)) * t)
	return out

func build(g: Node) -> void:
	game = g
	_r.seed = 7
	for i in 9: _skins.append(skin(i))
	match Plan.level:
		"city":
			_ground()
			_buildings()
			_skyway()
			_bases()
			_places()
			_streets()
			_skyline()
			shade(T(0, 0), Vector2(140, 11), 7.0, 0.55)
		"carriers":
			_ground()
			Carriers.build(self)
			_skyline()
		"mesa":
			_ground()
			_bases()
			Mesa.build(self)
		_:
			_ground()
			Stage.build(self)
			_skyline()
	ash_tex.update(ash_img)

func _ground() -> void:
	ground = ShaderMaterial.new()
	ground.shader = preload("res://shaders/ground.gdshader") if Plan.level in ["city", "carriers"] else preload("res://shaders/field.gdshader")
	if Plan.staged():
		ground.set_shader_parameter("style", 1.0)
		if Plan.level == "foundry": ground.set_shader_parameter("site", [Vector4(Rounds.SITES[0].x, Rounds.SITES[0].z, 6.0, 1.0), Vector4(Rounds.SITES[1].x, Rounds.SITES[1].z, 6.0, 2.0)])
		else: ground.set_shader_parameter("site", [Vector4(Rounds.SAFE.x, Rounds.SAFE.z, 6.0, 3.0), Vector4(0, 0, 0, 0)])
		var im := Image.create(Stage.H, Stage.W, false, Image.FORMAT_L8)
		for r in Stage.H: for c in Stage.W: im.set_pixel(Stage.H - 1 - r, c, Color.WHITE if Stage.open(Stage.at(r, c)) and Stage.inside(r, c) else Color.BLACK)
		ground.set_shader_parameter("plan", ImageTexture.create_from_image(im))
	ground.set_shader_parameter("dirt", load("res://assets/homelancer/ground/dirt.jpg"))
	ground.set_shader_parameter("grass", load("res://assets/homelancer/ground/grass.jpg"))
	var rx := PackedVector2Array(); var rz := PackedVector2Array()
	for r in Plan.ROAD_X: rx.append(Vector2(r[0], r[1]))
	for r in Plan.ROAD_Z: rz.append(Vector2(r[0], r[1]))
	ground.set_shader_parameter("rx", rx)
	ground.set_shader_parameter("rz", rz)
	var away := 0.0 if Plan.level == "city" else 5000.0
	ground.set_shader_parameter("park", [Vector4(93 + away, -31, 23, 23), Vector4(-93 + away, 31, 23, 23), Vector4(-22 + away, -20, 9, 9), Vector4(22 + away, 20, 9, 9), Vector4(0, 0, -99, -99), Vector4(0, 0, -99, -99), Vector4(0, 0, -99, -99), Vector4(0, 0, -99, -99)])
	var fa := PackedVector2Array()
	for f in Plan.FLAGS: fa.append(Vector2(f[2].x, f[2].z))
	ground.set_shader_parameter("flag_at", fa)
	ground.set_shader_parameter("half_map", Plan.HALF)
	ash_img = Image.create(int(Plan.HALF.x * 2.0), int(Plan.HALF.y * 2.0), false, Image.FORMAT_RG8)
	ash_tex = ImageTexture.create_from_image(ash_img)
	ground.set_shader_parameter("ash", ash_tex)
	game.day.watch(ground)
	var pm := PlaneMesh.new()
	pm.size = Vector2(1100, 1300)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = ground
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	b.add_child(cs)
	add_child(b)

func stain(at: Vector3, r: float, k: float) -> void:
	var c := Vector2(at.x + Plan.HALF.x, at.z + Plan.HALF.y)
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if x < 0 or y < 0 or x >= ash_img.get_width() or y >= ash_img.get_height(): continue
			var d := Vector2(x, y).distance_to(c) / r
			if d < 1.0:
				var v := ash_img.get_pixel(x, y).r
				var w := maxf(v, k * (1.0 - d * d))
				ash_img.set_pixel(x, y, Color(w, ash_img.get_pixel(x, y).g, 0))
	ash_tex.update(ash_img)

# ambient occlusion baked once: how much sky each square metre of ground loses to the walls beside it
func shade(t: Transform3D, size: Vector2, reach: float, k := 1.0, on := true) -> void:
	var inv := t.affine_inverse()
	var h := size * 0.5
	var r := h.length() + reach
	for y in range(maxi(0, int(t.origin.z + Plan.HALF.y - r)), mini(ash_img.get_height() - 1, int(t.origin.z + Plan.HALF.y + r)) + 1):
		for x in range(maxi(0, int(t.origin.x + Plan.HALF.x - r)), mini(ash_img.get_width() - 1, int(t.origin.x + Plan.HALF.x + r)) + 1):
			var q := inv * Vector3(x - Plan.HALF.x + 0.5, t.origin.y, y - Plan.HALF.y + 0.5)
			var d := Vector2(maxf(absf(q.x) - h.x, 0.0), maxf(absf(q.z) - h.y, 0.0)).length()
			if d < reach:
				var c := ash_img.get_pixel(x, y)
				var v := k * pow(1.0 - d / reach, 2.0)
				ash_img.set_pixel(x, y, Color(c.r, maxf(c.g, v) if on else c.g * (d / reach), 0))

func _buildings() -> void:
	place(Plan.buildings())

func place(list: Array) -> void:
	var scenes := {}
	for i in list.size():
		var q: Array = list[i]
		if q[0] == "office":
			_office(q, i)
			continue
		if not scenes.has(q[0]): scenes[q[0]] = load("res://assets/ruins/%s.scn" % q[0])
		var s := Structure.new()
		add_child(s)
		s.transform = T(q[1], q[2], q[3])
		var k: Array = Plan.KIND[q[0]]
		s.raise(game, q[0], scenes[q[0]].instantiate(), _skins[(i * 5 + i / 9) % 9], k[0], k[1], Plan.S)
		structures.append(s)
		game.nav.block_box(s.transform, Vector2(s.size.x, s.size.z) * 0.94, 0.6, s)
		shade(s.transform, Vector2(s.size.x, s.size.z), 5.5)

func _office(q: Array, i: int) -> void:
	var o := Interior.office()
	var root := Node3D.new()
	var w := MeshInstance3D.new()
	w.name = "whole"
	w.mesh = o.whole
	root.add_child(w)
	for p in o.parts:
		var m := MeshInstance3D.new()
		m.mesh = p.mesh
		m.position = p.center
		root.add_child(m)
	var s := Structure.new()
	add_child(s)
	s.transform = T(q[1], q[2], q[3])
	s.bag = o
	var k: Array = Plan.KIND["office"]
	s.raise(game, "office", root, _skins[[0, 3, 4, 1][i % 4]], k[0], k[1], 1.0)
	s.size = o.size
	structures.append(s)
	game.nav.block_box(s.transform, Vector2(Interior.W, Interior.D), 0.6, s)
	shade(s.transform, Vector2(Interior.W, Interior.D), 4.0)
	s.home = Rooms.new()
	s.home.setup(game, s)

func _skyway() -> void:
	# an elevated road over the plaza, east to west. Every stretch between two legs can be shot down.
	var turned := Basis(Vector3.UP, PI * 0.5)
	var mesh := Geo.span(20.0)
	var soup := Shatter.soup(mesh, 0, Transform3D())
	var seeds := []
	_r.seed = 11
	for i in 11: seeds.append(Vector3(_r.randf_range(-4.8, 4.8), _r.randf_range(-1.6, 0.4), -9.2 + i * 1.84))
	var cells := Shatter.cells(soup, seeds)
	var cap := Geo.pillar(Plan.DECK_Y - 2.0)
	for i in 7:
		var x := -60.0 + i * 20.0
		var root := Node3D.new()
		var w := MeshInstance3D.new()
		w.name = "whole"
		w.mesh = mesh
		root.add_child(w)
		for c in cells:
			var m := MeshInstance3D.new()
			m.mesh = c.mesh
			m.position = c.center
			root.add_child(m)
		var s := Structure.new()
		add_child(s)
		s.transform = Transform3D(turned, Vector3(x, Plan.DECK_Y, 0))
		s.raise(game, "span", root, _skins[1], 900.0, false, 1.0)
		structures.append(s)
	var legs := []
	for i in 8:
		var x := -70.0 + i * 20.0
		if absf(x) > 11.0 or true:
			legs.append(Transform3D(turned, Vector3(x, 0, 0)))
			box(T(x, 0), Vector3(1.7, Plan.DECK_Y - 2.0, 2.8))
	many(cap, _skins[0], legs)
	var l := 50.0
	var rm := Geo.ramp(l, Plan.DECK_Y)
	var f := rm.get_faces()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(f)
	for side in [1.0, -1.0]:
		var b := StaticBody3D.new()
		b.collision_layer = 1
		var mi := MeshInstance3D.new()
		mi.mesh = rm
		mi.material_override = _skins[1]
		var cs := CollisionShape3D.new()
		cs.shape = sh
		b.add_child(mi)
		b.add_child(cs)
		add_child(b)
		b.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 * side), Vector3(side * (70.0 + l * 0.5), 0, 0))
		game.nav.block_box(T(side * (70.0 + l * 0.5), 0), Vector2(l, 11.8), 0.5)

func _bases() -> void:
	var wall := []
	for x in [-66.0, -58.0, -50.0, -42.0, -34.0, -26.0, -18.0, 18.0, 26.0, 34.0, 42.0, 50.0, 58.0, 66.0]:
		wall.append(T(x, -199.5, 90))
	for i in 4:
		wall.append(T(-70.5, -204.0 - i * 8.0, 180)); wall.append(T(70.5, -204.0 - i * 8.0, 0))
	wall = both(wall)
	many(Geo.bastion(), _skins[4], wall)
	for t in wall: box(t, Vector3(2.4, 4.4, 8.0))
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		for q in [["neo_pad", -46.0, 216.0], ["neo_pad", 46.0, 216.0], ["neo_hub", -21.0, 226.0]]:
			var b := Structure.new()
			add_child(b)
			b.transform = T(q[1] * -s, q[2] * s, 0 if side == 0 else 180)
			b.raise(game, q[0], load("res://assets/ruins/%s.scn" % q[0]).instantiate(), _skins[2 if side else 0], 99999.0, false, Plan.S)
			structures.append(b)
			game.nav.block_box(b.transform, Vector2(b.size.x, b.size.z) * 0.9, 0.6, b)
	var tb := []
	for x in [-14.0, 14.0]: tb.append(T(x, -202.0, -90, 0.0).scaled_local(Vector3.ONE * 1.8))
	tb = both(tb)
	many(load(C + "turret_base.res"), _skins[0], tb)
	for i in tb.size():
		box(Transform3D(Basis(), tb[i].origin), Vector3(2.6, 2.2, 2.6))

func _boxes(list: Array, tint: int) -> void:     # cargo containers
	many(Geo.container(), _skins[tint], list)
	for t in list: box(t, Vector3(2.5, 2.7, 6.0))

func _places() -> void:
	# A and E share one shape, B and D another, so they stay fair; each has its own dressing
	var cargo := [T(-103, -98, 12), T(-103, -90, 0), T(-82, -96, 90), T(-84, -88, 75), T(-93, -101, 90), T(-98, -84, 40)]
	_boxes(cargo, 1)
	_boxes([T(-103, -90, 0, 2.72), T(-93, -101, 86, 2.72)], 3)
	var tanks := [T(103, 98), T(103, 91.5), T(83, 97), T(83, 90.5), T(94, 102)]
	many(Geo.tank(), _skins[0], tanks)
	for t in tanks:
		props.append({"body": box(t, Vector3(3.3, 5.2, 3.3)), "hp": 160.0, "r": 9.0, "dmg": 170.0, "mm": null})
	_boxes([T(98, 84, 40), T(87, 104, 90)], 3)
	# market stalls round flag D
	var st := []
	for q in [[-103, 40, 90], [-103, 34, 90], [-103, 28, 90], [-83, 24, -90], [-83, 30, -90], [-83, 36, -90], [-96, 45, 180], [-90, 45, 180], [-97, 19, 0], [-90, 19, 0]]:
		st.append(T(q[0], q[1], q[2]))
	many(Geo.kiosk(), _skins[5], st)
	for t in st: box(t, Vector3(2.8, 2.6, 3.6))
	# planters: gardens, plaza island and along the avenue
	var pl := []
	for a in 8: pl.append(Transform3D(Basis(Vector3.UP, -a * TAU / 8.0), Vector3(cos(a * TAU / 8.0), 0, sin(a * TAU / 8.0)) * 13.5 + Vector3(93, 0, -31)))
	for a in 6: pl.append(Transform3D(Basis(Vector3.UP, -(a + 0.5) * TAU / 6.0), Vector3(cos((a + 0.5) * TAU / 6.0), 0, sin((a + 0.5) * TAU / 6.0)) * 8.0))
	for z in [-150, -100, -84]: pl.append_array(both([T(-11.0, z, 0), T(11.0, z, 0)]))
	many(Geo.planter(), _skins[2], pl)
	for t in pl: box(t, Vector3(2.2, 0.78, 4.0))
	_green(pl)
	_masts()

func _masts() -> void:
	# the flag masts
	var masts := []
	for f in Plan.FLAGS: masts.append(Transform3D(Basis(), f[2] + (Vector3(0, 0, 0) if f[0] != "C" else Vector3(0, 0, 7.6 * 0.0))))
	if Plan.level == "city": masts[2].origin = Vector3(0, 0, -9.0)
	many(Geo.pole(), _skins[1], masts)
	for i in 5:
		var fl := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(4.2, 2.4); q.subdivide_width = 10; q.orientation = PlaneMesh.FACE_Z
		fl.mesh = q
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/banner.gdshader")
		fl.material_override = m
		add_child(fl)
		fl.position = masts[i].origin + Vector3(2.25, 9.3, 0)
		flags.append(fl)

func _leaf(pic: String, low: Color, high: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/leaf.gdshader")
	m.set_shader_parameter("pic", load(N + "tex/%s.png" % pic))
	m.set_shader_parameter("low", low)
	m.set_shader_parameter("high", high)
	return m

func _bark(pic: String, tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/solid.gdshader")
	m.set_shader_parameter("pic", load(N + "tex/%s.jpg" % pic))
	m.set_shader_parameter("tint", tint)
	return m

func _green(planters: Array) -> void:
	var trees := {"maple_a": [], "maple_b": [], "birch": []}
	var spots := []
	for z in [76, 111, 140, 152, 174]:
		for x in [-70.5, 70.5, -53.5, 53.5]: spots.append(Vector2(x, -z)); spots.append(Vector2(-x, z))
	for q in [[76, -44], [76, -36], [76, -18], [84, -16], [101, -34], [84, -39], [101, -27], [97, -16], [-22, -21], [-15, -25], [-27, -15]]:
		spots.append(Vector2(q[0], q[1])); spots.append(Vector2(-q[0], -q[1]) + (Vector2(3, 0) if q[0] > 80 else Vector2.ZERO))
	var i := 0
	for p in spots:
		if Plan.on_road(p, 1.0) or p.distance_to(Vector2(-93, 31)) < 13.5: continue
		var k: String = ["maple_a", "maple_b", "birch"][i % 3]
		var s := _r.randf_range(1.0, 1.35)
		trees[k].append(T(p.x, p.y, _r.randf() * 360.0).scaled_local(Vector3.ONE * s))
		box(T(p.x, p.y), Vector3(0.7, 4.0, 0.7), true)
		i += 1
	for k in trees:
		var mesh: Mesh = load(N + k + ".res").duplicate()
		var mp: bool = k.begins_with("maple")
		for s in mesh.get_surface_count():
			# the leaf surface is the wide one
			var bx: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			var wide := 0.0
			for v in bx: wide = maxf(wide, absf(v.x))
			mesh.surface_set_material(s, null)
		var a0 := _spread(mesh, 0); var a1 := _spread(mesh, 1)
		var lf := _leaf("MapleTree_Leaves" if mp else "BirchTree_Leaves", Color(0.04, 0.09, 0.02), Color(0.3, 0.42, 0.1))
		var bk := _bark("MapleTree_Bark" if mp else "BirchTree_Bark", Color(0.75, 0.7, 0.65))
		mesh.surface_set_material(0, lf if a0 > a1 else bk)
		mesh.surface_set_material(1, bk if a0 > a1 else lf)
		many(mesh, null, trees[k], true, 210.0)
	var bush := []
	for t in planters:
		for z in [-1.2, 0.0, 1.2]:
			bush.append(t * Transform3D(Basis(Vector3.UP, PI * 0.5 + _r.randf_range(-0.3, 0.3)).scaled(Vector3(0.75, 0.8, 1.0)), Vector3(0, 0.7, z)))
	many(load(N + "bush_low.res"), _leaf("Bush_Leaves", Color(0.03, 0.08, 0.02), Color(0.22, 0.36, 0.08)), bush, false, 120.0)

func _spread(m: Mesh, s: int) -> float:
	var sum := 0.0
	var v: PackedVector3Array = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
	for p in v: sum += absf(p.x) + absf(p.z)
	return sum / v.size()

func _streets() -> void:
	# lamps both sides of every street, where the pools of light on the ground expect them
	var lamps := []
	var g := Plan.LAMP_GAP
	for r in Plan.ROAD_X:
		for i in range(-9, 10):
			var z := i * g
			if Plan.on_road(Vector2(9999, z), 6.0) or absf(z) > 196.0: continue
			for s in [-1.0, 1.0]:
				var p := Vector2(r[0] + s * (r[1] + 1.3), z)
				if p.length() > 29.0 and absf(p.x) < 135: lamps.append(T(p.x, p.y, 180 if s > 0 else 0).scaled_local(Vector3.ONE * 2.2))
	for r in Plan.ROAD_Z:
		for i in range(-5, 6):
			var x := i * g
			if Plan.on_road(Vector2(x, 9999), 6.0): continue
			for s in [-1.0, 1.0]:
				var p := Vector2(x, r[0] + s * (r[1] + 1.3))
				if p.length() > 29.0 and not (r[0] == 0.0): lamps.append(T(p.x, p.y, 90 if s > 0 else -90).scaled_local(Vector3.ONE * 2.2))
	var lm := skin(2)
	lm.set_shader_parameter("accent", Color(1.0, 0.86, 0.62))
	many(load(C + "lamp.res"), lm, lamps, false, 170.0)
	# light beams: a soft cone under every lamp, faint, stronger at night and in the haze
	var beams := []
	for t in lamps: beams.append(Transform3D(Basis(), t * Vector3(0.98, 3.02, 0)))
	beam = ShaderMaterial.new()
	beam.shader = preload("res://shaders/beam.gdshader")
	many(_cone(6.6, 3.1), game.day.watch(beam), beams, false, 120.0)
	var sig := []
	for rx in Plan.ROAD_X:
		for rz in Plan.ROAD_Z:
			if rx[0] == 0.0 and rz[0] == 0.0 or absf(rx[0]) > 100: continue
			sig.append(T(rx[0] - rx[1] - 1.0, rz[0] - rz[1] - 1.0, 0).scaled_local(Vector3.ONE * 2.1))
			sig.append(T(rx[0] + rx[1] + 1.0, rz[0] + rz[1] + 1.0, 180).scaled_local(Vector3.ONE * 2.1))
	var sm := skin(1)
	sm.set_shader_parameter("neon", Color(1.0, 0.2, 0.08))
	many(load(C + "signal.res"), sm, sig, false, 150.0)
	# hover cars left where their drivers ran
	_r.seed = 21
	var size := [Vector3(5.0, 1.75, 2.6), Vector3(7.8, 2.9, 2.9), Vector3(8.4, 3.4, 2.9)]
	var cars := []
	for q in [[1, -4.5, -178, 90], [2, 4.6, -160, 88], [1, -5.0, -148, 97], [3, 4.0, -118, 70], [1, -4.4, -104, 92], [2, -4.8, -88, 60], [1, 4.8, -80, -88], [1, 5.2, -48, -70], [2, -4.6, -40, 85], [1, -20, -13, 20],
		[1, -59, -168, 90], [3, -64.6, -145, 90], [1, -59.2, -102, 94], [1, -65, -84, 86], [2, -59, -40, 88], [1, -65, -20, 60], [1, 59, -160, -90], [2, 65, -138, -86], [1, 59, -100, -95], [3, 64.8, -76, -90], [1, 59.4, -34, -80],
		[1, -100, -122, 0], [2, -40, -127.6, 4], [1, -24, -122.2, 180], [1, 32, -127.8, 0], [1, 96, -122.4, 175], [2, 104, -64.6, 2], [1, 34, -59.4, 180], [1, -34, -65, -6], [3, -100, -59.4, 180], [1, -121, -92, 90], [1, 121, -58, 92]]:
		cars.append([q[0], T(q[1], q[2], q[3])])
	for c in cars.duplicate(): cars.append([c[0], Transform3D(Basis(Vector3.UP, PI)) * c[1]])
	var paints := [Color(0.72, 0.74, 0.77), Color(0.4, 0.48, 0.58), Color(0.07, 0.08, 0.1), Color(0.5, 0.05, 0.04), Color(0.06, 0.16, 0.36)]
	var cm := []
	for p in paints:
		var m := skin(cm.size() + 3)
		m.set_shader_parameter("paint", p)
		cm.append(m)
	for i in cars.size():
		var c: Array = cars[i]
		var b := box(c[1], size[c[0] - 1])
		var mi := MeshInstance3D.new()
		mi.mesh = load(C + "veh_%d.res" % c[0])
		mi.material_override = cm[(i * 2 + c[0]) % 5]
		mi.scale = Vector3.ONE * 1.6
		mi.visibility_range_end = 190.0
		b.add_child(mi)
		var pr := {"body": b, "hp": [110.0, 170.0, 150.0][c[0] - 1], "r": [6.0, 7.5, 11.0][c[0] - 1], "dmg": [110.0, 130.0, 190.0][c[0] - 1], "mesh": mi}
		props.append(pr)
		# parked, it is only scenery; it turns into a real vehicle when you get in
		game.uses.append({"who": b, "r": size[c[0] - 1].x * 0.5 + 2.2, "at": func(): return b.global_position + Vector3.UP, "say": func(): return "DRIVE", "ok": func(): return pr.hp > 0.0, "go": func(p):
			props.erase(pr)
			game.nav.clear_block(b)
			game.uses = game.uses.filter(func(u): return u.who != b)
			var v := Vehicle.put(game, "car%d" % c[0], b.global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO), -1, mi.material_override, mi)
			b.queue_free()
			v.enter(p)})
	# barriers: road blocks, corners of cover, the plaza
	var bars := []
	for q in [[-6, -186, 90], [-2.6, -186, 84], [3.4, -183, 95], [6.8, -183, 90], [-6, -130, 88], [5, -120, 96], [-3, -70, 90], [0.4, -69.6, 84], [6, -55, 92], [-6.4, -31, 86], [-3, -31.6, 94], [5.5, -29, 90],
		[-62, -118, 90], [-65, -70, 86], [-59, -55, 92], [-62, -12, 90], [62, -118, 90], [59, -70, 95], [65, -52, 90], [62, -12.5, 88],
		[-90, -125, 4], [-30, -125, 0], [30, -125, -4], [90, -125, 0], [-90, -62, 0], [-30, -62, 3], [30, -62, -3], [90, -62, 0], [-18, -16, 45], [18, -16, -45], [-21, -9, 65], [21, -9, -65],
		[-100, -104, 0], [-88, -82, 90], [-76, -93, 0], [-110, -93, 0], [112, -31, 0], [78, -28, 0], [90, -13, 90]]:
		bars.append(T(q[0], q[1], q[2]))
	bars = both(bars)
	many(Geo.barrier(), _skins[7], bars)
	for t in bars: box(t, Vector3(0.8, 1.06, 3.0))
	# cover up on the skyway
	var up := []
	for q in [[-52, -2.6, 90], [-34, 2.4, 80], [-15, -2.2, 95], [-4, 2.8, 90], [22, -2.5, 88], [40, 2.4, 95], [57, -2.4, 90]]:
		up.append(T(q[0], q[1], q[2] - 90, Plan.DECK_Y))
	for i in up.size(): _on_deck(up[i], Geo.barrier(), _skins[7], Vector3(0.8, 1.06, 3.0))
	for q in [[-43, -2.8, 0, 1], [8, 2.7, 180, 1], [31, -2.6, 4, 2]]:
		_on_deck(T(q[0], q[1], q[2], Plan.DECK_Y), load(C + "veh_%d.res" % q[3]), cm[q[3]], size[q[3] - 1], 1.6)
	# signs of light hanging over the street
	var hq := QuadMesh.new()
	hq.size = Vector2(9, 5)
	for q in [[-13, 13, -96, 60], [13, 11, -58, -60], [-54, 10, -46, 80], [54, 14, -96, -80], [0, 19, -14, 0]]:
		for s in [1.0, -1.0]:
			var m := MeshInstance3D.new()
			m.mesh = hq
			var hm := ShaderMaterial.new()
			hm.shader = preload("res://shaders/holo.gdshader")
			hm.set_shader_parameter("seed", float(q[0] + s))
			m.material_override = hm
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
			m.position = Vector3(q[0] * s, q[1], q[2] * s)
			m.rotation_degrees.y = q[3] + (0 if s > 0 else 180)

func _cone(h: float, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var a := i * TAU / 14.0; var b := (i + 1) * TAU / 14.0
		var p := [Vector3(cos(a) * 0.22, 0, sin(a) * 0.22), Vector3(cos(b) * 0.22, 0, sin(b) * 0.22), Vector3(cos(b) * r, -h, sin(b) * r), Vector3(cos(a) * r, -h, sin(a) * r)]
		for j in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(p[j].x, 0, p[j].z).normalized())
			st.set_uv(Vector2(0, 0.0 if j < 2 else 1.0))
			st.add_vertex(p[j])
	return st.commit()

func _on_deck(t: Transform3D, mesh: Mesh, mat: Material, sz: Vector3, k := 1.0) -> void:
	var b := box(t, sz, true)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.scale = Vector3.ONE * k
	mi.visibility_range_end = 190.0
	b.add_child(mi)
	deck.append(b)

func _skyline() -> void:
	_r.seed = 6
	var lists := [[], [], [], [], [], [], [], []]
	for gx in range(-9, 10):
		for gz in range(-13, 14):
			var c := Vector2(gx * 42.0, gz * 42.0)
			var out := maxf(absf(c.x) - Plan.HALF.x, absf(c.y) - Plan.HALF.y - 20.0)
			if out < (14.0 if Plan.level != "carriers" else 75.0) or out > 215.0: continue
			var tall := _r.randf() < 0.32 + out * 0.002
			var k := _r.randi_range(0, 4) if tall else 5 + _r.randi_range(0, 2)
			var s := 3.0 * (_r.randf_range(0.7, 1.15) if tall else _r.randf_range(1.2, 1.7))
			lists[k].append(Transform3D(Basis(Vector3.UP, PI * 0.5 * _r.randi_range(0, 3)).scaled(Vector3(3.6, s, 3.6)), Vector3(c.x + _r.randf_range(-6, 6), 0, c.y + _r.randf_range(-6, 6))))
	for i in 8:
		var m := skin(i)
		m.set_shader_parameter("by_place", 1.0)
		if not lists[i].is_empty(): many(load(C + "far_%d.res" % (i + 1)), m, lists[i], false)
