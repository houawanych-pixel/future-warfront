class_name Stage
extends RefCounted
# The tight stages for the round games, drawn as floor plans: one letter is four by four metres.
#   # solid building   . open yard   , room or corridor   d doorway   g window you can shoot out
#   1 2 where each side starts   A B bomb sites   H hostages   S the way out
#   o crate  O tall stack  c container  b barrier  p pillar  T lab bench  t tree
const C := 4.0
const HIGH := 6.4               # outside walls
const ROOM := 3.9               # ceilings
const PLANS := {
"foundry": """################################
#.....o.####........#####......#
#.O.....####..1111..#####..O.o.#
#....o..,,,...1111...,,,,......#
#..B....d,,...1111...,,,d..A...#
#.......####........####....o..#
#o......####..o..b..####.o.....#
#...O...###..........###.....O.#
###..######...####..#######..###
###..#####...######...#####..###
##,,,#####.o.######.o.#####..###
#,,,,,####...######...####....o#
#,,p,,,####gg######gg#####..O.##
#,,,,,d,,,d,,,,,,,,d..#####....#
#,,o,,#,,,#,,p,,p,,#..#####.o..#
##,,,###,,###d####d##.#####....#
##,,####,,##...o......####..o..#
##,,,,,,,,#..o.....b..####....##
###,,,###,#.........o.###....###
#####,###,,d...........,,,...###
#####,,,,,#....o.......,,,..####
######....o...2222222......#####
######........2222222....o.#####
################################""",
"lab": """############################
#,,,,,,,#,,,,,,,,,#,,,,,,,,#
#,T,,T,,#,,T,,T,,,#,,T,,,T,#
#,,,H,,,d,,,2222,,d,,,H,,,,#
#,T,,T,,#,,,2222,,#,,T,,,T,#
#,,,,,,,#,,T,,,T,,#,,,,,,,,#
###d#####g,,g#g,,g#####d####
#,,,,,,,,,,,,,,,,,,,,,,,,,,#
#,,o,p,,,,,p,,,,,p,,,,,p,o,#
#,,,,,,,o,,,,,,,,,,o,,,,,,,#
##d####g,,######,,g#####d###
#,,,,,,#,,#,,,,#,,#,,,,,,,,#
#,,T,,,#,,#,T,,#,,#,,T,,T,,#
#,,,,,,d,,d,,,,d,,d,,,,,,,,#
#,T,,o,#,,#,,,T#,,#,,,o,,,,#
#,,,,,,#,,######,,#,,,,,,,,#
##,,########,,########,,####
#.....................o....#
#..o...t...O...O...t.......#
#............1111......o...#
#..b...S.....1111....b.....#
#..........o......o........#
############################"""}
static var rows: PackedStringArray
static var W := 0
static var H := 0

static func read(name: String) -> void:
	rows = (PLANS[name] as String).split("\n")
	H = rows.size(); W = rows[0].length()

static func at(r: int, c: int) -> String:
	return rows[r][c] if r >= 0 and c >= 0 and r < H and c < W else "#"
static func open(ch: String) -> bool: return ch != "#"
static func inside(r: int, c: int) -> bool:
	var ch := at(r, c)
	if ch in [",", "d", "g", "p", "T"]: return true
	if ch in [".", "#", "t", "b", "c", "O"]: return false
	for q in [[0, 1], [1, 0], [0, -1], [-1, 0]]:           # a thing or a start stands on whatever is round it
		var o := at(r + q[0], c + q[1])
		if o == ",": return true
		if o == ".": return false
	for q in [[0, 2], [2, 0], [0, -2], [-2, 0], [0, 3], [0, -3]]:
		if at(r + q[0], c + q[1]) == ",": return true
	return false
static func pos(r: float, c: float) -> Vector3: return Vector3((H * 0.5 - r - 0.5) * C, 0, (c - W * 0.5 + 0.5) * C)
static func find(ch: String) -> Array:
	var o := []
	for r in H: for c in W: if at(r, c) == ch: o.append(pos(r, c))
	return o
static func mid(l: Array) -> Vector3:
	var s := Vector3.ZERO
	for p in l: s += p
	return s / maxf(1.0, l.size())

# --- the pieces: every one is an outline pulled along the wall ----------------------------------------------------
static func _face(kind: int) -> ArrayMesh:       # four metres of outside wall, looking out along +z from z = 0
	var g := Geo.new()
	var a := Interior.along(0.0)
	var up := Interior.up(Vector3.ZERO)
	g.pull(Geo.P([-0.1, 0, 0.42, 0, 0.42, 0.42, 0.24, 0.62, 0.16, 0.66, 0.16, 3.3, 0.3, 3.42, 0.3, 3.62, 0.16, 3.72, 0.16, 5.7, 0.4, 5.92, 0.46, 6.0, 0.46, 6.34, 0.38, 6.42, -0.1, 6.42]), [0, 0, 0, 1, 1, 1, 0, 12 if kind == 1 else 0, 0, 1, 1, 0, 11, 0, 0], C, a, 0)
	# ribs that break the wall into bays
	for x in [-1.98, 1.98]: g.pull(Geo.P([x - 0.16, 0.1, x + 0.16, 0.1, x + 0.12, 0.34, x - 0.12, 0.34]), [1, 1, 0, 1], 5.1, Transform3D(up.basis, Vector3(0, 3.1, 0)), 0)
	match kind:
		1:      # a barred window with light behind it
			g.pull(Geo.P([-1.3, 0, 1.3, 0, 1.36, 0.06, 1.36, 1.34, 1.3, 1.4, -1.3, 1.4, -1.36, 1.34, -1.36, 0.06]), [0], 0.2, Transform3D(Basis(), Vector3(0, 1.5, 0.2)), 9)
			for x in [-0.85, -0.28, 0.28, 0.85]: g.pull(Geo.P([-0.04, 0, 0.04, 0, 0.04, 1.4, -0.04, 1.4]), [0], 0.1, Transform3D(Basis(), Vector3(x, 1.5, 0.33)), 0)
		2:      # a steel shutter, down
			var o := [0.14, 0.0]
			for i in 11: o.append_array([0.3, 0.02 + i * 0.25, 0.3, 0.16 + i * 0.25, 0.24, 0.2 + i * 0.25, 0.24, 0.25 + i * 0.25])
			o.append_array([0.14, 2.8])
			g.pull(Geo.P(o), [0, 11, 0, 0, 0], 2.7, a, 0)
			g.pull(Geo.P([-1.6, 0, -1.34, 0, -1.34, 2.78, 1.34, 2.78, 1.34, 0, 1.6, 0, 1.6, 3.02, -1.6, 3.02]), [0, 0, 0, 0, 0, 0, 14], 0.34, Transform3D(Basis(), Vector3(0, 0, 0.3)), 0)
		3:      # pipes and a cooling box
			for q in [[-1.15, 0.13], [-0.78, 0.09]]:
				var p := PackedVector2Array()
				for i in 8: p.append(Vector2(q[0], 0.38) + Vector2(cos(i * TAU / 8), sin(i * TAU / 8)) * q[1])
				g.pull(p, [0, 11], 5.4, Transform3D(up.basis, Vector3(0, 3.0, 0)), 0)
			for y in [1.2, 4.5]: g.pull(Geo.P([-1.4, -0.08, -0.55, -0.08, -0.55, 0.08, -1.4, 0.08]), [0], 0.46, Transform3D(Basis(), Vector3(0, y, 0.34)), 0)
			g.pull(Geo.P([0.1, 0, 1.5, 0, 1.56, 0.06, 1.56, 0.84, 1.5, 0.9, 0.1, 0.9, 0.04, 0.84, 0.04, 0.06]), [0, 1, 1, 1], 0.6, Transform3D(Basis(), Vector3(0, 4.1, 0.36)), 1)
			for i in 5: g.pull(Geo.P([0.2, 0.12 + i * 0.15, 1.4, 0.12 + i * 0.15, 1.4, 0.19 + i * 0.15, 0.2, 0.19 + i * 0.15]), [10], 0.05, Transform3D(Basis(), Vector3(0, 4.1, 0.68)), 10)
		4:      # a lit sign over a sealed door
			g.pull(Geo.P([-0.75, 0, 0.75, 0, 0.75, 2.3, 0.6, 2.45, -0.6, 2.45, -0.75, 2.3]), [0], 0.16, Transform3D(Basis(), Vector3(0, 0, 0.26)), 11)
			g.pull(Geo.P([-0.95, 0, -0.78, 0, -0.78, 2.34, -0.62, 2.5, 0.62, 2.5, 0.78, 2.34, 0.78, 0, 0.95, 0, 0.95, 2.4, 0.68, 2.7, -0.68, 2.7, -0.95, 2.4]), [0], 0.3, Transform3D(Basis(), Vector3(0, 0, 0.3)), 0)
			g.pull(Geo.P([-1.5, 0, 1.5, 0, 1.56, 0.06, 1.56, 0.66, 1.5, 0.72, -1.5, 0.72, -1.56, 0.66, -1.56, 0.06]), [0], 0.2, Transform3D(Basis(), Vector3(0, 4.3, 0.34)), 2)
	return g.done()

static func _inner(kind: int) -> ArrayMesh:      # four metres of room wall
	var p := Interior.Piece.new()
	p.inside = true
	p.block([-0.1, 0, 0.1, 0, 0.1, 0.16, 0.06, 0.2, 0.06, 3.4, 0.16, 3.52, 0.16, 3.9, -0.1, 3.9], [0, 0, 0, 16, 0, 1, 0, 0], C, Interior.along(0.0), false)
	for x in [-1.99, 1.99]: p.block([x - 0.1, -0.05, x + 0.1, -0.05, x + 0.07, 0.17, x - 0.07, 0.17], [1], 3.5, Interior.up(Vector3(0, 1.75, 0)), false)
	match kind:
		1:      # a run of cabinets with screens
			p.block([0.05, 0, 0.5, 0, 0.55, 0.06, 0.55, 0.92, 0.5, 0.98, 0.05, 0.98], [0, 1, 11, 0, 1], 2.8, Interior.along(0.0), false)
			for x in [-0.8, 0.1, 1.0]: p.block([0.1, 1.45, 0.14, 1.42, 0.18, 1.95, 0.14, 1.98], [0, 12, 0, 0], 0.7, Interior.along(x), false)
		2:      # a wall of light panels
			for x in [-1.0, 0.0, 1.0]: p.block([0.05, 0.9, 0.12, 0.94, 0.12, 2.9, 0.05, 2.94], [0, 12 if x == 0.0 else 1, 0, 0], 0.78, Interior.along(x), false)
		3:      # pipes along the top and a red cupboard
			for y in [2.75, 3.05]: p.block([0.16, y, 0.26, y - 0.04, 0.32, y + 0.06, 0.26, y + 0.16, 0.16, y + 0.14], [0], C, Interior.along(0.0), false)
			p.block([0.05, 1.0, 0.24, 1.0, 0.27, 1.05, 0.27, 1.75, 0.24, 1.8, 0.05, 1.8], [0, 0, 11, 0, 0], 0.6, Interior.along(0.9), false)
	return p.g.done()

static func _post(h: float, w: float) -> ArrayMesh:
	var b := w * 0.22
	return Geo.new().pull(Geo.P([-w + b, -w, w - b, -w, w, -w + b, w, w - b, w - b, w, -w + b, w, -w, w - b, -w, -w + b]), [1, 0], h, Interior.up(Vector3(0, h * 0.5, 0)), 0).done()

static func _mouth() -> ArrayMesh:               # the way in from the yard to a room: lintel, jambs, a line of light. Looks out along +z
	var g := Geo.new()
	g.pull(Geo.P([-0.3, 3.2, 0.42, 3.2, 0.5, 3.3, 0.5, 3.62, 0.2, 3.74, 0.16, 5.7, 0.4, 5.92, 0.46, 6.34, 0.38, 6.42, -0.3, 6.42]), [0, 0, 14, 0, 1, 1, 11, 0, 0], C, Interior.along(0.0), 0)
	for s in [-1.0, 1.0]: g.pull(Geo.P([1.62 * s, -0.3, 2.02 * s, -0.3, 2.02 * s, 0.4, 1.8 * s, 0.4, 1.62 * s, 0.22]), [0, 1, 0, 1, 1], 3.3, Interior.up(Vector3(0, 1.65, 0)), 0)
	return g.done()

static func _door() -> ArrayMesh:                # a doorway across its cell: passage runs along z
	var p := Interior.Piece.new()
	p.inside = true
	for s in [-1.0, 1.0]:
		p.block([minf(1.25 * s, 2.0 * s), -0.18, maxf(1.25 * s, 2.0 * s), -0.18, maxf(1.25 * s, 2.0 * s), 0.18, minf(1.25 * s, 2.0 * s), 0.18], [16], ROOM, Interior.up(Vector3(0, ROOM * 0.5, 0)), false)
		p.block([1.12 * s - 0.1, -0.26, 1.12 * s + 0.1, -0.26, 1.12 * s + 0.16, 0.0, 1.12 * s + 0.1, 0.26, 1.12 * s - 0.1, 0.26], [0], 2.6, Interior.up(Vector3(0, 1.3, 0)), false)
	p.block([-0.18, 2.5, 0.18, 2.5, 0.18, ROOM, -0.18, ROOM], [0, 16, 0, 16], 2.6, Interior.along(0.0), false)
	p.block([-0.26, 2.45, 0.26, 2.45, 0.26, 2.52, 0.22, 2.68, -0.22, 2.68, -0.26, 2.52], [0, 12, 0, 0, 0, 12], 2.5, Interior.along(0.0), false)
	return p.g.done()

static func _sill() -> ArrayMesh:                # low wall and top beam round a window you can shoot out
	var g := Geo.new()
	g.pull(Geo.P([-0.2, 0, 0.2, 0, 0.2, 0.95, 0.28, 1.0, 0.28, 1.08, -0.28, 1.08, -0.28, 1.0, -0.2, 0.95]), [0, 1, 0, 0, 0, 0, 0, 1], C, Interior.along(0.0), 0)
	g.pull(Geo.P([-0.2, 2.9, 0.2, 2.9, 0.2, ROOM, -0.2, ROOM]), [12, 1, 0, 1], C, Interior.along(0.0), 0)
	for x in [-1.94, 0.0, 1.94]: g.pull(Geo.P([x - 0.06, -0.12, x + 0.06, -0.12, x + 0.06, 0.12, x - 0.06, 0.12]), [0], 1.9, Interior.up(Vector3(0, 2.0, 0)), 0)
	return g.done()

static func crate(s: float) -> ArrayMesh:        # bevelled box with corner irons and a lit seal
	var g := Geo.new()
	var h := s * 0.5
	g.pull(Geo.P([-h + 0.05, 0.02, h - 0.05, 0.02, h, 0.07, h, s - 0.05, h - 0.05, s, -h + 0.05, s, -h, s - 0.05, -h, 0.07]), [0, 11, 11, 0, 11, 0, 11, 11], s, Transform3D(), 11)
	for z in [-h + 0.09, h - 0.09]: g.pull(Geo.P([-h - 0.03, 0, h + 0.03, 0, h + 0.03, s + 0.03, -h - 0.03, s + 0.03]), [0], 0.13, Transform3D(Basis(), Vector3(0, 0, z)), 0)
	g.pull(Geo.P([h, s * 0.42, h + 0.035, s * 0.44, h + 0.035, s * 0.56, h, s * 0.58]), [0, 14, 0, 0], s * 0.5, Transform3D(), 0)
	g.pull(Geo.P([-h, s * 0.58, -h - 0.035, s * 0.56, -h - 0.035, s * 0.44, -h, s * 0.42]), [0, 14, 0, 0], s * 0.5, Transform3D(), 0)
	return g.done()

static func bench() -> ArrayMesh:                # a lab island: sink end, screens, a rack of samples
	var p := Interior.Piece.new()
	p.inside = true
	p.block([-0.5, 0.08, 0.5, 0.08, 0.5, 0.86, 0.6, 0.9, 0.6, 0.98, -0.6, 0.98, -0.6, 0.9, -0.5, 0.86], [0, 1, 0, 0, 1, 0, 0, 1], 3.0, Transform3D(), false)
	p.block([-0.06, 0.98, 0.06, 0.98, 0.06, 1.62, -0.06, 1.62], [0], 2.6, Transform3D(), false)
	for z in [-0.85, 0.0, 0.85]:
		for s in [-1.0, 1.0]: p.block([0.08 * s, 1.1, 0.12 * s, 1.1, 0.12 * s, 1.56, 0.08 * s, 1.56], [0, 12, 0, 12], 0.66, Transform3D(Basis(), Vector3(0, 0, z)), false)
	for i in 6: p.block([-0.44, 0.98, -0.36, 0.98, -0.34, 1.18, -0.46, 1.18], [12, 21, 12, 21], 0.08, Transform3D(Basis(), Vector3(0, 0, -1.2 + i * 0.2)), false)
	return p.g.done()

# --- building it --------------------------------------------------------------------------------------------------
static func build(city: City) -> void:
	var game: Node = city.game
	var lab: bool = Plan.level == "lab"
	var r := RandomNumberGenerator.new(); r.seed = 9
	# skins: warm brick-red steelworks, or a clean white laboratory
	var wall: Array = [Color(0.6, 0.63, 0.66), Color(0.5, 0.56, 0.62)] if lab else [Color(0.56, 0.5, 0.42), Color(0.45, 0.4, 0.35)]
	var skins := []
	for i in 2:
		var m := city.skin(i)
		m.set_shader_parameter("wall", wall[i])
		m.set_shader_parameter("paint", (Color(0.08, 0.3, 0.42) if lab else Color(0.5, 0.17, 0.05)) if i == 0 else (Color(0.42, 0.45, 0.48) if lab else Color(0.44, 0.3, 0.06)))
		m.set_shader_parameter("accent", Color(0.15, 0.8, 1.0) if lab else Color(1.0, 0.55, 0.12))
		m.set_shader_parameter("neon", Color(0.2, 0.85, 0.9) if lab else Color(1.0, 0.42, 0.1))
		skins.append(m)
	var out := {}          # piece -> [transforms, transforms] for the two skins
	var put := func(k: String, t: Transform3D, s := 0) -> void:
		if not out.has(k): out[k] = [[], []]
		out[k][s].append(t)
	var ways := [[0, 1, Vector3(0, 0, 1)], [1, 0, Vector3(-1, 0, 0)], [0, -1, Vector3(0, 0, -1)], [-1, 0, Vector3(1, 0, 0)]]
	var roof := PackedVector3Array()
	var lamps := []
	for y in H:
		for x in W:
			var ch := at(y, x)
			var p := pos(y, x)
			if not open(ch):
				for w in ways:
					var ny: int = y + w[0]; var nx: int = x + w[1]
					if ny < 0 or nx < 0 or ny >= H or nx >= W or not open(at(ny, nx)): continue
					var t := Transform3D(Basis(Vector3.UP, atan2(w[2].x, w[2].z)), p + w[2] * C * 0.5)
					var pick := (y * 7 + x * 13 + (y * x) % 5) % 10
					if inside(ny, nx): put.call("in%d" % ([0, 0, 1, 0, 2, 0, 3, 0, 1, 0][pick] if lab else [0, 3, 0, 0, 3, 0, 1, 0, 0, 3][pick]), t)
					else: put.call("out%d" % [0, 1, 3, 2, 0, 1, 4, 3, 0, 1][pick], t, (y / 6 + x / 7) % 2)
				# posts where two outside faces meet
				for a in 4:
					var u: Array = ways[a]; var v: Array = ways[(a + 1) % 4]
					var ou := at(y + u[0], x + u[1]); var ov := at(y + v[0], x + v[1])
					if open(ou) and open(ov): put.call("postin" if inside(y + u[0], x + u[1]) and inside(y + v[0], x + v[1]) else "post", Transform3D(Basis(), p + (u[2] + v[2]) * C * 0.5))
			elif inside(y, x):
				lamps.append(p)
				for w in ways:       # the yard meets the room here
					var n := at(y + w[0], x + w[1])
					if open(n) and not inside(y + w[0], x + w[1]): put.call("mouth", Transform3D(Basis(Vector3.UP, atan2(w[2].x, w[2].z)), p + w[2] * C * 0.5))
			var along_x: bool = open(at(y - 1, x)) and open(at(y + 1, x))      # does the way through run along world x?
			var turn := Basis(Vector3.UP, PI * 0.5 if along_x else 0.0)
			match ch:
				"d":
					put.call("door", Transform3D(turn, p))
					for s in [-1.0, 1.0]: _solid(city, Transform3D(turn, p + turn * Vector3(1.62 * s, 0, 0)), Vector3(0.76, ROOM, 0.4))
				"g":
					put.call("sill", Transform3D(turn, p))
					city.box(Transform3D(turn, p), Vector3(C, 1.05, 0.4))
					for s in [-1.0, 1.0]: Pane.make(game, Transform3D(turn, p + turn * Vector3(0.97 * s, 1.98, 0)), Vector2(1.8, 1.8))
				"p":
					put.call("pillar", Transform3D(Basis(), p)); city.box(Transform3D(Basis(), p), Vector3(1.1, ROOM, 1.1))
				"o":
					var t := Transform3D(Basis(Vector3.UP, r.randf_range(-0.5, 0.5)), p + Vector3(r.randf_range(-0.5, 0.5), 0, r.randf_range(-0.5, 0.5)))
					put.call("crate", t, r.randi() % 2); city.box(t, Vector3(1.4, 1.4, 1.4))
					var t2 := t * Transform3D(Basis(Vector3.UP, 0.35), Vector3(1.25, 0, 0.5))
					put.call("small", t2, 1); city.box(t2, Vector3(0.9, 0.9, 0.9))
				"O":
					for q in [[-0.72, 0, -0.72, 0.0], [0.74, 0, -0.7, 0.05], [-0.7, 0, 0.74, -0.04], [0.76, 0, 0.78, 0.1], [-0.4, 1.4, -0.3, 0.3], [0.85, 1.4, 0.4, -0.2]]:
						put.call("crate", Transform3D(Basis(Vector3.UP, q[3]), p + Vector3(q[0], q[1], q[2])), r.randi() % 2)
					city.box(Transform3D(Basis(), p), Vector3(2.9, 1.4, 2.9)); _solid(city, Transform3D(Basis(), p + Vector3(0.2, 1.4, 0)), Vector3(2.4, 1.4, 1.9))
				"b":
					for s in [-1.0, 1.0]:
						var t := Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.12 * s), p + Vector3(1.5 * s, 0, 0.3 * s))
						put.call("barrier", t); city.box(t, Vector3(0.8, 1.06, 3.0))
				"T":
					put.call("bench", Transform3D(Basis(), p)); city.box(Transform3D(Basis(), p), Vector3(1.2, 1.0, 3.0))
				"t":
					var t := Transform3D(Basis(), p)
					put.call("planter", t); city.box(t, Vector3(2.2, 0.78, 4.0))
	# what you bump into: runs of solid cells as long boxes
	for y in H:
		var x := 0
		while x < W:
			if open(at(y, x)): x += 1; continue
			var x1 := x
			while x1 < W and not open(at(y, x1)): x1 += 1
			city.box(Transform3D(Basis(), (pos(y, x) + pos(y, x1 - 1)) * 0.5), Vector3(C, HIGH, (x1 - x) * C))
			x = x1
	for y in H:           # ceilings, and the lintel over them, as long slabs
		var x := 0
		while x < W:
			if not (open(at(y, x)) and inside(y, x)): x += 1; continue
			var x1 := x
			while x1 < W and open(at(y, x1)) and inside(y, x1): x1 += 1
			_solid(city, Transform3D(Basis(), (pos(y, x) + pos(y, x1 - 1)) * 0.5 + Vector3.UP * ROOM), Vector3(C, HIGH - ROOM, (x1 - x) * C))
			x = x1
	# the roof over everything solid or covered: keeps the sun out of the rooms, and its underside is the ceiling
	var g := Geo.new()
	for y in H:
		for x in W:
			var solid := not open(at(y, x))
			if not solid and not inside(y, x): continue
			var p := pos(y, x)
			var o := Geo.P([-2, -2, 2, -2, 2, 2, -2, 2])
			g.pull(o, [0], 0.1, Interior.up(p + Vector3.UP * (HIGH - 0.05)), 0)
			if not solid: g.pull(o, [0], 0.12, Interior.up(p + Vector3.UP * (ROOM + 0.05)), 0, 1.0, 0.0, 18)
	for q in lamps:
		if (int(absf(q.x) + 0.1) / 4 + int(absf(q.z) + 0.1) / 4) % 2 == 0: g.pull(Geo.P([-0.9, -0.16, 0.9, -0.16, 0.9, 0.16, -0.9, 0.16]), [0], 0.07, Interior.up(q + Vector3.UP * (ROOM - 0.05)), 15, 1.0, 0.0, 15)
	var rm := MeshInstance3D.new()
	rm.mesh = g.done(); rm.material_override = skins[0]
	city.add_child(rm)
	var made := {"post": _post(HIGH + 0.05, 0.5), "postin": _post(ROOM, 0.2), "mouth": _mouth(), "door": _door(), "sill": _sill(), "pillar": _post(ROOM, 0.55), "crate": crate(1.4), "small": crate(0.9), "barrier": Geo.barrier(), "bench": bench(), "planter": Geo.planter()}
	for i in 5: made["out%d" % i] = _face(i)
	for i in 4: made["in%d" % i] = _inner(i)
	for k in out:
		for s in 2: if not out[k][s].is_empty(): city.many(made[k], skins[s], out[k][s], not k.begins_with("in"))
	if out.has("planter"): _trees(city, out.planter[0])

static func _trees(city: City, l: Array) -> void:
	var bush := []
	for t in l: for z in [-1.3, -0.4, 0.5, 1.3]: bush.append(t * Transform3D(Basis(Vector3.UP, z * 3.0).scaled(Vector3(1.0, 1.25, 1.1)), Vector3(0, 0.7, z)))
	city.many(load(City.N + "bush_low.res"), city._leaf("Bush_Leaves", Color(0.03, 0.08, 0.02), Color(0.22, 0.36, 0.08)), bush, true)

static func _solid(city: City, t: Transform3D, size: Vector3) -> void:      # something to bump into that doesn't close the floor below it
	var b := city.box(Transform3D(t.basis, t.origin), size, true)
	b.reset_physics_interpolation()

# one sheet of glass: holds people back until it is shot, blasted or smashed
class Pane:
	extends StaticBody3D
	var game: Node
	var size := Vector2.ONE
	static var _mat: ShaderMaterial
	static func make(g: Node, t: Transform3D, s: Vector2) -> void:
		var p := Pane.new()
		p.game = g; p.size = s
		p.collision_layer = 8; p.collision_mask = 0
		p.set_meta("glass", p)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(s.x, s.y, 0.06)
		cs.shape = b
		p.add_child(cs)
		var m := MeshInstance3D.new()
		var q := BoxMesh.new()
		q.size = b.size
		m.mesh = q
		if _mat == null:
			_mat = ShaderMaterial.new(); _mat.shader = preload("res://shaders/glass.gdshader")
		m.material_override = _mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(m)
		g.city.add_child(p)
		p.global_transform = t
	func smash(_i := 0) -> void:
		game.fx.shards(global_position, size)
		game.fx.sound("glass_break", global_position, 0.0, 1.0, 16.0)
		queue_free()
