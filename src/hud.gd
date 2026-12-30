class_name Hud
extends Control
# Everything on the glass: the start screen, flags and tickets, map, health, ammo and the thumb controls.
var game: Node
var F6: Font = preload("res://assets/saira600.woff2")
var F8: Font = preload("res://assets/saira800.woff2")
const INK := Color(0.93, 0.95, 0.96)
const DIM := Color(0.93, 0.95, 0.96, 0.55)
const PLATE := Color(0.03, 0.045, 0.06, 0.62)
var touch := DisplayServer.is_touchscreen_available()
var _stick := -1
var _stick_at := Vector2.ZERO
var _stick_v := Vector2.ZERO
var _look := -1
var _held := {}
var _btn := {}
var _run := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _layout() -> void:
	var s := size
	_btn = {"fire": [Vector2(s.x - 122, s.y - 196), 58.0], "jump": [Vector2(s.x - 62, s.y - 74), 46.0], "aim": [Vector2(s.x - 236, s.y - 128), 38.0],
		"swap": [Vector2(s.x - 176, s.y - 50), 34.0], "reload": [Vector2(s.x - 268, s.y - 46), 30.0], "fire2": [Vector2(62, s.y - 330), 38.0]}

func _process(_dt: float) -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	_layout()
	var p: Player = game.player
	var k := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if Input.is_physical_key_pressed(KEY_A): k.x = -1
	if Input.is_physical_key_pressed(KEY_D): k.x = 1
	if Input.is_physical_key_pressed(KEY_W): k.y = -1
	if Input.is_physical_key_pressed(KEY_S): k.y = 1
	if not game.opts.has("test"):
		p.want_move = _stick_v if _stick >= 0 else k
		p.want_sprint = (_stick >= 0 and _stick_v.y < -0.92) or Input.is_physical_key_pressed(KEY_SHIFT)
		p.want_jump = _held.values().has("jump") or Input.is_physical_key_pressed(KEY_SPACE)
		p.want_fire = _held.values().has("fire") or _held.values().has("fire2") or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	queue_redraw()

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch = true
		if e.pressed: _press(e.index, e.position)
		else:
			if e.index == _stick: _stick = -1; _stick_v = Vector2.ZERO
			if e.index == _look: _look = -1
			_held.erase(e.index)
	elif e is InputEventScreenDrag:
		if e.index == _stick:
			_stick_v = ((e.position - _stick_at) / 72.0).limit_length(1.0)
		elif e.index == _look or _held.has(e.index):
			game.player.look(e.relative * 0.0052)
	elif e is InputEventMouseButton and e.pressed and not touch:
		if not game.live: _menu(e.position)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e.button_index == MOUSE_BUTTON_RIGHT: game.player.aiming = not game.player.aiming
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		game.player.look(e.relative * 0.0024)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1: game.player.swap(0)
			KEY_2: game.player.swap(1)
			KEY_R: _reload()
			KEY_T: game.day.hour += 3.0

func _press(i: int, at: Vector2) -> void:
	if not game.live:
		_menu(at)
		return
	for b in _btn:
		if at.distance_to(_btn[b][0]) < _btn[b][1] * 1.2:
			_held[i] = b
			match b:
				"swap": game.player.swap(1 - game.player.weapon)
				"aim": game.player.aiming = not game.player.aiming
				"reload": _reload()
			return
	if at.x < size.x * 0.42 and _stick < 0:
		_stick = i; _stick_at = at; _stick_v = Vector2.ZERO
	elif _look < 0: _look = i

func _reload() -> void:
	var p: Player = game.player
	if p.reload <= 0.0 and p.spare[p.weapon] > 0 and p.ammo[p.weapon] < [30, 1][p.weapon]: p.reload = [1.7, 2.4][p.weapon]

func _menu(at: Vector2) -> void:
	if game.over >= 0:
		get_tree().reload_current_scene()
		return
	for t in 2:
		if _card(t).has_point(at):
			game.fx.sound("GMS_SFX_ui_confirm", game.player.global_position)
			game.start(t)
			if not touch: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _card(t: int) -> Rect2:
	var w := minf(300.0, size.x * 0.3)
	return Rect2(size.x * 0.5 + (-w - 10 if t == 0 else 10.0), size.y * 0.6, w, 92)

func txt(f: Font, at: Vector2, s: String, px: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	if al == HORIZONTAL_ALIGNMENT_CENTER: at.x -= 300; w = 600
	if al == HORIZONTAL_ALIGNMENT_RIGHT: at.x -= 600; w = 600
	draw_string(f, at + Vector2(1.5, 1.5), s, al, w, px, Color(0, 0, 0, c.a * 0.6))
	draw_string(f, at, s, al, w, px, c)

func _draw() -> void:
	p_gun()
	if not game.live:
		_front()
		return
	var p: Player = game.player
	var c := size * 0.5
	var mine: Color = game.colors[p.team][1]
	_top(c)
	_marks()
	_map(Vector2(20, 20))
	# health and suit
	if p.up:
		var hurt := clampf(1.0 - p.hp / 100.0, 0, 1)
		if game.now - p.last_hit < 1.2:
			var d := p.global_transform.basis.inverse() * (p.hurt_from - p.global_position)
			var a := atan2(d.x, -d.z) - PI * 0.5
			draw_arc(c, 92, a - 0.35, a + 0.35, 14, Color(1, 0.25, 0.15, 1.2 - (game.now - p.last_hit)), 7, true)
		if hurt > 0.45: draw_rect(Rect2(Vector2.ZERO, size), Color(0.5, 0.02, 0.0, (hurt - 0.45) * 0.4))
		var g := 5.0 + p.velocity.length() * 1.2
		if not p.aiming:
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: draw_line(c + d * g, c + d * (g + 9), INK, 2.0)
		draw_circle(c, 1.8, INK)
		if p.hit_mark > 0.0:
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(c + d * 8, c + d * 16, Color(1, 1, 1, p.hit_mark), 2.5)
		var b := Vector2(c.x - 170, size.y - 34)
		draw_rect(Rect2(b, Vector2(160, 9)), PLATE)
		draw_rect(Rect2(b, Vector2(160 * p.hp / 100.0, 9)), INK if p.hp > 35 else Color(1, 0.35, 0.2))
		draw_rect(Rect2(b + Vector2(0, 14), Vector2(160, 4)), PLATE)
		draw_rect(Rect2(b + Vector2(0, 14), Vector2(160 * p.fuel, 4)), mine)
		txt(F6, b + Vector2(0, -6), "%d" % ceili(p.hp), 20, INK)
		txt(F8, Vector2(c.x + 60, size.y - 20), "RELOADING" if p.reload > 0 else "%d" % p.ammo[p.weapon], 34 if p.reload <= 0 else 20, INK)
		if p.reload <= 0: txt(F6, Vector2(c.x + 112, size.y - 20), "/ %d" % p.spare[p.weapon], 18, DIM)
		txt(F6, Vector2(c.x + 60, size.y - 54), ["RIFLE", "ROCKET"][p.weapon], 14, DIM)
	else:
		txt(F8, c + Vector2(0, -10), "YOU'RE DOWN", 44, INK, HORIZONTAL_ALIGNMENT_CENTER)
		txt(F6, c + Vector2(0, 24), "Back in %d" % ceili(5.0 - p._down), 20, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for i in game.feed.size():
		var q: Array = game.feed[i]
		var a := clampf(6.0 - (game.now - q[2]), 0, 1)
		if a > 0: txt(F6, Vector2(size.x - 24, 96 + i * 24), q[0], 17, Color(q[1], a), HORIZONTAL_ALIGNMENT_RIGHT)
	if touch or game.opts.has("touch"): _controls(mine)

func p_gun() -> void: game.player.gun.visible = game.live and game.player.up

func _top(c: Vector2) -> void:
	var t: Array = game.tickets
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var x := c.x + s * 128
		var w := 150.0
		draw_rect(Rect2(Vector2(x if s > 0 else x - w, 20), Vector2(w, 26)), PLATE)
		var k: float = w * t[i] / game.TICKETS
		draw_rect(Rect2(Vector2(x if s > 0 else x - k, 20), Vector2(k, 26)), Color(game.colors[i][0], 0.95))
		txt(F8, Vector2(x + s * 10, 40), str(t[i]), 20, INK, HORIZONTAL_ALIGNMENT_LEFT if s > 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 5:
		var at := Vector2(c.x + (i - 2) * 46, 33)
		_flag(at, i, 17)
	txt(F6, Vector2(c.x, 72), game.day.clock(), 16, DIM, HORIZONTAL_ALIGNMENT_CENTER)

func _flag(at: Vector2, i: int, r: float) -> void:
	var o: int = game.owner_of[i]
	var h: float = game.hold[i]
	draw_circle(at, r, Color(game.colors[o][0], 0.95) if o >= 0 else Color(0.2, 0.23, 0.26, 0.85))
	if absf(h) < 1.0 and absf(h) > 0.01:
		draw_arc(at, r + 2, -PI * 0.5, -PI * 0.5 + TAU * absf(h), 24, game.colors[0 if h < 0 else 1][1], 3.0, true)
	var px := int(r * 1.15)
	txt(F8, at + Vector2(0, px * 0.36), Plan.FLAGS[i][0], px, INK, HORIZONTAL_ALIGNMENT_CENTER)

func _marks() -> void:
	var cam: Camera3D = game.player.cam
	for i in 5:
		var p: Vector3 = Plan.FLAGS[i][2] + Vector3.UP * 13.0
		if cam.is_position_behind(p): continue
		var at := cam.unproject_position(p)
		if not Rect2(Vector2(0, 90), size - Vector2(0, 200)).has_point(at): continue
		_flag(at, i, 14)
		txt(F6, at + Vector2(0, 32), "%d m" % game.player.global_position.distance_to(Plan.FLAGS[i][2]), 13, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for u in game.units:           # names over your own side, close by
		if u.up and u.team == game.player.team:
			var h: Vector3 = u.global_position + Vector3.UP * (u._alt + u.K.h + 0.35)
			if game.eye_near(h, 45.0) and not cam.is_position_behind(h):
				var at := cam.unproject_position(h)
				if Rect2(Vector2.ZERO, size).has_point(at): draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -5), at + Vector2(5, -5), at + Vector2(0, 2)]), Color(game.colors[u.team][1], 0.9))

func _map(at: Vector2) -> void:
	var r := 82.0
	var k := r / 85.0
	var c := at + Vector2(r, r)
	var p: Player = game.player
	draw_circle(c, r, PLATE)
	var turn := Transform2D(p.rotation.y, Vector2.ZERO)
	var put := func(w: Vector3) -> Vector2: return turn * (Vector2(w.x - p.global_position.x, w.z - p.global_position.z) * k)
	for s in game.city.structures:
		if s.dead or s.kind == "span": continue
		var q: Vector2 = put.call(s.global_position)
		if q.length() > r - 8: continue
		var h := Vector2(s.size.x, s.size.z) * 0.5 * k
		var ang: float = p.rotation.y - s.rotation.y
		var pts := PackedVector2Array()
		for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: pts.append(c + q + (e * h).rotated(ang))
		draw_colored_polygon(pts, Color(0.62, 0.68, 0.74, 0.42))
	for u in game.units:
		if not u.up: continue
		if u.team != p.team and game.now - u.shot_at > 1.5: continue
		var q: Vector2 = put.call(u.global_position)
		if q.length() < r - 4: draw_circle(c + q, 2.8, game.colors[u.team][1])
	for i in 5:
		var q: Vector2 = put.call(Plan.FLAGS[i][2])
		_flag(c + q.limit_length(r - 4), i, 9)
	draw_primitive(PackedVector2Array([c + Vector2(0, -8), c + Vector2(5.5, 6), c + Vector2(-5.5, 6)]), PackedColorArray([INK, INK, INK]), PackedVector2Array())
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.25), 1.5, true)

func _controls(mine: Color) -> void:
	var s := _stick_at if _stick >= 0 else Vector2(150, size.y - 150)
	draw_circle(s, 72, Color(0.05, 0.07, 0.09, 0.3))
	draw_arc(s, 72, 0, TAU, 40, Color(1, 1, 1, 0.28), 2, true)
	draw_circle(s + _stick_v * 52, 28, Color(1, 1, 1, 0.42))
	for b in _btn:
		var q: Array = _btn[b]
		var on: bool = _held.values().has(b) or (b == "aim" and game.player.aiming)
		draw_circle(q[0], q[1], Color(mine, 0.55) if on else Color(0.05, 0.07, 0.09, 0.45))
		draw_arc(q[0], q[1], 0, TAU, 36, Color(1, 1, 1, 0.4), 2, true)
		var label: String = {"fire": "FIRE", "fire2": "FIRE", "jump": "JUMP", "aim": "AIM", "swap": ["ROCKET", "RIFLE"][game.player.weapon], "reload": "LOAD"}[b]
		txt(F6, q[0] + Vector2(0, 5), label, 17 if q[1] > 44 else 13, INK, HORIZONTAL_ALIGNMENT_CENTER)
	draw_arc(_btn.jump[0], _btn.jump[1] - 5, -PI * 0.5, -PI * 0.5 + TAU * game.player.fuel, 30, mine, 3, true)

func _front() -> void:
	var c := size * 0.5
	draw_rect(Rect2(0, size.y * 0.24, size.x, size.y * 0.62), Color(0.02, 0.03, 0.04, 0.62))
	if game.over >= 0:
		txt(F8, Vector2(c.x, size.y * 0.42), "%s WINS" % ["BLUE", "RED"][game.over], 72, game.colors[game.over][1], HORIZONTAL_ALIGNMENT_CENTER)
		txt(F6, Vector2(c.x, size.y * 0.5), "%d kills, %d deaths" % [game.score.kills, game.score.deaths], 24, INK, HORIZONTAL_ALIGNMENT_CENTER)
		txt(F6, Vector2(c.x, size.y * 0.66), "Tap to play again", 22, DIM, HORIZONTAL_ALIGNMENT_CENTER)
		return
	txt(F8, Vector2(c.x, size.y * 0.4), "FUTURE WARFRONT", 72, INK, HORIZONTAL_ALIGNMENT_CENTER)
	txt(F6, Vector2(c.x, size.y * 0.47), "Hold the flags. Run the other side out of tickets.", 22, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	txt(F6, Vector2(c.x, size.y * 0.565), "Pick your side", 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	for t in 2:
		var r := _card(t)
		draw_rect(r, game.colors[t][0])
		draw_rect(Rect2(r.position, Vector2(r.size.x, 7)), game.colors[t][1])
		txt(F8, r.get_center() + Vector2(0, 16), ["BLUE", "RED"][t], 40, INK, HORIZONTAL_ALIGNMENT_CENTER)
	txt(F6, Vector2(c.x, size.y * 0.82), "Hold JUMP in the air to hover, then glide" if touch else "WASD, mouse, Shift to run, 1 and 2 to switch. Hold Space in the air to hover, then glide", 17, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	txt(F6, Vector2(size.x - 16, size.y - 14), game.VERSION, 14, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
