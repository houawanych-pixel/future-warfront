class_name Interior
extends RefCounted
# Buildings with an inside. Every wall section, floor, flight of stairs and partition is its own piece, so the same
# building you walk through can be blown open wall by wall and come down like any other.
# Local metres: x along the front, z towards the front door, y up. 18 wide, 12 deep, four floors and a roof.
const W := 18.0
const D := 12.0
const FH := 3.6
const FLOORS := 4
const T := 0.3
static var _made := {}

class Piece:
	var g := Geo.new()          # what you see
	var c := Geo.new()          # what you bump into
	var inside := false         # lit by the lamps in the ceiling, not the sky
	func join(o: Piece) -> void:
		g.st.append_from(o.g.done(), 0, Transform3D())
		c.st.append_from(o.c.done(), 0, Transform3D())
	func block(outline: Array, kinds: Array, l: float, xf: Transform3D, same := true) -> void:
		if inside: kinds = kinds.map(func(k): return {0: 19, 1: 21, 11: 22, 7: 17}.get(k, k))
		g.pull(Geo.P(outline), kinds, l, xf, kinds[0])
		if same: c.pull(Geo.P(outline), [0], l, xf, 0)

# pull along x instead of z: outline is (z, y)
static func along(x: float, y := 0.0, z := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(x, y, z))
static func up(at: Vector3) -> Transform3D:      # pull upwards: outline is (x, z)
	return Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), at)

# one bar of wall between two heights, with a chamfered outside edge
static func bar(p: Piece, xf: Transform3D, x0: float, x1: float, y0: float, y1: float, out := 1, inn := 16, trim := false) -> void:
	if x1 - x0 < 0.02 or y1 - y0 < 0.02: return
	var b := minf(0.05, (y1 - y0) * 0.2)
	var o := [-T * 0.5, y0, T * 0.5 - b, y0, T * 0.5, y0 + b, T * 0.5, y1 - b, T * 0.5 - b, y1, -T * 0.5, y1]
	p.block(o, [0, 0, out, 0, 0, inn], x1 - x0, xf * along((x0 + x1) * 0.5))
	if trim:         # a ledge with a line of light under it
		p.block([T * 0.5, y1 - 0.16, T * 0.5 + 0.16, y1 - 0.12, T * 0.5 + 0.2, y1 - 0.02, T * 0.5, y1 + 0.04], [12, 0, 1, 0], x1 - x0, xf * along((x0 + x1) * 0.5), false)

# a wall section seen from outside; holes are [x0, x1, y0, y1], left to right, not overlapping
static func section(xf: Transform3D, w: float, holes: Array, trim: bool, out := 1) -> Piece:
	var p := Piece.new()
	var x := -w * 0.5
	for h in holes:
		bar(p, xf, x, h[0], 0, FH, out)
		bar(p, xf, h[0], h[1], 0, h[2], out)
		bar(p, xf, h[0], h[1], h[3], FH, out)
		# the frame round the hole
		var f := 0.07
		for q in [[h[0], h[0] + f, h[2], h[3]], [h[1] - f, h[1], h[2], h[3]], [h[0], h[1], h[3] - f, h[3]]]:
			p.block([-T * 0.5 - 0.04, q[2], T * 0.5 + 0.05, q[2], T * 0.5 + 0.05, q[3], -T * 0.5 - 0.04, q[3]], [0], q[1] - q[0], xf * along((q[0] + q[1]) * 0.5), false)
		if h[2] > 0.1:
			p.block([-T * 0.5 - 0.1, h[2] - 0.03, T * 0.5 + 0.14, h[2] - 0.06, T * 0.5 + 0.12, h[2] + 0.03, -T * 0.5 - 0.1, h[2] + 0.03], [0], h[1] - h[0], xf * along((h[0] + h[1]) * 0.5), false)
		x = h[1]
	bar(p, xf, x, w * 0.5, 0, FH, out)
	if trim:
		p.block([T * 0.5, FH - 0.2, T * 0.5 + 0.18, FH - 0.14, T * 0.5 + 0.22, FH - 0.02, T * 0.5, FH + 0.05], [12, 0, 1, 0], w, xf * along(0.0), false)
	return p

static func slab(rects: Array, y: float, lights: Array, roofed := false) -> Piece:
	var p := Piece.new()
	for r in rects:       # [x0, x1, z0, z1]
		var o := Geo.P([r[0], r[2], r[1], r[2], r[1], r[3], r[0], r[3]])
		var th := 0.3 if y > 0.5 else 0.12
		var xf := up(Vector3(0, y - (0.15 if y > 0.5 else 0.03), 0))
		p.g.pull(o, [0], th, xf, 0 if y > FH * FLOORS - 0.1 and roofed else 17, 1.0, 0.0, 18)
		p.c.pull(o, [0], th, xf, 0)
	for l in lights:      # long light panels in the ceiling below
		p.block([l[0], l[2], l[1], l[2], l[1], l[3], l[0], l[3]], [15], 0.05, up(Vector3(0, y - 0.33, 0)), false)
	return p

static func stairs(y: float, x0 := -4.6, x1 := -7.1, back := -8.6, za := -3.42, zb := -4.98, w := 1.4, h := FH) -> Piece:
	# two real flights with a landing; you walk on a smooth slope hidden under the steps
	var p := Piece.new()
	p.inside = true
	var n := 8
	var rise := h * 0.5 / n
	var go := (x0 - x1) / n
	for f in 2:
		var z := za if f == 0 else zb
		var o := []
		var base := y + f * h * 0.5
		for i in n:
			var a := x0 - i * go if f == 0 else x1 + i * go
			var b := a - go if f == 0 else a + go
			o.append_array([a, base + i * rise, a, base + (i + 1) * rise - 0.03, a + (0.03 if f == 0 else -0.03), base + (i + 1) * rise - 0.03, a + (0.03 if f == 0 else -0.03), base + (i + 1) * rise, b, base + (i + 1) * rise])
		var end := x1 if f == 0 else x0
		var start := x0 if f == 0 else x1
		o.append_array([end, base + h * 0.5 - 0.34, start, base - 0.2])
		p.block(o, [1, 0, 0, 0, 7], w, Transform3D(Basis(), Vector3(0, 0, z)), false)
		p.c.pull(Geo.P([start, base - 0.2, start, base + 0.02, end, base + h * 0.5 + 0.02, end, base + h * 0.5 - 0.34]), [0], w, Transform3D(Basis(), Vector3(0, 0, z)), 0)
		# handrail
		var rz := (za + zb) * 0.5 + (0.09 if f == 0 else -0.09)
		p.g.pull(Geo.P([start, base + 0.95, start, base + 1.02, end, base + h * 0.5 + 1.02, end, base + h * 0.5 + 0.95]), [0], 0.05, Transform3D(Basis(), Vector3(0, 0, rz)), 0)
	var zz0 := minf(za, zb) - w * 0.5
	var zz1 := maxf(za, zb) + w * 0.5
	p.block([back, zz0, x1 + 0.02, zz0, x1 + 0.02, zz1, back, zz1], [7], 0.24, up(Vector3(0, y + h * 0.5 - 0.12, 0)), true)
	return p

# partition with a doorway; runs along x or z
static func partition(a: Vector3, b: Vector3, door := -1.0) -> Piece:
	var p := Piece.new()
	p.inside = true
	var l := a.distance_to(b)
	var d := (b - a) / l
	var n := d.cross(Vector3.UP)
	var xf := Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), a) 
	var put := func(x0: float, x1: float, y0: float, y1: float) -> void:
		if x1 - x0 < 0.03: return
		p.block([-0.08, y0, 0.08, y0, 0.08, y1, -0.08, y1], [0, 16, 0, 16], x1 - x0, xf * along((x0 + x1) * 0.5))
	var top := FH - 0.3
	if door < 0.0: put.call(0.0, l, 0.0, top)
	else:
		put.call(0.0, door - 0.6, 0.0, top)
		put.call(door + 0.6, l, 0.0, top)
		put.call(door - 0.6, door + 0.6, 2.25, top)
		for x in [door - 0.6, door + 0.6]:
			p.block([-0.12, 0, 0.12, 0, 0.12, 2.32, -0.12, 2.32], [0], 0.09, xf * along(x), false)
	return p

static func furniture(k: int) -> Piece:
	var p := Piece.new()
	p.inside = true
	var y := k * FH
	var desk := func(x: float, z: float, r: float, l := 1.8) -> void:
		var xf := Transform3D(Basis(Vector3.UP, r), Vector3(x, y, z))
		p.block([-0.38, 0.68, 0.38, 0.68, 0.42, 0.72, 0.4, 0.77, -0.4, 0.77, -0.42, 0.72], [0, 1, 1, 1, 1, 1], l, xf)
		for s in [-1.0, 1.0]: p.block([-0.34, 0, 0.3, 0, 0.36, 0.68, -0.3, 0.68], [0], 0.07, xf * Transform3D(Basis(), Vector3(0, 0, s * (l * 0.5 - 0.12))))
		p.block([-0.2, 0.8, -0.16, 0.8, -0.1, 1.24, -0.14, 1.24], [0, 12, 0, 0], 0.72, xf, false)
		p.block([-0.24, 0.77, -0.02, 0.77, -0.02, 0.8, -0.24, 0.8], [0], 0.24, xf, false)
	var sofa := func(x: float, z: float, r: float) -> void:
		var xf := Transform3D(Basis(Vector3.UP, r), Vector3(x, y, z))
		p.block([-0.45, 0.08, 0.42, 0.08, 0.46, 0.36, 0.4, 0.44, -0.14, 0.42, -0.26, 0.84, -0.42, 0.86, -0.48, 0.3], [0, 11, 11, 11, 11, 11, 11, 11], 1.9, xf)
	var crates := func(x: float, z: float, r: float) -> void:
		for q in [[0.0, 0.0, 0.0, 1.0], [0.05, 0.72, 0.1, 0.9], [0.95, 0.0, 0.3, 0.8]]:
			var xf := Transform3D(Basis(Vector3.UP, r + q[2]), Vector3(x + q[0], y + q[1], z))
			p.block([-0.42, 0, 0.42, 0, 0.45, 0.06, 0.45, 0.62, 0.4, 0.7, -0.4, 0.7, -0.45, 0.62, -0.45, 0.06], [0, 11, 0, 11, 11, 11, 0, 11], q[3], xf)
	var rack := func(x: float, z: float, r: float) -> void:
		var xf := Transform3D(Basis(Vector3.UP, r), Vector3(x, y, z))
		p.block([-0.4, 0, 0.4, 0, 0.4, 2.05, 0.34, 2.12, -0.34, 2.12, -0.4, 2.05], [0], 0.7, xf)
		for i in 7: p.block([0.4, 0.25 + i * 0.25, 0.42, 0.25 + i * 0.25, 0.42, 0.29 + i * 0.25, 0.4, 0.29 + i * 0.25], [12], 0.5, xf, false)
	match k:
		0:
			var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.2, 0, -0.6))
			p.block([-0.35, 0, 0.35, 0, 0.5, 0.9, 0.56, 1.05, 0.3, 1.12, -0.4, 1.12], [0, 1, 12, 1, 1, 1], 4.4, xf)
			sofa.call(-6.6, 3.4, PI); sofa.call(-4.0, 3.4, PI); crates.call(6.8, -3.8, 0.4); desk.call(6.0, 2.5, 0.0)
		1:
			for q in [[-6.5, 3.2], [-3.4, 3.2], [5.2, -3.4], [5.2, 0.6], [6.9, 3.6]]: desk.call(q[0], q[1], PI * 0.5)
			rack.call(8.2, -5.0, PI)
		2:
			sofa.call(-6.4, 4.6, PI * 0.5); desk.call(-3.2, 3.9, 0.3, 2.4); crates.call(5.0, 3.6, 1.0); rack.call(8.2, 0.0, PI); rack.call(8.2, 0.9, PI); rack.call(8.2, 1.8, PI)
		3:
			crates.call(-7.0, 4.2, 0.2); crates.call(5.0, 4.4, 0.0); desk.call(5.4, -3.6, 0.0); sofa.call(-3.4, 2.4, 0.0)
	return p

# the whole building: pieces, glass and doors. Made once, shared by every copy.
static func office() -> Dictionary:
	if _made.has("office"): return _made.office
	var out := {"parts": [], "extra": [], "glass": [], "doors": [], "size": Vector3(W, FLOORS * FH + 1.0, D)}
	var win := func(x: float, w: float) -> Array: return [x - w * 0.5, x + w * 0.5, 0.95, 2.8]
	var shop := func(x: float, w: float) -> Array: return [x - w * 0.5, x + w * 0.5, 0.45, 2.9]
	for k in FLOORS:
		var y := k * FH
		var sides := [
			[Transform3D(Basis(), Vector3(-6, y, 6 - T * 0.5)), 6.0, 0], [Transform3D(Basis(), Vector3(0, y, 6 - T * 0.5)), 6.0, 1], [Transform3D(Basis(), Vector3(6, y, 6 - T * 0.5)), 6.0, 0],
			[Transform3D(Basis(Vector3.UP, PI), Vector3(6, y, -6 + T * 0.5)), 6.0, 0], [Transform3D(Basis(Vector3.UP, PI), Vector3(0, y, -6 + T * 0.5)), 6.0, 2], [Transform3D(Basis(Vector3.UP, PI), Vector3(-6, y, -6 + T * 0.5)), 6.0, 3],
			[Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(9 - T * 0.5, y, 2.85)), 5.7, 0], [Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(9 - T * 0.5, y, -2.85)), 5.7, 0],
			[Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-9 + T * 0.5, y, 2.85)), 5.7, 0], [Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-9 + T * 0.5, y, -2.85)), 5.7, 3]]
		for s in sides:
			var holes := []
			match s[2]:
				0: holes = [shop.call(-1.42, 2.3), shop.call(1.42, 2.3)] if k == 0 else [win.call(-1.42, 2.1), win.call(1.42, 2.1)]
				1: holes = [[-2.75, -1.75, 0.45, 2.9], [-1.5, 1.5, 0.0, 2.75], [1.75, 2.75, 0.45, 2.9]] if k == 0 else [win.call(-1.42, 2.1), win.call(1.42, 2.1)]
				2: holes = [win.call(1.9, 1.4)] if k > 0 else [[1.3, 2.5, 0.0, 2.35]]      # the back door is at street level
				3: holes = [win.call(0.0, 0.8)]
			out.parts.append(section(s[0], s[1], holes, true))
			for h in holes:
				if h[2] > 0.1: out.glass.append([s[0] * Vector3((h[0] + h[1]) * 0.5, (h[2] + h[3]) * 0.5, 0), s[0].basis, Vector2(h[1] - h[0], h[3] - h[2])])
		# rooms
		if k == 0: out.parts.append(partition(Vector3(3.2, y, -5.7), Vector3(3.2, y, 5.7), 6.6))
		else:
			out.parts.append(partition(Vector3(2.0, y, -5.7), Vector3(2.0, y, 5.7), 4.4))
			out.parts.append(partition(Vector3(-8.7, y, 0.6), Vector3(1.92, y, 0.6), 7.2 if k != 2 else 3.0))
		out.parts.append(partition(Vector3(-8.7, y, -2.62), Vector3(-4.6, y, -2.62)))       # stairwell wall
		out.parts.append(partition(Vector3(-2.85, y, -5.7), Vector3(-2.85, y, -3.45)))      # lift shaft
		out.parts.append(partition(Vector3(-0.2, y, -5.7), Vector3(-0.2, y, -3.45)))
		var dr := [[Vector3(3.2, y, 0.9), 0.0]] if k == 0 else [[Vector3(2.0, y, -1.3), 0.0], [Vector3(-1.5 if k != 2 else -5.7, y, 0.6), PI * 0.5]]
		for q in dr: out.doors.append({"at": q[0], "turn": q[1], "slide": false})
		out.parts.append(stairs(y))
		out.extra.append(furniture(k))
	out.doors.append({"at": Vector3(0, 0, 6 - T * 0.5), "turn": 0.0, "slide": true})
	out.doors.append({"at": Vector3(-1.9, 0, -6 + T * 0.5), "turn": PI * 0.5, "slide": false})
	# floors: the ground, four levels with room for the stairs and the lift, and the roof with its parapet and stair house
	out.parts.append(slab([[-9, 9, -6, 6]], 0.0, []))
	for k in range(1, FLOORS + 1):
		var y := k * FH
		var lights := [[-7.6, -4.8, 2.6, 2.85], [-2.6, 0.2, 2.6, 2.85], [4.2, 7.0, 2.6, 2.85], [4.2, 7.0, -3.2, -2.95], [-2.0, 1.0, -1.3, -1.05]]
		out.parts.append(slab([[-9, -4.6, -2.7, 6], [-9, -4.6, -6, -5.7], [-9, -8.6, -5.7, -2.7], [-4.6, -2.77, -6, 6], [-2.77, -0.28, -3.45, 6]], y, lights.slice(0, 2) + [lights[4]], true))
		out.parts.append(slab([[-0.28, 9, -6, 6]], y, lights.slice(2, 4), true))
	var ry := FLOORS * FH
	for s in [[Transform3D(Basis(), Vector3(0, ry, 6 - T * 0.5)), W], [Transform3D(Basis(Vector3.UP, PI), Vector3(0, ry, -6 + T * 0.5)), W], [Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(9 - T * 0.5, ry, 0)), D - 0.6], [Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-9 + T * 0.5, ry, 0)), D - 0.6]]:
		var p := Piece.new()
		p.block([-T * 0.5, 0, T * 0.5, 0, T * 0.5 + 0.05, 0.8, T * 0.5 + 0.12, 0.95, -T * 0.5 - 0.06, 1.0, -T * 0.5, 0.86], [0, 1, 0, 0, 0, 1], s[1], s[0] * along(0.0))
		out.parts.append(p)
	var hut := Piece.new()
	for q in [[-8.8, -8.6, -5.9, -2.3], [-8.6, 0.0, -5.9, -5.7], [-0.2, 0.0, -5.7, -2.3], [-8.6, -4.6, -2.5, -2.3], [-3.2, -0.2, -2.5, -2.3]]:
		hut.block([q[0], q[2], q[1], q[2], q[1], q[3], q[0], q[3]], [1], 2.6, up(Vector3(0, ry + 1.3, 0)))
	hut.block([-9.0, -6.05, 0.2, -6.05, 0.2, -2.1, -9.0, -2.1], [0, 1, 0, 1], 0.2, up(Vector3(0, ry + 2.7, 0)))
	hut.block([-4.6, -2.5, -3.2, -2.5, -3.2, -2.3, -4.6, -2.3], [1], 0.35, up(Vector3(0, ry + 2.42, 0)))
	hut.block([-7.4, -3.95, -5.4, -3.95, -5.4, -3.7, -7.4, -3.7], [15], 0.05, up(Vector3(0, ry + 2.56, 0)), false)
	out.parts.append(hut)
	for set in ["parts", "extra"]:
		var done := []
		for p in out[set]: done.append(_bake(p))
		out[set] = done
	# one mesh for the untouched building
	var st := SurfaceTool.new()
	var faces := PackedVector3Array()
	for q in out.parts + out.extra:
		st.append_from(q.mesh, 0, Transform3D(Basis(), q.center))
		for v in q.faces: faces.append(v + q.center)
	out.whole = st.commit()
	out.faces = faces
	out.extra = [_one(out.extra)]
	_made["office"] = out
	return out

static func _bake(p: Piece) -> Dictionary:
	var m := p.g.done()
	var mid := m.get_aabb().get_center()
	var move := func(src: Mesh) -> ArrayMesh:
		var a := src.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size(): v[i] -= mid
		a[Mesh.ARRAY_VERTEX] = v
		var o := ArrayMesh.new()
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return o
	var seen: ArrayMesh = move.call(m)
	var felt := PackedVector3Array()
	var cm := p.c.done()
	if cm.get_surface_count() > 0: felt = (move.call(cm) as ArrayMesh).get_faces()
	return {"mesh": seen, "center": mid, "faces": felt}

# what a broken shell shows inside: floors that follow its outline, with stairs from one to the next.
# GUTS is how far the walls are from the middle at each floor (x, z), measured once by  --test=measure
const GUTS := {
	"neo_b": [[4.45, 5.25], [4.45, 5.25], [4.55, 5.25], [4.55, 5.35], [4.65, 5.45], [4.75, 5.45], [4.45, 5.25]],
	"neo_d": [[5.55, 5.55], [5.45, 5.45], [5.35, 5.35]],
	"neo_f": [[3.95, 4.75], [3.95, 4.75], [3.95, 4.75], [4.05, 4.75], [4.05, 4.85], [4.15, 4.95], [4.15, 4.95], [4.15, 4.95]],
	"neo_hub": [[5.15, 6.15], [3.55, 4.25]],
	"neo_a": [[5.85, 5.45], [5.25, 4.95], [4.75, 4.55], [4.45, 4.15], [4.25, 4.05], [4.35, 4.05], [4.55, 4.25], [4.95, 4.55]],
	"neo_e": [[5.15, 3.35]],
	"neo_deck": [[5.25, 5.25], [3.65, 3.65]],
	"neo_c": [[3.75, 3.95], [3.15, 3.55], [2.75, 3.25]],
	"neo_dome": [[3.05, 3.65], [2.75, 3.25], [3.25, 3.85]]}
static func guts(kind: String) -> Array:
	if _made.has(kind): return _made[kind]
	var out := []
	var y := FH
	var all: Array = GUTS.get(kind, [])
	var nx := 99.0; var nz := 99.0           # the stairs keep the same place all the way up
	for h in all: nx = minf(nx, h[0]); nz = minf(nz, h[1])
	var z1 := -nz + 3.0
	var x0 := nx - 1.4
	for h in all:
		var hx: float = h[0]; var hz: float = h[1]
		var fl := [[-hx, hx, z1, hz], [x0, hx, -hz, z1], [-hx, x0 - 4.0, -hz, z1]]
		if hz > nz + 0.05: fl.append([x0 - 4.0, x0, -hz, -nz])
		out.append(_bake(slab(fl, y, [[-hx * 0.6, hx * 0.6, hz * 0.4, hz * 0.4 + 0.25]])))
		out.append(_bake(stairs(y - FH, x0, x0 - 2.5, x0 - 4.0, z1 - 0.72, z1 - 2.22, 1.38)))
		# the bones: a column in each corner, the stairwell wall with its doorway, a room wall, and something left behind in the room
		var f := partition(Vector3(-nx + 0.3, y - FH, z1 + 0.08), Vector3(nx - 0.3, y - FH, z1 + 0.08), nx * 2.0 - 1.3)
		if nz > 3.8: f.join(partition(Vector3(-0.6, y - FH, z1 + 0.16), Vector3(-0.6, y - FH, nz - 0.25), 1.6))
		for q in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
			f.block([-0.3, -0.2, -0.2, -0.3, 0.2, -0.3, 0.3, -0.2, 0.3, 0.2, 0.2, 0.3, -0.2, 0.3, -0.3, 0.2], [7, 21], FH - 0.3, up(Vector3(q[0] * (nx - 0.32), y - FH + (FH - 0.3) * 0.5, q[1] * (nz - 0.32))))
		out.append(_bake(f))
		y += FH
	if not out.is_empty(): out = [_one(out)]
	_made[kind] = out
	return out

# many pieces that never move apart, drawn as one
static func _one(list: Array) -> Dictionary:
	var st := SurfaceTool.new()
	var felt := PackedVector3Array()
	for q in list:
		st.append_from(q.mesh, 0, Transform3D(Basis(), q.center))
		for v in q.faces: felt.append(v + q.center)
	return {"mesh": st.commit(), "center": Vector3.ZERO, "faces": felt}

static func warm(game: Node) -> void:      # get the insides ready while you're still choosing a side
	for k in GUTS:
		await game.get_tree().process_frame
		guts(k)

static func measure(whole: Mesh, S: float) -> Array:
	var v := whole.get_faces()
	var top := whole.get_aabb().size.y * S
	var out := []
	var y := FH
	while y < top - 2.4:
		var hx := 99.0; var hz := 99.0
		for lv in [y - 0.2, y + 1.2]:
			for a in 32:
				var d := Vector3(cos(a * TAU / 32.0), 0, sin(a * TAU / 32.0))
				var far := 0.0
				for i in range(0, v.size(), 3):
					var q = Geometry3D.ray_intersects_triangle(Vector3(0.01, lv / S, 0.013), d, v[i], v[i + 1], v[i + 2])
					if q != null: far = maxf(far, ((q as Vector3) - Vector3(0.01, lv / S, 0.013)).length() * S)
				if far <= 0.0: continue
				if absf(d.x) >= absf(d.z): hx = minf(hx, far * absf(d.x))
				else: hz = minf(hz, far * absf(d.z))
		out.append([y, snappedf(hx, 0.1), snappedf(hz, 0.1)])
		y += FH
	return out
