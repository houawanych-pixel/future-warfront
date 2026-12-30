class_name Fx
extends Node3D
# Explosions, smoke, dust and sound: the Global Mecha Strike effects, sized for real metres and a soldier's eye.
var vfx: Vfx
var shake := 0.0
var _voices := 0
var _r := RandomNumberGenerator.new()
var _wisps: Array = []
var _a := {}
var light := OS.has_feature("web")

func _ready() -> void:
	Vfx.earth = Color(1.05, 1.0, 0.94)
	vfx = Vfx.new()
	add_child(vfx)
	vfx.setup(0.75 if light else 1.3)

func snd(n: String) -> AudioStream:
	if not _a.has(n):
		var p := "res://assets/audio/%s.mp3" % n
		_a[n] = load(p) if ResourceLoader.exists(p) else null
	return _a[n]

func sound(n: String, pos: Vector3, db := 0.0, pitch := 1.0, reach := 26.0) -> void:
	var cam := get_viewport().get_camera_3d()
	if _voices > 24 or cam == null: return
	var d := cam.global_position.distance_to(pos)
	if d > reach * 11.0: return
	var s := snd(n)
	if s == null: return
	_voices += 1
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch * _r.randf_range(0.93, 1.07)
	p.unit_size = reach
	p.max_db = 4.0
	p.attenuation_filter_cutoff_hz = 20500.0 if d < 60.0 else 3500.0
	add_child(p)
	p.global_position = pos
	p.play()
	get_tree().create_timer(minf(s.get_length() / p.pitch_scale, 8.0)).timeout.connect(func():
		_voices -= 1
		p.queue_free())

func puff(p: Vector3, s: float, c: Color, secs: float, rise := 0.4, grow := 1.8) -> void:
	vfx.emit(Vfx.PUFF, p, Vector3(_r.randf_range(-0.2, 0.2), 0, _r.randf_range(-0.2, 0.2)) / secs, s * 1.2, s * 1.4 * grow, secs * 1.35, Color(c.r, c.g, c.b, c.a * 0.62), rise / secs, 0.0, 0.0, _r.randf_range(-0.5, 0.5), _r.randf_range(3.0, 10.0))

func flash(p: Vector3, s: float, c: Color) -> void:
	vfx.emit(Vfx.GLOW, p, Vector3.ZERO, s * 1.5, s * 0.7, 0.09, c)

func tracer(a: Vector3, b: Vector3, c: Color) -> void:
	var l := a.distance_to(b)
	if l < 1.0: return
	var dir := (b - a) / l
	var bolt := minf(4.0, l * 0.6)
	vfx.emit(Vfx.BOLT, a + dir * bolt * 0.5, dir * 170.0, 0.1, bolt, maxf(0.03, (l - bolt) / 170.0), c)

func sparks(p: Vector3, n: int, speed: float, k := 1.0) -> void:
	for i in n:
		var d := Vector3(_r.randf_range(-1, 1), _r.randf_range(0.2, 1.4), _r.randf_range(-1, 1)).normalized() * speed * _r.randf_range(0.5, 1.5)
		vfx.emit(Vfx.SPARK, p, d, 0.05 * k, _r.randf_range(0.25, 0.6) * k, _r.randf_range(0.35, 1.1), Color(1.0, _r.randf_range(0.45, 0.75), 0.2), -9.0, 0.7)

func hit(p: Vector3, n: Vector3) -> void:       # a bullet on concrete
	puff(p + n * 0.15, 0.4, Color(0.6, 0.57, 0.53, 0.85), 0.7, 0.3)
	sparks(p, 2, 3.5, 0.7)
	if _r.randf() < 0.3: debris(p, 0.7, 2, Color(0.4, 0.38, 0.36), 0.05, 8.0)
	if _r.randf() < 0.15: sound("HLRTS_SFX_ricochet", p, -9.0, 1.0, 9.0)

func debris(p: Vector3, r: float, n: int, c: Color, s: float, stay := 40.0, floor_y := 0.05) -> void:
	for i in n:
		var a := _r.randf() * TAU
		var up := _r.randf_range(0.45, 1.0) * sqrt(minf(r, 9.0)) * 4.2
		var out := _r.randf_range(0.2, 1.0) * r / maxf(0.35, up / 4.9)
		vfx.chunk(p, Vector3(cos(a) * out, up, sin(a) * out), s * _r.randf_range(0.4, 1.8), c * _r.randf_range(0.7, 1.25), stay * _r.randf_range(0.8, 1.5), Vector3(_r.randf_range(-1, 1), _r.randf_range(-1, 1), _r.randf_range(-1, 1)) * 11.0, floor_y)

func jolt(k: float, pos: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		shake = maxf(shake, k * clampf(1.0 - cam.global_position.distance_to(pos) / 110.0, 0.0, 1.0))

func explosion(pos: Vector3, r: float) -> void:
	sound("explosion_small" if r < 5.0 else "explosion_big", pos, 2.0 if r < 5.0 else 7.0, 1.0, 34.0)
	var p := pos + Vector3.UP * 0.4
	vfx.emit(Vfx.GLOW, p + Vector3.UP * 0.4, Vector3.ZERO, r * 4.2, r * 2.0, 0.16, Color(1.0, 0.72, 0.35))
	var grounded := pos.y < 2.0
	if grounded:
		for i in 2:
			vfx.emit(Vfx.DIRT, p + Vector3(_r.randf_range(-0.5, 0.5) * r, -0.3, _r.randf_range(-0.3, 0.3) * r), Vector3.ZERO, r * 1.0, r * _r.randf_range(1.6, 2.2), _r.randf_range(2.6, 3.6), Color(0.4, 0.33, 0.28, 0.85), 0.0, 0.0, 0.0, _r.randf_range(-0.35, 0.35), 0.0, 0.05)
	# the fireball itself: one big rolling core and flames bursting out of its sides, as in Global Mecha Strike
	vfx.emit(Vfx.FIRE, p, Vector3.ZERO, r * 1.5, r * 2.35, _r.randf_range(2.3, 2.9), Color(0.3, 0.27, 0.26, 1.0), 0.45, 0.0, 1.0, _r.randf_range(-0.25, 0.25))
	for i in 2 + int(r * 0.5):
		var a := _r.randf() * TAU
		var d := Vector3(cos(a), _r.randf_range(0.0, 0.7), sin(a)) * r
		vfx.emit(Vfx.FIRE, p + d * 0.3, d * 0.7, r * 0.7, r * _r.randf_range(1.0, 1.5), _r.randf_range(1.5, 2.3), Color(0.26, 0.23, 0.22, 0.95), 0.4, 2.2, 1.0, _r.randf_range(-0.5, 0.5), 0.0, _r.randf_range(0.02, 0.16))
	streaks(p, 4 if light else 7, 9.0 + r)
	if not light:
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.7, 0.35)
		l.light_energy = 7.0
		l.omni_range = r * 3.5
		add_child(l)
		l.global_position = p + Vector3.UP
		var tw := l.create_tween()
		tw.tween_property(l, "light_energy", 0.0, 0.5)
		tw.tween_callback(l.queue_free)
	for i in int(6 + r):
		var a := _r.randf() * TAU
		vfx.emit(Vfx.PUFF, p, Vector3(cos(a), _r.randf_range(0, 0.3), sin(a)) * r * _r.randf_range(1.8, 3.4), r * 0.4, r * _r.randf_range(0.8, 1.2), _r.randf_range(2.0, 3.6), Color(0.52, 0.46, 0.41, 0.6), 0.15, 3.0, 0.0, _r.randf_range(-0.6, 0.6), 2.0)
	vfx.emit(Vfx.PUFF, p + Vector3.UP * r * 0.6, Vector3(0.6, 0, 0.1), r * 1.1, r * 2.5, _r.randf_range(7.0, 10.0), Color(0.2, 0.185, 0.18, 0.6), 0.6, 0.0, 0.0, _r.randf_range(-0.6, 0.6), 6.0, 0.6)
	sparks(p, int(8 + r * 5), 6.0 + r, 1.5)
	debris(p, r * 1.6, int(10 + r * 4), Color(0.34, 0.31, 0.29), 0.16)
	if grounded:
		vfx.emit(Vfx.SCORCH, pos * Vector3(1, 0, 1) + Vector3.UP * _r.randf_range(0.03, 0.06), Vector3.ZERO, r * 1.8, r * 1.8, 150.0, Color(0.05, 0.045, 0.04, 0.85), 0.0, 0.0, 0.0, _r.randf() * TAU)
	jolt(clampf(r * 0.1, 0.1, 0.8), pos)

# broken glass: bright slivers thrown out and left on the floor
func shards(p: Vector3, size: Vector2) -> void:
	for i in 16 if light else 26:
		var at := p + Vector3(_r.randf_range(-0.4, 0.4) * size.x, _r.randf_range(-0.45, 0.45) * size.y, _r.randf_range(-0.4, 0.4) * size.x)
		vfx.chunk(at, Vector3(_r.randf_range(-2, 2), _r.randf_range(-0.5, 2.0), _r.randf_range(-2, 2)), _r.randf_range(0.04, 0.17), Color(0.62, 0.78, 0.84) * _r.randf_range(0.6, 1.3), 30.0, Vector3(_r.randf_range(-1, 1), _r.randf_range(-1, 1), _r.randf_range(-1, 1)) * 14.0, maxf(0.03, p.y - size.y * 0.5 - 0.9))
	puff(p, 0.9, Color(0.75, 0.8, 0.82, 0.35), 0.6, 0.1)

# pieces that fly out burning and draw a smoking arc behind them
func streaks(p: Vector3, n: int, v: float) -> void:
	for i in n:
		var a := _r.randf() * TAU
		var u := Vector3(cos(a), _r.randf_range(0.5, 1.5), sin(a)) * v * _r.randf_range(0.6, 1.1)
		var w := _r.randf_range(0.25, 0.5)
		var last := p
		for j in range(1, 7):
			var t := j * 0.16
			var q := p + u * t + Vector3.DOWN * 4.9 * t * t
			if q.y < 0.1: break
			vfx.emit(Vfx.TRAIL, (last + q) * 0.5, q - last, w, w * 3.2, _r.randf_range(1.8, 3.0), Color(0.3, 0.28, 0.27, 0.75 - j * 0.07), 0.25, 0.0, 0.0, 0.0, 0.0, t - 0.14)
			if j < 5: vfx.emit(Vfx.GLOW, q, Vector3.ZERO, 0.9, 0.3, 0.14, Color(1.0, 0.6, 0.22), 0.0, 0.0, 0.0, 0.0, 0.0, t - 0.1)
			last = q

func small(p: Vector3) -> void:
	sound("explosion_small", p, -7.0, 1.3)
	flash(p, 3.0, Color(1.0, 0.75, 0.35))
	vfx.emit(Vfx.FIRE, p, Vector3.ZERO, 2.0, 3.6, _r.randf_range(1.0, 1.6), Color(0.28, 0.25, 0.24, 0.95), 0.6, 0.0, 1.0, _r.randf_range(-0.6, 0.6))
	sparks(p, 8, 7.0)

# the rolling wall of dust when something big comes down, and the haze it leaves hanging in the air
func dust_wall(pos: Vector3, r: float) -> void:
	var n := 14 if light else 22
	for i in n:
		var a := (i + _r.randf()) * TAU / n
		var g := _r.randf_range(0.5, 0.64)
		vfx.emit(Vfx.PUFF, pos + Vector3.UP * 0.6, Vector3(cos(a), 0, sin(a)) * r * _r.randf_range(1.1, 1.9), r * 0.3, r * _r.randf_range(0.7, 1.05), _r.randf_range(6.0, 10.0), Color(g, g * 0.95, g * 0.89, 0.85), 0.2, 1.5, 0.0, _r.randf_range(-0.6, 0.6), _r.randf_range(0.0, 5.0), _r.randf_range(0.0, 0.25))
	for i in 7:
		var g := _r.randf_range(0.4, 0.54)
		vfx.emit(Vfx.PUFF, pos + Vector3(_r.randf_range(-0.5, 0.5) * r, 0.8, _r.randf_range(-0.5, 0.5) * r), Vector3(_r.randf_range(-0.2, 0.5), 0, _r.randf_range(-0.2, 0.2)), r * 0.45, r * _r.randf_range(1.0, 1.5), _r.randf_range(9.0, 14.0), Color(g, g * 0.95, g * 0.9, 0.8), _r.randf_range(0.4, 0.8), 0.0, 0.0, _r.randf_range(-0.6, 0.6), _r.randf_range(2.0, 8.0), _r.randf_range(0.0, 0.9))
	debris(pos + Vector3.UP * 1.5, r * 1.3, int(26 + r * 3), Color(0.42, 0.4, 0.38), 0.34, 90.0)
	_wisps.append({"p": pos, "r": r, "left": 14 if light else 22, "t": 1.5})

func _process(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 1.4)
	for i in range(_wisps.size() - 1, -1, -1):
		var w: Dictionary = _wisps[i]
		w.t -= dt
		if w.t > 0.0: continue
		w.t = 0.35
		w.left -= 1
		var at: Vector3 = w.p + Vector3(_r.randf_range(-1, 1) * w.r, _r.randf_range(0.7, 6.5), _r.randf_range(-1, 1) * w.r)
		var g := _r.randf_range(0.52, 0.66)      # soft round haze: the old long strips looked like bars sticking out of the building
		vfx.emit(Vfx.PUFF, at, Vector3(_r.randf_range(0.2, 0.7), 0.05, _r.randf_range(-0.3, 0.3)), _r.randf_range(2.5, 4.5), _r.randf_range(7.0, 11.0), _r.randf_range(10.0, 16.0), Color(g, g * 0.96, g * 0.91, _r.randf_range(0.16, 0.28)), _r.randf_range(0.02, 0.1), 0.0, 0.0, _r.randf_range(-0.6, 0.6), _r.randf_range(2.0, 8.0))
		if w.left <= 0: _wisps.remove_at(i)

func burn(pos: Vector3, secs: float, k := 1.0) -> void:
	var t := Timer.new()
	t.wait_time = 0.24 if light else 0.17
	add_child(t)
	var left := [secs]
	var n := [0]
	t.timeout.connect(func():
		left[0] -= t.wait_time
		if left[0] <= 0.0:
			t.queue_free()
			return
		var f := clampf(left[0] / (secs * 0.4), 0.25, 1.0)
		var p := pos + Vector3(_r.randf_range(-0.6, 0.6), 0, _r.randf_range(-0.6, 0.6)) * k
		vfx.emit(Vfx.FIRE, p + Vector3.UP * 0.1, Vector3.ZERO, k * 1.2 * f, k * _r.randf_range(1.6, 2.4) * f, _r.randf_range(0.5, 0.9), Color(0.2, 0.17, 0.16, 0.5), 1.4, 0.0, 0.95, _r.randf_range(-0.5, 0.5), 104.0)
		n[0] += 1
		if n[0] % 3 == 0:
			var g := _r.randf_range(0.13, 0.22)
			vfx.emit(Vfx.PUFF, p + Vector3.UP * k, Vector3(_r.randf_range(0.4, 0.9), 0, _r.randf_range(-0.1, 0.1)), k * 1.0, k * _r.randf_range(3.0, 4.6), _r.randf_range(5.0, 8.0), Color(g, g * 0.95, g * 0.93, 0.7 * f), _r.randf_range(1.1, 1.7), 0.0, 0.0, _r.randf_range(-0.7, 0.7), 4.0))
	t.start()
