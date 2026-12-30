class_name Geo
extends RefCounted
# Custom shapes: an outline is drawn, then pulled along its length. Every edge carries its own surface kind,
# packed in UV the way the city shader reads it (kind * 100 + metres along the wall).
var st := SurfaceTool.new()
var k := 1.0 / 1.5

func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b; b = c; c = t
		var u := ub; ub = uc; uc = u
	for q in [[a, ua], [b, ub], [c, uc]]:
		st.set_normal(n)
		st.set_uv(q[1])
		st.add_vertex(q[0])

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, kind: int) -> void:
	var w := a.distance_to(b) * k
	var base := kind * 100.0
	var o := -w * 0.5
	var hi := a.distance_to(d) * k * (-1.0 if d.y < a.y - 0.01 else 1.0)
	tri(a, b, c, n, Vector2(base + o, a.y * k), Vector2(base + o + w, b.y * k), Vector2(base + o + w, b.y * k + hi))
	tri(a, c, d, n, Vector2(base + o, a.y * k), Vector2(base + o + w, b.y * k + hi), Vector2(base + o, a.y * k + hi))

# outline runs anticlockwise in (x, y); pulled along z and centred; rise lifts the far end (ramps)
func pull(outline: PackedVector2Array, kinds: Array, length: float, xf := Transform3D(), cap := 1, taper := 1.0, rise := 0.0, under := -1) -> Geo:
	var h := length * 0.5
	var n := outline.size()
	var area := 0.0
	for i in n: area += outline[i].cross(outline[(i + 1) % n])
	if area < 0.0:                       # drawn the other way round: turn it, and keep each edge its own surface
		var o := PackedVector2Array(); var kk := []
		for j in n:
			o.append(outline[n - 1 - j])
			kk.append(kinds[posmod(n - 2 - j, n) % kinds.size()])
		outline = o; kinds = kk
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var p0 := Vector3(a.x, a.y, h); var p1 := Vector3(b.x, b.y, h)
		var p2 := Vector3(b.x * taper, b.y + rise, -h); var p3 := Vector3(a.x * taper, a.y + rise, -h)
		var nn := (p1 - p0).cross(p3 - p0).normalized()
		var e := (b - a).normalized()
		if nn.dot(Vector3(e.y, -e.x, 0)) < 0.0: nn = -nn
		var kind: int = kinds[i % kinds.size()]
		quad(xf * p0, xf * p3, xf * p2, xf * p1, (xf.basis * nn).normalized(), kind)
	if cap >= 0:
		var ix := Geometry2D.triangulate_polygon(outline)
		for t in range(0, ix.size(), 3):
			for side in [1.0, -1.0]:
				var v := []; var u := []
				for j in 3:
					var q := outline[ix[t + j]]
					v.append(xf * Vector3(q.x * (1.0 if side > 0 else taper), q.y + (0.0 if side > 0 else rise), h * side))
					u.append(Vector2((under if side < 0 and under >= 0 else cap) * 100.0 + q.x * k, q.y * k))
				tri(v[0], v[1], v[2], (xf.basis * Vector3(0, 0, side)).normalized(), u[0], u[1], u[2])
	return self

func done() -> ArrayMesh:
	return st.commit()

static func P(a: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(0, a.size(), 2): o.append(Vector2(a[i], a[i + 1]))
	return o

# --- the props -----------------------------------------------------------------------------------------------
static func barrier() -> ArrayMesh:      # street barrier, 3 m
	return Geo.new().pull(P([-0.42, 0, 0.42, 0, 0.42, 0.16, 0.2, 0.42, 0.15, 0.98, 0.09, 1.06, -0.09, 1.06, -0.15, 0.98, -0.2, 0.42, -0.42, 0.16]), [0, 0, 1, 1, 1, 12, 1, 1, 1, 0], 3.0, Transform3D(), 0).done()

static func bastion() -> ArrayMesh:      # base wall, 8 m long, 4.4 m tall, sloped and buttressed
	var g := Geo.new()
	g.pull(P([-1.3, 0, 1.3, 0, 1.0, 1.2, 0.62, 3.6, 0.8, 3.8, 0.8, 4.4, 0.45, 4.4, 0.4, 3.75, -0.62, 3.75, -1.0, 1.2]), [0, 0, 1, 0, 12, 0, 0, 7, 1, 0], 8.0, Transform3D(), 0)
	for z in [-3.2, 0.0, 3.2]:
		g.pull(P([0.6, 0, 1.75, 0, 1.6, 0.5, 0.95, 3.2, 0.6, 3.5]), [0, 0, 1, 0, 0], 0.7, Transform3D(Basis(), Vector3(0, 0, z)), 0)
	return g.done()

static func container() -> ArrayMesh:    # cargo box, 6 m, ribbed sides and corner posts
	var side: Array = []
	var y := 0.42
	var o: Array = [-1.12, 0.16, 1.12, 0.16, 1.22, 0.3]
	while y < 2.3:
		o.append_array([1.22, y, 1.13, y + 0.07, 1.13, y + 0.2, 1.22, y + 0.27])
		y += 0.34
	o.append_array([1.22, 2.52, 1.12, 2.62, -1.12, 2.62, -1.22, 2.52])
	y -= 0.34
	while y > 0.4:
		o.append_array([-1.22, y + 0.27, -1.13, y + 0.2, -1.13, y + 0.07, -1.22, y])
		y -= 0.34
	o.append_array([-1.22, 0.3])
	side = [11]
	var g := Geo.new()
	g.pull(P(o), side, 5.8, Transform3D(), 0)
	for z in [-2.9, 2.9]:
		g.pull(P([-1.3, 0, 1.3, 0, 1.3, 2.7, 1.06, 2.7, 1.0, 2.55, 1.0, 0.25, -1.0, 0.25, -1.0, 2.55, -1.06, 2.7, -1.3, 2.7]), [0], 0.22, Transform3D(Basis(), Vector3(0, 0, z)), 0)
	return g.done()

static func planter() -> ArrayMesh:      # 4 m planter with a seat and a line of light
	return Geo.new().pull(P([-1.0, 0, 1.0, 0, 1.05, 0.1, 1.15, 0.42, 0.95, 0.5, 0.82, 0.78, 0.66, 0.78, 0.6, 0.66, -0.6, 0.66, -0.66, 0.78, -0.82, 0.78, -0.95, 0.5, -1.15, 0.42, -1.05, 0.1]), [0, 12, 1, 1, 1, 1, 1, 4, 1, 1, 1, 1, 1, 12], 4.0, Transform3D(), 1).done()

static func kiosk() -> ArrayMesh:        # market stall: counter, back wall, swept canopy
	var g := Geo.new()
	g.pull(P([0.7, 0, 1.3, 0, 1.45, 0.9, 1.5, 1.05, 0.7, 1.05]), [0, 1, 0, 1, 1], 3.4, Transform3D(), 1)
	g.pull(P([-1.5, 0, -1.3, 0, -1.25, 2.5, -1.5, 2.6]), [0, 9, 0, 1], 3.6, Transform3D(), 1)
	g.pull(P([-1.7, 2.5, 0.4, 2.75, 1.9, 2.45, 1.95, 2.55, 0.4, 2.92, -1.7, 2.7]), [1, 2, 12, 11, 11, 1], 4.0, Transform3D(), 0)
	return g.done()

static func tank() -> ArrayMesh:         # power yard cell: twelve-sided drum on a skirt, pulled upright
	var o := PackedVector2Array(); var o2 := PackedVector2Array(); var o3 := PackedVector2Array()
	for i in 12:
		var a := i * TAU / 12.0
		o.append(Vector2(cos(a), sin(a)) * 1.7); o2.append(Vector2(cos(a), sin(a)) * 2.05); o3.append(Vector2(cos(a), sin(a)) * 1.74)
	var up := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	var g := Geo.new()
	g.pull(o2, [0], 0.6, Transform3D(up, Vector3(0, 0.3, 0)), 0, 0.9)
	g.pull(o, [1, 1, 1, 0], 4.2, Transform3D(up, Vector3(0, 2.7, 0)), 0)
	g.pull(o3, [12], 0.16, Transform3D(up, Vector3(0, 3.7, 0)), 0)
	g.pull(o2, [1], 0.5, Transform3D(up, Vector3(0, 5.0, 0)), 0, 0.55)
	return g.done()

static func pole() -> ArrayMesh:         # flag mast
	var up := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	var g := Geo.new()
	var o := PackedVector2Array(); var b := PackedVector2Array()
	for i in 8:
		o.append(Vector2(cos(i * TAU / 8), sin(i * TAU / 8)) * 0.16); b.append(Vector2(cos(i * TAU / 8 + 0.39), sin(i * TAU / 8 + 0.39)) * 1.5)
	g.pull(b, [0, 12], 0.5, Transform3D(up, Vector3(0, 0.25, 0)), 1, 1.0)
	g.pull(o, [1], 11.0, Transform3D(up, Vector3(0, 5.5, 0)), 1)
	return g.done()

const DECK := [-1.6, -2.0, 1.6, -2.0, 3.0, -0.95, 5.6, -0.65, 5.9, -0.35, 5.9, 1.05, 5.65, 1.05, 5.45, 0.0, -5.45, 0.0, -5.65, 1.05, -5.9, 1.05, -5.9, -0.35, -5.6, -0.65, -3.0, -0.95]
const DECK_K := [0, 0, 1, 12, 1, 0, 1, 10, 1, 0, 1, 12, 1, 0]
static func span(l: float) -> ArrayMesh:
	return Geo.new().pull(P(DECK), DECK_K, l, Transform3D(), 0).done()

static func ramp(l: float, top: float) -> ArrayMesh:   # solid ramp, from the street up to the deck
	var g := Geo.new()
	g.pull(P([-5.9, -top - 0.2, 5.9, -top - 0.2, 5.9, 1.05, 5.65, 1.05, 5.45, 0.0, -5.45, 0.0, -5.65, 1.05, -5.9, 1.05]), [0, 1, 0, 1, 10, 1, 0, 1], l, Transform3D(Basis(), Vector3(0, 0, 0)), 1, 1.0, top)
	return g.done()

static func pillar(h: float) -> ArrayMesh:   # skyway leg: a splayed Y
	var g := Geo.new()
	g.pull(P([-1.5, 0, 1.5, 0, 1.1, 1.0, 0.95, h - 3.2, 2.9, h - 0.6, 2.9, h, -2.9, h, -2.9, h - 0.6, -0.95, h - 3.2, -1.1, 1.0]), [0, 0, 1, 1, 1, 0, 1, 1, 1, 0], 1.7, Transform3D(), 1)
	return g.done()
