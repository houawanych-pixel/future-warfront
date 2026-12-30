class_name Nav
extends RefCounted
# Where soldiers on foot can go: a grid of 2 m squares over the whole map, changed as buildings come down.
var a := AStarGrid2D.new()
var o := Vector2(-Plan.HALF.x, -Plan.HALF.y)
var high := {}                 # squares with rubble you climb over
var _owner := {}

func _init() -> void:
	a.region = Rect2i(0, 0, int(Plan.HALF.x), int(Plan.HALF.y))
	a.cell_size = Vector2(2, 2)
	a.offset = o + Vector2.ONE
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.update()

func cell(p: Vector3) -> Vector2i:
	return Vector2i(((Vector2(p.x, p.z) - o) / 2.0).floor()).clamp(Vector2i.ZERO, a.region.size - Vector2i.ONE)

func block_box(t: Transform3D, size: Vector2, pad: float, who = null) -> void:
	var h := size * 0.5 + Vector2.ONE * pad
	var r := h.length()
	var inv := t.affine_inverse()
	var c0 := cell(t.origin - Vector3(r, 0, r)); var c1 := cell(t.origin + Vector3(r, 0, r))
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var p := a.get_point_position(Vector2i(x, y))
			var q := inv * Vector3(p.x, t.origin.y, p.y)
			if absf(q.x) < h.x and absf(q.z) < h.y:
				var was := a.is_point_solid(Vector2i(x, y))
				a.set_point_solid(Vector2i(x, y))
				if who != null and not was:
					if not _owner.has(who): _owner[who] = []
					_owner[who].append(Vector2i(x, y))

func clear_block(who) -> void:
	for c in _owner.get(who, []): a.set_point_solid(c, false)
	_owner.erase(who)

func rubble(boxes: Array) -> void:
	for b: AABB in boxes:
		if b.position.y > 3.0: continue
		var c0 := cell(b.position + b.size * 0.12); var c1 := cell(b.end - b.size * 0.12)
		for y in range(c0.y, c1.y + 1):
			for x in range(c0.x, c1.x + 1):
				var c := Vector2i(x, y)
				if b.end.y > 3.4: a.set_point_solid(c)
				elif b.end.y > 0.35:
					high[c] = true
					a.set_point_weight_scale(c, 1.0 + b.end.y)

func free_near(p: Vector3) -> Vector2i:
	var c := cell(p)
	if not a.is_point_solid(c): return c
	for r in range(1, 14):
		for dx in range(-r, r + 1):
			for dy in [-r, r]:
				for q in [c + Vector2i(dx, dy), c + Vector2i(dy, dx)]:
					if a.is_in_boundsv(q) and not a.is_point_solid(q): return q
	return c

func path(from: Vector3, to: Vector3) -> PackedVector2Array:
	return a.get_point_path(free_near(from), free_near(to), true)
