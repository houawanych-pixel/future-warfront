class_name Rubble
extends Node3D
# Falling pieces with real physics. When they come to rest they are welded into one heap that is part of the map:
# solid to stand on, climb over, hide behind and walk through. It never fades.
var game: Node
var secs := 6.5
var _all: Array = []
var _t := 0.0
var _thumps := 0

static func make(g: Node, a_secs := 6.5) -> Rubble:
	var r := Rubble.new()
	r.game = g
	r.secs = a_secs
	g.world.add_child(r)
	return r

func add(n: Node3D, hull: ConvexPolygonShape3D, size: Vector3, vel: Vector3, spin: Vector3) -> void:
	var at := n.global_transform
	var k := at.basis.get_scale().x
	var b := RigidBody3D.new()
	b.collision_layer = 4
	b.collision_mask = 5
	b.mass = clampf(size.x * size.y * size.z * 0.6, 1.0, 90.0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.95
	pm.bounce = 0.08
	b.physics_material_override = pm
	b.angular_damp = 0.8
	var cs := CollisionShape3D.new()
	cs.shape = hull
	b.add_child(cs)
	add_child(b)
	b.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	n.get_parent().remove_child(n)
	b.add_child(n)
	n.transform = Transform3D(Basis().scaled(Vector3.ONE * k), Vector3.ZERO)
	b.linear_velocity = vel
	b.angular_velocity = spin
	_all.append({"b": b, "size": size, "vy": 0.0, "hit": false})

func _physics_process(dt: float) -> void:
	_t += dt
	var still := true
	for a in _all:
		var b: RigidBody3D = a.b
		var vy := b.linear_velocity.y
		if not a.hit and a.vy < -4.0 and vy > a.vy + 2.5:
			a.hit = true
			_thump(b.global_position, a.size, -a.vy)
		a.vy = vy
		if b.linear_velocity.length_squared() > 0.5: still = false
	if (_t > secs * 0.55 and still) or _t > secs:
		set_physics_process(false)
		_settle()

func _thump(p: Vector3, size: Vector3, speed: float) -> void:
	var s := maxf(size.x, maxf(size.y, size.z))
	var fx: Fx = game.fx
	for i in 3:
		var a := randf() * TAU
		fx.puff(p + Vector3(cos(a) * s * 0.4, -s * 0.2, sin(a) * s * 0.4), 0.8 + s * 0.35, Color(0.58, 0.54, 0.5, 0.7), randf_range(2.4, 4.5), 0.7, 2.2)
	fx.debris(p, s * 0.8, 5, Color(0.4, 0.38, 0.36), 0.22, 80.0)
	fx.jolt(clampf(s * speed * 0.006, 0.05, 0.4), p)
	_thumps += 1
	if _thumps % 3 == 1:
		fx.sound(["thrown_crash_1", "HLRTS_SFX_mech_wall_smash", "table_slam_1"][_thumps % 3], p, -3.0, randf_range(0.6, 0.85), 24.0)
	game.crush(p, s * 0.55 + 0.6, 130.0)

func _settle() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("rubble", true)
	add_child(body)
	var tools := {}
	var boxes: Array = []
	for a in _all:
		var b: RigidBody3D = a.b
		if b.global_position.y < -2.0:
			b.queue_free()
			continue
		var cs := CollisionShape3D.new()
		cs.shape = (b.get_child(0) as CollisionShape3D).shape
		body.add_child(cs)
		cs.global_transform = b.global_transform
		boxes.append(b.global_transform * AABB(-a.size * 0.5, a.size))
		for m in b.find_children("*", "MeshInstance3D", true, false):
			for s in m.mesh.get_surface_count():
				var mat: Material = m.get_active_material(s)
				if not tools.has(mat):
					tools[mat] = SurfaceTool.new()
				tools[mat].append_from(m.mesh, s, global_transform.affine_inverse() * m.global_transform)
		b.queue_free()
	_all.clear()
	for mat in tools:
		var one := MeshInstance3D.new()
		one.mesh = tools[mat].commit()
		one.material_override = mat
		add_child(one)
	game.nav.rubble(boxes)
