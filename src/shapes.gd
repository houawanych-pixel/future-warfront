class_name Shapes
extends RefCounted
# Placeholder vehicles, drawn as outlines and pulled with their edges broken. Swap any of them for a finished model in Vehicle._look.
# side(): the outline is a side view (z along the machine, -z is the front; y up), pulled across its width.
static func side(x := 0.0, lean := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(x, 0, 0)) * Transform3D(Basis(Vector3.RIGHT, lean), Vector3.ZERO)
static func flat(y: float) -> Transform3D:         # outline seen from above (x, z), pulled up
	return Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0, y, 0))
static func ring(r: float, n := 20, turn := 0.0, sy := 1.0) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n: o.append(Vector2(cos(i * TAU / n + turn), sin(i * TAU / n + turn) * sy) * r)
	return o

static func wheel() -> ArrayMesh:      # a rimless wheel: tread, a ring of light, and a dark hub plate
	var g := Geo.new()
	g.pull(ring(0.42), [0], 0.2, side(), 0)
	for s in [-1.0, 1.0]:
		g.pull(ring(0.42), [0], 0.07, side(s * 0.13), 0, 1.0)
		g.pull(ring(0.31), [12], 0.03, side(s * 0.172), 12)
		g.pull(ring(0.27), [0], 0.04, side(s * 0.18), 0)
		for i in 3:
			var a := i * TAU / 3.0
			g.pull(Geo.P([cos(a) * 0.05, sin(a) * 0.05, cos(a + 0.5) * 0.24, sin(a + 0.5) * 0.24, cos(a + 0.9) * 0.24, sin(a + 0.9) * 0.24]), [1], 0.02, side(s * 0.205), 1)
	return g.done()

static func bike() -> ArrayMesh:
	var g := Geo.new()
	# frame, belly and engine
	g.pull(Geo.P([-0.62, 0.36, 0.52, 0.3, 0.62, 0.5, 0.4, 0.72, -0.3, 0.8, -0.7, 0.62]), [0, 0, 0, 0, 0, 0], 0.34, side(), 0)
	g.pull(Geo.P([-0.4, 0.34, 0.3, 0.3, 0.36, 0.52, 0.1, 0.64, -0.36, 0.6]), [0, 0, 1, 1, 12], 0.5, side(), 0)
	# tank and nose sweep forward over the front wheel; the tail kicks up behind the seat
	g.pull(Geo.P([-1.42, 0.72, -1.3, 0.62, -0.5, 0.66, -0.02, 0.78, 0.0, 0.92, -0.42, 1.02, -0.95, 0.96]), [0, 0, 11, 11, 11, 11, 0], 0.36, side(), 11)
	g.pull(Geo.P([-1.3, 0.72, -0.6, 0.72, -0.4, 0.95, -0.78, 1.18, -0.86, 1.14, -1.2, 0.88]), [11, 11, 11, 0, 3, 11], 0.26, side(), 11)
	g.pull(Geo.P([-0.05, 0.76, 0.5, 0.74, 1.22, 0.98, 1.3, 1.06, 0.7, 1.0, 0.1, 0.88]), [0, 11, 12, 11, 0, 0], 0.28, side(), 11)
	for s in [-1.0, 1.0]:
		g.pull(Geo.P([-1.16, 0.4, -1.0, 0.36, -0.62, 0.8, -0.74, 0.9]), [0, 1, 0, 1], 0.07, side(s * 0.24), 1)      # fork
		g.pull(Geo.P([0.2, 0.42, 0.9, 0.36, 1.0, 0.46, 0.3, 0.62]), [0, 1, 0, 1], 0.08, side(s * 0.24), 1)             # swing arm
		g.pull(Geo.P([-0.84, 1.0, -0.72, 1.0, -0.6, 1.1, -0.66, 1.14]), [0], 0.3, side(s * 0.26), 0)                   # bars
		g.pull(Geo.P([-1.34, 0.76, -1.2, 0.74, -1.12, 0.84, -1.24, 0.86]), [2], 0.05, side(s * 0.17), 2)               # lights
		g.pull(ring(0.075, 8), [0, 1], 0.5, Transform3D(Basis(), Vector3(s * 0.25, 0.72, -1.12)), 0)                   # guns
		g.pull(Geo.P([0.3, 0.5, 1.02, 0.6, 1.08, 0.72, 0.36, 0.66]), [1, 14, 1, 1], 0.12, side(s * 0.26), 0)           # exhausts
	return g.done()

static func board() -> ArrayMesh:
	var g := Geo.new()
	# deck seen from above: a pointed nose, a waist where you stand, swept wings and a split tail
	var o := Geo.P([0.0, -1.7, 0.2, -1.45, 0.34, -0.7, 0.6, -0.35, 1.55, 0.42, 1.62, 0.7, 1.2, 0.66, 0.55, 0.5, 0.4, 1.05, 0.16, 0.8, -0.16, 0.8, -0.4, 1.05, -0.55, 0.5, -1.2, 0.66, -1.62, 0.7, -1.55, 0.42, -0.6, -0.35, -0.34, -0.7, -0.2, -1.45])
	g.pull(o, [11, 11, 11, 12, 0, 0, 0, 0, 14, 0, 14, 0, 0, 0, 0, 12, 11, 11, 11], 0.09, flat(0.3), 11, 1.0, 0.0, 0)
	g.pull(Geo.P([0.0, -1.5, 0.24, -0.7, 0.4, -0.2, 0.42, 0.45, 0.26, 0.75, -0.26, 0.75, -0.42, 0.45, -0.4, -0.2, -0.24, -0.7]), [0], 0.12, flat(0.22), 0, 1.0, 0.0, 0)
	g.pull(Geo.P([0.0, -0.62, 0.22, -0.4, 0.24, 0.42, -0.24, 0.42, -0.22, -0.4]), [12, 0, 0, 0, 12], 0.03, flat(0.36), 0)
	for s in [-1.0, 1.0]:
		g.pull(ring(0.17, 10), [0, 1], 0.95, Transform3D(Basis(), Vector3(s * 0.62, 0.22, 0.42)), 0, 0.8)              # engines
		g.pull(ring(0.13, 10), [14], 0.04, Transform3D(Basis(), Vector3(s * 0.62, 0.22, 0.91)), 14)
		g.pull(Geo.P([0.2, 0.3, 0.72, 0.3, 0.9, 0.78, 0.74, 0.8]), [0, 12, 11, 11], 0.05, side(s * 1.3), 11)            # fins
		g.pull(ring(0.05, 8), [0], 0.9, Transform3D(Basis(), Vector3(s * 0.5, 0.24, -0.75)), 0)                        # guns
	g.pull(Geo.P([-1.6, 0.34, -1.2, 0.36, -0.95, 0.62, -1.05, 0.64]), [11, 0, 11, 12], 0.12, side(), 11)                # the nose rises
	return g.done()

static func walker_body() -> ArrayMesh:
	var g := Geo.new()
	# hull from the side: a long low beetle back over a dark belly
	g.pull(Geo.P([-2.3, 2.5, -1.7, 2.1, 1.7, 2.1, 2.3, 2.6, 2.2, 3.1, -2.5, 3.0]), [0], 2.6, side(), 0)
	g.pull(Geo.P([-2.9, 3.0, -2.5, 2.7, 2.3, 2.8, 2.7, 3.2, 2.3, 3.8, 1.2, 4.05, -1.3, 4.05, -2.4, 3.6]), [0, 0, 12, 11, 11, 1, 11, 11], 2.9, side(), 11)
	for s in [-1.0, 1.0]:
		g.pull(Geo.P([-2.2, 2.85, 2.0, 2.85, 2.35, 3.2, 1.7, 3.65, -1.8, 3.6, -2.4, 3.2]), [0, 0, 11, 11, 11, 0], 0.55, side(s * 1.62), 11)
		for z in [-1.75, 0.0, 1.75]:       # hip drums
			g.pull(ring(0.52, 12), [0, 1], 0.5, side(s * 1.82) * Transform3D(Basis(), Vector3(z, 3.0, 0)), 0)
			g.pull(ring(0.2, 8), [12], 0.06, side(s * 2.09) * Transform3D(Basis(), Vector3(z, 3.0, 0)), 12)
		g.pull(Geo.P([-2.95, 3.05, -2.7, 2.95, -2.45, 3.25, -2.7, 3.32]), [2], 0.5, side(s * 0.75), 2)                 # eyes
	g.pull(Geo.P([-2.75, 2.75, -2.0, 2.3, -1.6, 2.6, -2.5, 3.0]), [0, 0, 1, 1], 1.5, side(), 0)                         # jaw
	g.pull(Geo.P([1.9, 3.0, 2.95, 3.1, 3.0, 3.35, 2.1, 3.75]), [0, 14, 0, 0], 1.7, side(), 0)                           # engine vents
	return g.done()

static func walker_turret() -> ArrayMesh:
	var g := Geo.new()
	g.pull(ring(1.25, 12), [0], 0.3, flat(0.05), 0)
	g.pull(Geo.P([-1.5, 0.15, 1.3, 0.15, 1.6, 0.5, 1.2, 1.05, -0.7, 1.1, -1.65, 0.6]), [0, 11, 11, 1, 11, 11], 1.7, side(), 11)
	for s in [-1.0, 1.0]: g.pull(Geo.P([-1.1, 0.2, 1.0, 0.2, 1.2, 0.5, 0.8, 0.85, -0.8, 0.85, -1.25, 0.5]), [0, 11, 11, 11, 11, 11], 0.35, side(s * 0.98), 11)
	g.pull(Geo.P([0.2, 1.05, 0.8, 1.05, 0.8, 1.3, 0.35, 1.34]), [0, 0, 0, 12], 0.6, side(-0.35), 0)
	return g.done()

static func walker_gun() -> ArrayMesh:     # the long cannon and the machine gun beside it
	var g := Geo.new()
	g.pull(Geo.P([-0.42, -0.3, 0.42, -0.3, 0.5, 0.0, 0.42, 0.34, -0.42, 0.34, -0.5, 0.0]), [0], 1.0, Transform3D(Basis(), Vector3(0, 0, -0.1)), 0, 1.0)
	g.pull(ring(0.2, 10), [0, 1], 2.4, Transform3D(Basis(), Vector3(0, 0, -1.6)), 0, 0.85)
	g.pull(ring(0.27, 10), [0], 0.6, Transform3D(Basis(), Vector3(0, 0, -3.0)), 0)
	g.pull(ring(0.21, 10), [12], 0.06, Transform3D(Basis(), Vector3(0, 0, -2.62)), 12)
	g.pull(Geo.P([-0.14, -0.16, 0.14, -0.16, 0.18, 0.1, -0.18, 0.1]), [0, 11, 0, 11], 1.1, Transform3D(Basis(), Vector3(0.95, 0.15, 0.1)), 0)
	for i in 3: g.pull(ring(0.04, 6), [0], 1.0, Transform3D(Basis(), Vector3(0.95 + cos(i * 2.1) * 0.07, 0.12 + sin(i * 2.1) * 0.07, -0.8)), 0)
	return g.done()

static func leg(l: float, w: float) -> ArrayMesh:   # runs from the joint along -z; armour on top, a piston underneath
	var g := Geo.new()
	var lower := l > 3.0
	g.pull(ring(w * 0.75, 10), [0, 1], w * 1.2, side(), 0)
	g.pull(Geo.P([0.2, -w * 0.3, 0.2, w * 0.45, -l * 0.35, w * 0.8, -l * 0.8, w * (0.35 if lower else 0.55), -l, 0.02 if lower else w * 0.3, -l, -0.02 if lower else -w * 0.3, -l * 0.5, -w * 0.45]), [0, 11, 11, 11, 0, 0, 0], w * 0.8, side(), 11 if not lower else 0)
	g.pull(Geo.P([-l * 0.1, w * 0.6, -l * 0.35, w * 0.95, -l * 0.72, w * 0.6, -l * 0.72, w * 0.45, -l * 0.1, w * 0.45]), [1, 1, 12, 0, 0], w * 0.5, side(), 1)
	g.pull(ring(w * 0.13, 6), [1], l * 0.6, Transform3D(Basis(), Vector3(0, -w * 0.55, -l * 0.42)), 0)
	if lower: g.pull(Geo.P([-l * 0.9, -w * 0.5, -l * 0.9, w * 0.5, -l - 0.04, w * 0.7, -l - 0.04, -w * 0.7]), [0], w * 1.2, side(), 0)
	return g.done()

static func grenade() -> ArrayMesh:
	var g := Geo.new()
	g.pull(ring(0.034, 10), [0, 11], 0.075, flat(0.0), 0)
	g.pull(ring(0.037, 10), [12], 0.008, flat(0.012), 12)
	g.pull(ring(0.022, 8), [1], 0.03, flat(0.05), 1)
	g.pull(Geo.P([0.0, 0.06, 0.045, 0.05, 0.05, -0.03, 0.042, -0.03, 0.036, 0.044, 0.0, 0.05]), [1], 0.014, Transform3D(), 1)
	return g.done()

static func binoculars() -> ArrayMesh:
	var g := Geo.new()
	for s in [-1.0, 1.0]:
		g.pull(ring(0.034, 12), [0, 11], 0.12, Transform3D(Basis(), Vector3(s * 0.04, 0, -0.03)), 3)
		g.pull(ring(0.024, 12), [0], 0.06, Transform3D(Basis(), Vector3(s * 0.034, 0.004, 0.05)), 10)
		g.pull(ring(0.037, 12), [12], 0.006, Transform3D(Basis(), Vector3(s * 0.04, 0, -0.085)), 0)
	g.pull(Geo.P([-0.03, -0.018, 0.03, -0.018, 0.024, 0.026, -0.024, 0.026]), [0, 11, 1, 11], 0.09, Transform3D(), 0)
	return g.done()

static func sight() -> ArrayMesh:      # an open eight-sided window on a rail block
	var g := Geo.new()
	var n := 8
	for i in n:
		var a := (i + 0.5) * TAU / n
		var b := (i + 1.5) * TAU / n
		var p := Vector2(cos(a) * 0.05, sin(a) * 0.038); var q := Vector2(cos(b) * 0.05, sin(b) * 0.038)
		g.pull(PackedVector2Array([p, p * 1.13, q * 1.13, q]), [0, 0, 0, 12], 0.05, Transform3D(), 0)
	g.pull(Geo.P([-0.026, -0.075, 0.026, -0.075, 0.034, -0.036, -0.034, -0.036]), [0, 11, 0, 11], 0.09, Transform3D(), 0)
	return g.done()

static func bomb() -> ArrayMesh:       # a hard case with a lit panel and three cells
	var g := Geo.new()
	g.pull(Geo.P([-0.34, 0.0, 0.34, 0.0, 0.4, 0.06, 0.4, 0.24, 0.33, 0.32, -0.33, 0.32, -0.4, 0.24, -0.4, 0.06]), [0, 11, 0, 11, 0, 11, 0, 11], 0.52, Transform3D(), 0)
	for x in [-0.2, 0.0, 0.2]: g.pull(ring(0.07, 10), [0, 1], 0.36, Transform3D(Basis(), Vector3(x, 0.37, -0.04)), 14)
	g.pull(Geo.P([-0.13, 0.33, 0.13, 0.33, 0.13, 0.36, -0.13, 0.36]), [2], 0.12, Transform3D(Basis(), Vector3(0, 0.0, 0.18)), 2)
	return g.done()

static func sword() -> ArrayMesh:      # the mech's blade, 5.4 m: a dark spine with a burning edge on both sides. The hand holds z = 0
	var g := Geo.new()
	var lay := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
	# seen flat: tang, shoulders, long edge, clipped point. Two halves so both faces are bevelled
	g.pull(Geo.P([-0.15, 0.55, 0.15, 0.55, 0.3, 0.8, 0.27, 4.3, 0.02, 5.3, -0.18, 4.7, -0.3, 4.2, -0.32, 0.8]), [0, 12, 12, 12, 12, 12, 12, 12], 0.05, lay, 2)
	g.pull(Geo.P([-0.1, 0.5, 0.1, 0.5, 0.17, 0.85, 0.15, 4.0, 0.0, 4.5, -0.15, 4.0, -0.18, 0.85]), [0, 0, 1, 0, 0, 0, 0], 0.13, lay, 0)
	g.pull(Geo.P([-0.46, 0.38, 0.46, 0.38, 0.55, 0.5, 0.42, 0.66, -0.42, 0.66, -0.55, 0.5]), [0, 1, 0, 1, 0, 1], 0.24, lay, 0)
	g.pull(Geo.P([-0.08, -0.05, 0.0, -0.09, 0.08, -0.05, 0.1, 0.02, 0.05, 0.1, -0.05, 0.1, -0.1, 0.02]), [10, 10, 0, 10, 10, 10, 0], 1.0, Transform3D(Basis(), Vector3(0, 0, 0.12)), 0)
	return g.done()
