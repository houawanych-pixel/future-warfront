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
var _at := {}                  # where each finger was last. The web engine mixes these up when two fingers move, so we keep our own
var _held := {}
var _btn := {}
var _run := false
var _home := Vector2(168, 552)
var big := false              # the full map is open
var pick := false             # the weapon cards are open
var _pics := {}
var mark = null               # a place you marked on it

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _layout() -> void:
	# right thumb: one big trigger in the corner, everything else on a single arc round it
	var f := Vector2(size.x - 128, size.y - 128)
	_btn = {"fire": [f, 70.0]}
	var ring := ["jump", "aim", "swap", "reload", "auto"]
	for i in ring.size():
		var a := deg_to_rad(172.0 + i * 31.0)
		_btn[ring[i]] = [f + Vector2(cos(a), sin(a)) * 172.0, 45.0]
	_home = Vector2(168, size.y - 168)
	_btn["hook"] = [f + Vector2(cos(deg_to_rad(219)), sin(deg_to_rad(219))) * 288.0, 45.0]
	if game.tight: _btn.erase("hook")
	if game.player.ride != null:
		for b in ["hook", "reload"]: _btn.erase(b)
		if game.player.ride.K.has("c"): _btn["third"] = [f + Vector2(cos(deg_to_rad(219)), sin(deg_to_rad(219))) * 288.0, 45.0]
		if not game.player.ride.K.has("b"): _btn.erase("swap")
		if not game.player.ride.kind in ["board", "mech", "jet"]: _btn.erase("jump")
	if game.use != null: _btn["use"] = [Vector2(size.x * 0.5 + 190, size.y * 0.5 + 96), 54.0]
	for i in 3: _btn[["light", "night", "laser"][i]] = [Vector2(48, 282 + i * 70), 30.0]
	_btn["fire2"] = [_home + Vector2(0, -164), 45.0]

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
			_lift(e.index)
	elif e is InputEventScreenDrag:
		var moved: Vector2 = e.position - _at.get(e.index, e.position)
		_at[e.index] = e.position
		if e.index == _stick:
			_stick_v = ((e.position - _stick_at) / 84.0).limit_length(1.0)
		elif e.index == _look or _held.has(e.index):
			game.player.look(moved * 0.0052)
	elif e is InputEventMouseButton and e.pressed and not touch:
		if not game.live: _menu(e.position)
		elif big: _big_tap(e.position)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e.button_index == MOUSE_BUTTON_RIGHT: game.player.aiming = not game.player.aiming
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		game.player.look(e.relative * 0.0024)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
				if game.player.ride == null: game.player.swap(e.physical_keycode - KEY_1)
				elif e.physical_keycode == KEY_2: game.player.ride.second()
				elif e.physical_keycode == KEY_3: game.player.ride.third()
			KEY_V: if game.player.ride != null: game.player.ride.third()
			KEY_B: if game.player.ride == null: game.player.swap(5 if game.player.weapon != 5 else game.player.last_weapon)
			KEY_X: if game.player.ride == null: game.player.swap(game.player.last_weapon)
			KEY_E: game.do_use()
			KEY_Q: if not game.tight: game.player.hook.fire()
			KEY_R: _reload()
			KEY_L: game.player.tools.toggle("light")
			KEY_N: game.player.tools.toggle("night")
			KEY_G: game.player.tools.toggle("laser")
			KEY_M: _open(not big)
			KEY_F: game.player.auto = not game.player.auto
			KEY_T: game.day.hour += 3.0

func _lift(i: int) -> void:
	if i == _stick: _stick = -1; _stick_v = Vector2.ZERO
	if i == _look: _look = -1
	_held.erase(i)
	_at.erase(i)

func _press(i: int, at: Vector2) -> void:
	_lift(i)
	_at[i] = at
	if not game.live:
		_menu(at)
		return
	if big:
		_big_tap(at)
		return
	if at.x < 214.0 and at.y < 226.0:
		_open(true)
		return
	if game.player.ride == null and game.player.up:
		if pick:
			for j in Player.W.size():
				if _slot(j).has_point(at):
					game.player.swap(j)
					game.fx.sound("GMS_SFX_ui_select", game.player.global_position, -6.0)
			pick = false
			return
		if _tab().has_point(at):
			pick = true
			return
	for b in _btn:
		if at.distance_to(_btn[b][0]) < _btn[b][1] * 1.08:
			_held[i] = b
			match b:
				"swap":
					if game.player.ride != null: game.player.ride.second()
					else: game.player.swap(game.player.last_weapon)
				"aim": game.player.aiming = not game.player.aiming
				"reload": _reload()
				"light", "night", "laser": game.player.tools.toggle(b)
				"hook": game.player.hook.fire()
				"third": game.player.ride.third()
				"use": game.do_use()
				"auto": game.player.auto = not game.player.auto
			return
	# the newest thumb on each side wins, so a lost lift can never lock a side
	if at.x < size.x * 0.42:
		_stick = i; _stick_at = at; _stick_v = Vector2.ZERO
	else: _look = i

# weapon cards, all six in a row, and the tab above the ammo that opens them
func _tab() -> Rect2: return Rect2(size.x * 0.5 + 44, size.y - 86, 220, 82)
func _slot(i: int) -> Rect2:
	var w := minf(190.0, (size.x - 60.0) / 6.0)
	return Rect2(size.x * 0.5 + (i - 3) * w + 4, size.y * 0.5 - 70, w - 8, 140)

func _cards(mine: Color) -> void:
	draw_rect(Rect2(0, size.y * 0.5 - 112, size.x, 206), Color(0.02, 0.03, 0.04, 0.72))
	txt(F8, Vector2(size.x * 0.5, size.y * 0.5 - 82), "PICK A WEAPON", 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	for i in Player.W.size():
		var r := _slot(i)
		var q: Dictionary = Player.W[i]
		var on: bool = i == game.player.weapon
		draw_rect(r, Color(mine, 0.34) if on else Color(1, 1, 1, 0.08))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), mine if on else Color(1, 1, 1, 0.25))
		if not _pics.has(i):
			var f := "res://assets/ui/w%d.webp" % i
			_pics[i] = load(f) if ResourceLoader.exists(f) else null
		if _pics[i] != null: draw_texture_rect(_pics[i], Rect2(r.position + Vector2(r.size.x * 0.5 - 82, 16), Vector2(164, 82)), false)
		txt(F8, r.position + Vector2(10, 26), str(i + 1), 18, DIM)
		txt(F6, Vector2(r.get_center().x, r.end.y - 28), q.name, 16, INK, HORIZONTAL_ALIGNMENT_CENTER)
		if i != 5: txt(F6, Vector2(r.get_center().x, r.end.y - 9), "%d / %d" % [game.player.ammo[i], game.player.spare[i]], 14, DIM, HORIZONTAL_ALIGNMENT_CENTER)

# the crosshair: a floating reticle that opens as you move, closes when you aim, and shows ammo, reload and lock
var _lock := 0.0
func _cross(c: Vector2, p: Player, g: float, ink: Color, mine: Color) -> void:
	_lock = move_toward(_lock, 1.0 if p.on_target else 0.0, 0.14)
	var glow := Color(1.0, 0.28, 0.18) if p.on_target else mine.lerp(INK, 0.25)
	var soft := Color(glow, 0.22)
	if p.aiming and p.ride == null:            # the holographic sight's own reticle: ring, dot, drop marks
		var r := 34.0 - 8.0 * _lock
		draw_arc(c, r, 0, TAU, 48, Color(glow, 0.2), 7, true)
		draw_arc(c, r, 0, TAU, 48, glow, 1.8, true)
		for d in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]: draw_line(c + d * r, c + d * (r + 9), glow, 2.2, true)
		for i in 3: draw_line(c + Vector2(-5 + i, 11 + i * 7), c + Vector2(5 - i, 11 + i * 7), Color(glow, 0.8), 1.4, true)
		draw_circle(c, 5.0, soft); draw_circle(c, 2.2, glow)
		return
	var r := 15.0 + g * 0.9 - 6.0 * _lock
	var spin = game.now * 0.5 + _lock * 0.8
	for i in 3:                                # three broken arcs turning slowly
		var a: float = spin + i * TAU / 3.0
		draw_arc(c, r, a, a + 1.25, 14, soft, 6, true)
		draw_arc(c, r, a, a + 1.25, 14, glow, 1.8, true)
	var k := r + 9.0 - 5.0 * _lock
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:      # corner brackets close in on a target
		var e: Vector2 = c + q * k * 0.86
		draw_polyline(PackedVector2Array([e - Vector2(q.x * 7, 0), e, e - Vector2(0, q.y * 7)]), glow, 2.0 if p.on_target else 1.4, true)
	draw_circle(c, 5.0, soft); draw_circle(c, 1.9, ink)
	if p.ride == null and p.weapon != 5:       # what's left in the gun, on the right; it fills again as you reload
		var full: float = Player.W[p.weapon].clip
		var part: float = p.ammo[p.weapon] / full if p.reload <= 0.0 else 1.0 - p.reload / Player.W[p.weapon].load
		draw_arc(c, r + 22.0, -0.55, 0.55, 18, Color(1, 1, 1, 0.16), 3, true)
		if part > 0.02: draw_arc(c, r + 22.0, 0.55 - 1.1 * part, 0.55, 18, Color(1.0, 0.85, 0.25) if p.reload > 0.0 or part < 0.25 else INK, 3, true)

func _goggles(c: Vector2) -> void:         # night vision: dark rim, fine lines, a little grain
	for i in 7: draw_arc(c, size.x * 0.56 + i * 34.0, 0, TAU, 56, Color(0, 0.03, 0.01, 0.16 + i * 0.12), 36.0)
	for i in range(0, int(size.y), 6): draw_line(Vector2(0, i), Vector2(size.x, i), Color(0, 0.05, 0.02, 0.1), 1.5)
	for i in 60: draw_rect(Rect2(Vector2(randf() * size.x, randf() * size.y), Vector2(2.5, 2.5)), Color(0.7, 1.0, 0.75, randf() * 0.22))

# looking through glass: everything outside the lens is black
func _scope(c: Vector2, p: Player) -> void:
	var r := size.y * 0.44
	var ink := Color(0.0, 0.0, 0.0, 1.0)
	if p.weapon == 1:
		draw_arc(c, r + size.x * 0.5, 0, TAU, 72, ink, size.x)
		draw_arc(c, r, 0, TAU, 72, Color(0, 0, 0, 0.7), 10, true)
		var red := Color(1.0, 0.25, 0.15) if p.on_target else Color(0.0, 0.0, 0.0, 0.9)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * 14, c + d * r, red, 1.6)
			draw_line(c + d * r * 0.55, c + d * r, red, 5.0)
		for i in range(1, 5): draw_line(c + Vector2(-7, i * r * 0.1), c + Vector2(7, i * r * 0.1), red, 1.6)
		draw_circle(c, 2.0, Color(1.0, 0.25, 0.15))
	else:
		var d := r * 0.62                 # two round lenses side by side
		var up := PackedVector2Array([Vector2(0, c.y), Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, c.y)])
		var dn := PackedVector2Array([Vector2(0, c.y), Vector2(0, size.y), Vector2(size.x, size.y), Vector2(size.x, c.y)])
		var meet := acos(d / r)
		for i in 25:
			var a := lerpf(0.0, PI - meet, i / 24.0)
			up.append(c + Vector2(d + cos(a) * r, -sin(a) * r)); dn.append(c + Vector2(d + cos(a) * r, sin(a) * r))
		for i in 25:
			var a := lerpf(meet, PI, i / 24.0)
			up.append(c + Vector2(-d + cos(a) * r, -sin(a) * r)); dn.append(c + Vector2(-d + cos(a) * r, sin(a) * r))
		draw_colored_polygon(up, ink); draw_colored_polygon(dn, ink)
		for i in range(-4, 5):
			if i != 0: draw_line(c + Vector2(i * 40, -5), c + Vector2(i * 40, 5), Color(1, 1, 1, 0.6), 1.5)
		draw_line(c + Vector2(-180, 0), c + Vector2(-12, 0), Color(1, 1, 1, 0.6), 1.5); draw_line(c + Vector2(12, 0), c + Vector2(180, 0), Color(1, 1, 1, 0.6), 1.5)
		var f := -p.cam.global_transform.basis.z
		var h := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.cam.global_position, p.cam.global_position + f * 700.0, 1))
		txt(F8, c + Vector2(0, r * 0.62), "%d m" % p.cam.global_position.distance_to(h.position) if not h.is_empty() else "no range", 24, INK, HORIZONTAL_ALIGNMENT_CENTER)
		txt(F6, c + Vector2(0, r * 0.74), "Point at enemies to mark them", 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)

func _reload() -> void:
	var p: Player = game.player
	if p.reload <= 0.0 and p.spare[p.weapon] > 0 and p.ammo[p.weapon] < Player.W[p.weapon].clip and p.ride == null: p.reload = Player.W[p.weapon].load

func _menu(at: Vector2) -> void:
	if game.over >= 0:
		get_tree().reload_current_scene()
		return
	for i in 3:
		if _mode_card(i).has_point(at):
			game.mode = MODES[i][0]
			game.fx.sound("GMS_SFX_ui_select", game.player.global_position, -4.0)
			return
	for i in Plan.LEVELS[game.mode].size():
		if _map_chip(i).grow(4).has_point(at):
			game.maps[game.mode] = i
			game.fx.sound("GMS_SFX_ui_select", game.player.global_position, -4.0)
			return
	for t in 2:
		for s in 2:
			for i in 8:
				if _swatch(t, s, i).grow(3).has_point(at):
					game.choose(t, s, i)
					game.fx.sound("GMS_SFX_ui_click", game.player.global_position, -4.0)
					return
	for t in 2:
		if _card(t).has_point(at):
			game.fx.sound("GMS_SFX_ui_confirm", game.player.global_position)
			game.start(t)
			if not touch: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _card(t: int) -> Rect2:
	var w := minf(300.0, size.x * 0.3)
	return Rect2(_mx() + (-w - 10 if t == 0 else 10.0), size.y * 0.55, w, 84)

const MODES := [["conquest", "CONQUEST", "Hold the flags, 20 against 20"], ["bomb", "BOMB", "Plant it or stop it, one life a round"], ["hostage", "HOSTAGE", "Get three people out, or keep them"]]
func _mode_card(i: int) -> Rect2:
	var w := minf(270.0, size.x * 0.27)
	return Rect2(_mx() + (i - 1.5) * (w + 10) + 5, size.y * 0.33, w, 74)
func _map_chip(i: int) -> Rect2:
	var n: int = Plan.LEVELS[game.mode].size()
	return Rect2(_mx() + (i - n * 0.5) * 206 + 5, size.y * 0.33 + 82, 196, 32)
var busy := false              # the other map is being built
func _swatch(t: int, s: int, i: int) -> Rect2:
	var c := _card(t)
	var w := c.size.x / 8.0
	return Rect2(c.position.x + i * w + 2, c.end.y + 26 + s * 58, w - 4, 32)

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
	if big:
		_big_map()
		return
	var glass: bool = p.glass()
	if p.tools.night: _goggles(c)
	if glass: _scope(c, p)
	p.gun.scale = Vector3.ONE * (0.001 if glass else 1.0)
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
		var ink := Color(1.0, 0.3, 0.2) if p.on_target else INK
		if not glass: _cross(c, p, g, ink, mine)
		if p.hit_mark > 0.0:
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(c + d * 8, c + d * 16, Color(1, 1, 1, p.hit_mark), 2.5)
		if p.ride != null:             # the machine's strength, its name and its big weapon
			var r: Vehicle = p.ride
			var w := Vector2(c.x - 170, size.y - 78)
			txt(F8, w + Vector2(0, -8), r.K.name, 22, INK)
			txt(F6, w + Vector2(160, -8), "%d km/h" % (absf(r.sp) * 3.6), 16, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
			draw_rect(Rect2(w, Vector2(160, 14)), PLATE)
			draw_rect(Rect2(w, Vector2(160 * clampf(r.hp / r.K.hp, 0, 1), 14)), mine if r.hp > r.K.hp * 0.35 else Color(1, 0.35, 0.2))
			if r.K.has("b"): txt(F8, Vector2(c.x + 60, size.y - 24), (r.K.b[0] as String).to_upper() + (" READY" if r.lit <= 0.0 else "  %.1f" % r.lit), 22, INK if r.lit <= 0.0 else DIM)
		var b := Vector2(c.x - 170, size.y - 34)
		draw_rect(Rect2(b, Vector2(160, 9)), PLATE)
		draw_rect(Rect2(b, Vector2(160 * p.hp / 100.0, 9)), INK if p.hp > 35 else Color(1, 0.35, 0.2))
		draw_rect(Rect2(b + Vector2(0, 14), Vector2(160, 4)), PLATE)
		draw_rect(Rect2(b + Vector2(0, 14), Vector2(160 * p.fuel, 4)), mine)
		txt(F6, b + Vector2(0, -6), "%d" % ceili(p.hp), 20, INK)
		if p.ride == null: txt(F8, Vector2(c.x + 60, size.y - 20), "RELOADING" if p.reload > 0 else ("%d" % p.ammo[p.weapon] if p.weapon != 5 else ""), 34 if p.reload <= 0 else 20, INK)
		if p.reload <= 0 and p.ride == null and p.weapon != 5: txt(F6, Vector2(c.x + 112, size.y - 20), "/ %d" % p.spare[p.weapon], 18, DIM)
		if p.ride == null: txt(F6, Vector2(c.x + 60, size.y - 58), Player.W[p.weapon].name + ("   CHANGE" if touch or game.opts.has("touch") else "   1 to 6"), 15, Color(1.0, 0.85, 0.25))
	else:
		txt(F8, c + Vector2(0, -10), "YOU'RE DOWN", 44, INK, HORIZONTAL_ALIGNMENT_CENTER)
		txt(F6, c + Vector2(0, 24), "Back in %d" % ceili(5.0 - p._down) if game.rounds == null else "You're back next round", 20, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for i in game.feed.size():
		var q: Array = game.feed[i]
		var a := clampf(6.0 - (game.now - q[2]), 0, 1)
		if a > 0: txt(F6, Vector2(size.x - 24, 96 + i * 24), q[0], 17, Color(q[1], a), HORIZONTAL_ALIGNMENT_RIGHT)
	if pick and p.ride == null and p.up: _cards(mine)
	if (touch or game.opts.has("touch")) and not pick: _controls(mine)
	elif game.use != null and not (touch or pick or game.opts.has("touch")): txt(F8, Vector2(c.x, c.y + 110), "E   " + game.use.say.call(), 24, INK, HORIZONTAL_ALIGNMENT_CENTER)

func p_gun() -> void: game.player.gun.visible = game.live and game.player.up and game.player.ride == null

func _round_top(c: Vector2) -> void:
	var r: Rounds = game.rounds
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		draw_rect(Rect2(c.x + s * 98 - 46, 14, 92, 46), Color(game.colors[i][0], 0.95))
		txt(F8, Vector2(c.x + s * 98, 50), str(r.wins[i]), 36, INK, HORIZONTAL_ALIGNMENT_CENTER)
		var n: int = game.units.filter(func(u): return u.up and u.team == i).size() + (1 if game.player.up and game.player.team == i else 0)
		for j in game.squad: draw_rect(Rect2(c.x + s * (152 + j * (104.0 / game.squad)) - 4, 24, 72.0 / game.squad, 24), Color(game.colors[i][1], 0.95 if j < n else 0.18))
	var t: float = r.bomb_t if r.planted else r.left
	txt(F8, Vector2(c.x, 48), "%d:%02d" % [int(maxf(t, 0) / 60.0), int(maxf(t, 0)) % 60], 30, Color(1.0, 0.35, 0.25) if r.planted else INK, HORIZONTAL_ALIGNMENT_CENTER)
	txt(F6, Vector2(c.x, 86), r.head(), 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if r.worker == game.player:
		draw_rect(Rect2(c.x - 130, size.y * 0.5 + 60, 260, 14), PLATE)
		draw_rect(Rect2(c.x - 130, size.y * 0.5 + 60, 260 * r.work / (5.0 if r.planted else 3.0), 14), Color(1.0, 0.85, 0.25))
		txt(F6, Vector2(c.x, size.y * 0.5 + 98), "Hold still", 18, INK, HORIZONTAL_ALIGNMENT_CENTER)

func _spots() -> Array:        # places that matter this round: [where, letter, color]
	var r: Rounds = game.rounds
	if r.kind == "bomb":
		if r.planted: return [[r.bomb_at, "!", Color(1.0, 0.3, 0.2)]]
		var o := [[Rounds.SITES[0], "A", Color(0.95, 0.8, 0.25)], [Rounds.SITES[1], "B", Color(0.95, 0.8, 0.25)]]
		if r.carrier == null and game.player.team == 1: o.append([r.bomb_at, "!", Color(1.0, 0.3, 0.2)])
		return o
	var q := [[Rounds.SAFE, "S", Color(0.3, 0.9, 0.45)]]
	for p in r.people: if p.up: q.append([p.global_position, "H", Color(0.95, 0.8, 0.25)])
	return q

func _dot(at: Vector2, q: Array, px: float) -> void:
	draw_circle(at, px, q[2])
	txt(F8, at + Vector2(0, px * 0.42), q[1], int(px * 1.2), Color(0.05, 0.06, 0.08), HORIZONTAL_ALIGNMENT_CENTER)

func _top(c: Vector2) -> void:
	if game.rounds != null:
		_round_top(c)
		return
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
	if game.rounds != null:
		for q in _spots():
			var w: Vector3 = q[0] + Vector3.UP * 2.6
			if cam.is_position_behind(w): continue
			var at := cam.unproject_position(w).clamp(Vector2(20, 100), size - Vector2(20, 110))
			_dot(at, q, 13)
			txt(F6, at + Vector2(0, 32), "%d m" % game.player.global_position.distance_to(q[0]), 13, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for i in (5 if game.rounds == null else 0):
		var p: Vector3 = Plan.FLAGS[i][2] + Vector3.UP * 13.0
		if cam.is_position_behind(p): continue
		var at := cam.unproject_position(p)
		if not Rect2(Vector2(0, 90), size - Vector2(0, 200)).has_point(at): continue
		_flag(at, i, 14)
		txt(F6, at + Vector2(0, 32), "%d m" % game.player.global_position.distance_to(Plan.FLAGS[i][2]), 13, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if mark != null:
		var mp: Vector3 = mark + Vector3.UP * 3.0
		if not cam.is_position_behind(mp):
			var at := cam.unproject_position(mp)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -11), at + Vector2(9, 0), at + Vector2(0, 11), at + Vector2(-9, 0)]), Color(1.0, 0.85, 0.25))
			txt(F6, at + Vector2(0, 30), "%d m" % game.player.global_position.distance_to(mark), 14, Color(1.0, 0.85, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
	for u in game.units:           # enemies someone marked with the binoculars
		if u.up and u.team != game.player.team and u.seen > game.now:
			var h: Vector3 = u.chest() + Vector3.UP * (u.K.h * 0.6 + 0.4)
			if cam.is_position_behind(h): continue
			var at := cam.unproject_position(h)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -12), at + Vector2(8, -12), at + Vector2(0, 0)]), Color(1.0, 0.3, 0.2))
	for u in game.units:           # names over your own side, close by
		if u.up and u.team == game.player.team:
			var h: Vector3 = u.global_position + Vector3.UP * (u._alt + u.K.h + 0.35)
			if game.eye_near(h, 45.0) and not cam.is_position_behind(h):
				var at := cam.unproject_position(h)
				if Rect2(Vector2.ZERO, size).has_point(at): draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -5), at + Vector2(5, -5), at + Vector2(0, 2)]), Color(game.colors[u.team][1], 0.9))

func _map(at: Vector2) -> void:
	var r := 82.0
	var k := r / (85.0 if not game.tight else 44.0)
	var r_in := r - 4.0
	var c := at + Vector2(r, r)
	var p: Player = game.player
	draw_circle(c, r, PLATE)
	var turn := Transform2D(p.rotation.y, Vector2.ZERO)
	var put := func(w: Vector3) -> Vector2: return turn * (Vector2(w.x - p.global_position.x, w.z - p.global_position.z) * k)
	if game.tight:
		for y in Stage.H: for x in Stage.W:
			if Stage.open(Stage.at(y, x)): continue
			var q: Vector2 = put.call(Stage.pos(y, x))
			if q.length() < r_in: draw_colored_polygon(PackedVector2Array([c + q + turn * Vector2(-2, -2) * k, c + q + turn * Vector2(2, -2) * k, c + q + turn * Vector2(2, 2) * k, c + q + turn * Vector2(-2, 2) * k]), Color(0.62, 0.68, 0.74, 0.42))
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
		if u.team != p.team and game.now - u.shot_at > 1.5 and u.seen < game.now: continue
		var q: Vector2 = put.call(u.global_position)
		if q.length() < r - 4: draw_circle(c + q, 2.8, game.colors[u.team][1])
	for v in game.vehicles:       # machines you can take
		if not v.up or v.driver != null or v.team < 0: continue
		var q: Vector2 = put.call(v.global_position)
		if q.length() < r - 6: draw_rect(Rect2(c + q - Vector2(3.5, 3.5), Vector2(7, 7)), Color(1.0, 0.85, 0.25))
	if game.rounds != null: for q in _spots(): _dot(c + (put.call(q[0]) as Vector2).limit_length(r - 4), q, 9)
	for i in (5 if game.rounds == null else 0):
		var q: Vector2 = put.call(Plan.FLAGS[i][2])
		_flag(c + q.limit_length(r - 4), i, 9)
	draw_primitive(PackedVector2Array([c + Vector2(0, -8), c + Vector2(5.5, 6), c + Vector2(-5.5, 6)]), PackedColorArray([INK, INK, INK]), PackedVector2Array())
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.45), 2.0, true)
	var tab := Rect2(c + Vector2(-46, r - 10), Vector2(92, 28))
	draw_rect(tab, Color(0.95, 0.8, 0.25))
	draw_string(F8, tab.position + Vector2(0, 21), "MAP" if touch else "MAP (M)", HORIZONTAL_ALIGNMENT_CENTER, 92, 18, Color(0.06, 0.07, 0.09))

func _controls(mine: Color) -> void:
	var s := _stick_at if _stick >= 0 else _home
	draw_circle(s, 88, Color(0.05, 0.07, 0.09, 0.3))
	draw_arc(s, 88, 0, TAU, 40, Color(1, 1, 1, 0.28), 2, true)
	draw_circle(s + _stick_v * 60, 34, Color(1, 1, 1, 0.42))
	for b in _btn:
		var q: Array = _btn[b]
		var on: bool = _held.values().has(b) or (b == "aim" and game.player.aiming) or (b == "auto" and game.player.auto) or (b in ["light", "night", "laser"] and game.player.tools.get(b))
		var big_one: bool = b == "fire"
		draw_circle(q[0], q[1], Color(mine, 0.5) if on else Color(0.05, 0.07, 0.09, 0.48))
		draw_arc(q[0], q[1], 0, TAU, 40, Color(1, 1, 1, 0.55 if big_one else 0.32), 3 if big_one else 2, true)
		_icon(b, q[0] + Vector2(0, 0 if big_one or b == "fire2" or q[1] < 40.0 else -7), 1.5 if big_one else 1.0)
		if not b in ["fire", "fire2", "light", "night", "laser"]:
			var label: String = {"jump": "JUMP" if game.player.ride == null else ("UP" if game.player.ride.kind == "board" else "THRUST"), "third": ("SWORD" if game.player.ride.K.c[0] == "sword" else ("ROCKETS" if game.player.ride._rack <= 0.0 else "%d" % ceili(game.player.ride._rack))) if game.player.ride != null and game.player.ride.K.has("c") else "", "aim": "AIM", "swap": (Player.W[game.player.last_weapon].name as String).split(" ")[0].left(8) if game.player.ride == null else (game.player.ride.K.get("b", [""])[0] as String).to_upper(), "reload": "RELOAD", "auto": "AUTO", "hook": "HOOK", "use": game.use.say.call() if game.use != null else ""}[b]
			txt(F6, q[0] + Vector2(0, 28), label, 13 if b != "use" else 14, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if _btn.has("jump"): draw_arc(_btn.jump[0], _btn.jump[1] - 4, -PI * 0.5, -PI * 0.5 + TAU * (game.player.fuel if game.player.ride == null else game.player.ride.fuel), 30, mine, 3, true)

func _icon(b: String, c: Vector2, k: float) -> void:
	match b:
		"fire", "fire2":               # three rounds
			for i in 3:
				var x := c + Vector2((i - 1) * 12, 0) * k
				draw_rect(Rect2(x + Vector2(-3.5, -4) * k, Vector2(7, 16) * k), INK)
				draw_colored_polygon(PackedVector2Array([x + Vector2(-3.5, -5) * k, x + Vector2(0, -14) * k, x + Vector2(3.5, -5) * k]), INK)
		"light":                      # a torch with its beam
			draw_rect(Rect2(c + Vector2(-15, -4), Vector2(12, 8)), INK)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -5), c + Vector2(2, -9), c + Vector2(2, 9), c + Vector2(-3, 5)]), INK)
			for y in [-8, 0, 8]: draw_line(c + Vector2(6, y * 0.7), c + Vector2(15, y * 1.3), INK, 2.0, true)
		"night":                      # goggles
			for s in [-1.0, 1.0]:
				draw_circle(c + Vector2(s * 8, 1), 7.5, INK)
				draw_circle(c + Vector2(s * 8, 1), 4.2, Color(0.1, 0.65, 0.25))
			draw_line(c + Vector2(-17, -4), c + Vector2(17, -4), INK, 3.0, true)
		"laser":                      # a beam ending in a dot
			draw_line(c + Vector2(-15, 9), c + Vector2(7, -5), Color(1.0, 0.35, 0.25), 2.5, true)
			draw_circle(c + Vector2(9, -6), 6.5, Color(1.0, 0.3, 0.2, 0.45)); draw_circle(c + Vector2(9, -6), 3.2, INK)
		"hook":                       # a claw on a line
			draw_line(c + Vector2(-13, 12), c + Vector2(3, -4), INK, 2.5, true)
			draw_arc(c + Vector2(5, -6), 9, -PI * 1.05, PI * 0.45, 18, INK, 3.5, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(3, 5), c + Vector2(12, 2), c + Vector2(9, 9)]), INK)
		"use":                        # an open door
			draw_polyline(PackedVector2Array([c + Vector2(-9, 13), c + Vector2(-9, -15), c + Vector2(9, -15), c + Vector2(9, 13)]), INK, 3.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -13), c + Vector2(3, -9), c + Vector2(3, 16), c + Vector2(-7, 13)]), INK)
		"jump":
			for y in [-8, 2]: draw_polyline(PackedVector2Array([c + Vector2(-12, y + 8), c + Vector2(0, y - 3), c + Vector2(12, y + 8)]), INK, 4.0, true)
		"third":
			if game.player.ride != null and game.player.ride.K.c[0] == "sword":      # a blade
				draw_colored_polygon(PackedVector2Array([c + Vector2(-5, 6), c + Vector2(12, -15), c + Vector2(15, -16), c + Vector2(14, -12), c + Vector2(-2, 9)]), INK)
				draw_line(c + Vector2(-10, 2), c + Vector2(1, 13), INK, 3.0, true)
				draw_line(c + Vector2(-5, 8), c + Vector2(-13, 16), INK, 4.0, true)
			else:                                                                    # a rack of rockets
				for y in [-9, 0, 9]:
					draw_rect(Rect2(c + Vector2(-13, y - 2.5), Vector2(18, 5)), INK)
					draw_colored_polygon(PackedVector2Array([c + Vector2(6, y - 3), c + Vector2(15, y), c + Vector2(6, y + 3)]), INK)
		"aim":
			draw_arc(c, 10, 0, TAU, 28, INK, 2.5, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: draw_line(c + d * 6, c + d * 16, INK, 2.5)
		"swap":
			if game.player.last_weapon == 3 or game.player.ride != null:    # you'd be picking the rocket
				draw_rect(Rect2(c + Vector2(-13, -4), Vector2(19, 8)), INK)
				draw_colored_polygon(PackedVector2Array([c + Vector2(7, -5), c + Vector2(17, 0), c + Vector2(7, 5)]), INK)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-13, -4), c + Vector2(-17, -10), c + Vector2(-7, -4)]), INK)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 4), c + Vector2(-17, 10), c + Vector2(-7, 4)]), INK)
			else:
				draw_rect(Rect2(c + Vector2(-16, -5), Vector2(20, 7)), INK)
				draw_rect(Rect2(c + Vector2(4, -4), Vector2(14, 3)), INK)
				draw_rect(Rect2(c + Vector2(-6, 2), Vector2(5, 9)), INK)
		"reload":
			draw_arc(c, 11, -PI * 0.35, PI * 1.3, 26, INK, 3, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(1, -16), c + Vector2(13, -9), c + Vector2(1, -3)]), INK)
		"auto":
			draw_circle(c, 4, Color(1.0, 0.3, 0.2) if game.player.auto else DIM)
			draw_arc(c, 12, 0, TAU, 28, INK if game.player.auto else DIM, 2.5, true)

# --- the full map: tap the small one. North is left, so the long battlefield fills a phone held sideways ------
func _open(on: bool) -> void:
	big = on
	_stick = -1; _stick_v = Vector2.ZERO; _look = -1; _held.clear()
	if not touch: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	game.fx.sound("GMS_SFX_ui_select", game.player.global_position, -6.0)

func _big_k() -> float: return minf((size.x - 60.0) / (Plan.HALF.y * 2.0), (size.y - 124.0) / (Plan.HALF.x * 2.0))
func _big_c() -> Vector2: return Vector2(size.x * 0.5, size.y * 0.5 + 30.0)
func _put(w: Vector3) -> Vector2: return _big_c() + Vector2(w.z, -w.x) * _big_k()

func _big_tap(at: Vector2) -> void:
	if at.distance_to(Vector2(size.x - 60, 150)) < 48.0:
		_open(false)
		return
	var q := (at - _big_c()) / _big_k()
	if absf(q.x) > Plan.HALF.y or absf(q.y) > Plan.HALF.x:
		_open(false)
		return
	var w := Vector3(-q.y, 0, q.x)
	for f in (Plan.FLAGS if game.rounds == null else []):
		if w.distance_to(f[2]) < 18.0: w = f[2]
	mark = null if mark != null and w.distance_to(mark) < 14.0 else w

func where() -> String:
	var p: Vector3 = game.player.global_position
	if Plan.level == "carriers":
		for t in 2: if absf(p.z - Carriers.ship(t).origin.z) < 24.0: return "You are %s the %s ship" % ["on" if p.y > 9.0 else "in", (game.names[t] as String).to_lower()]
		return "You are in the %s lane" % ["left", "middle", "right"][0 if p.x < -35.0 else (1 if p.x < 35.0 else 2)]
	if game.tight:
		if game.mode == "bomb": return "Foundry. %d m to site A, %d m to site B" % [p.distance_to(Rounds.SITES[0]), p.distance_to(Rounds.SITES[1])]
		return "Research lab. %d m to the way out" % p.distance_to(Rounds.SAFE)
	for t in 2:
		if absf(p.z - Plan.HQ[t].z) < 22.0 and absf(p.x) < 74.0: return "You are in the %s base" % (game.names[t] as String).to_lower()
	var best: Array = Plan.FLAGS[0]
	for f in Plan.FLAGS:
		if p.distance_to(f[2]) < p.distance_to(best[2]): best = f
	var d: Vector3 = (p - best[2]) * Vector3(1, 0, 1)
	var place := "%s %s" % [best[0], best[1]]
	if d.length() < 17.0: return "You are at flag " + place
	var names := ["east", "southeast", "south", "southwest", "west", "northwest", "north", "northeast"]
	return "You are %d m %s of flag %s" % [d.length(), names[posmod(roundi(atan2(d.z, d.x) / (PI / 4.0)), 8)], place]

func _big_map() -> void:
	var p: Player = game.player
	var k := _big_k()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.04, 0.9))
	var half := Vector2(Plan.HALF.y, Plan.HALF.x) * k
	draw_rect(Rect2(_big_c() - half, half * 2.0), Color(0.13, 0.155, 0.175))
	var road := Color(0.24, 0.27, 0.295)
	if game.tight:
		for r in Stage.H: for x in Stage.W:
			var ch := Stage.at(r, x)
			if ch == "#": continue
			var col := Color(0.3, 0.34, 0.37) if Stage.inside(r, x) else Color(0.42, 0.42, 0.4)
			draw_rect(Rect2(_put(Stage.pos(r, x)) - Vector2(2, 2) * k, Vector2(4, 4) * k).grow(0.5), col)
			if ch in ["o", "O", "c", "b", "p", "T", "t"]: draw_rect(Rect2(_put(Stage.pos(r, x)) - Vector2(1.1, 1.1) * k, Vector2(2.2, 2.2) * k), Color(0.2, 0.22, 0.24))
	for r in (Plan.ROAD_X if Plan.level in ["city", "carriers"] else []): draw_rect(Rect2(_put(Vector3(r[0] + r[1], 0, -Plan.HALF.y)), Vector2(half.x * 2.0, r[1] * 2.0 * k)), road)
	for r in (Plan.ROAD_Z if Plan.level in ["city", "carriers"] else []): draw_rect(Rect2(_put(Vector3(Plan.HALF.x, 0, r[0] - r[1])), Vector2(r[1] * 2.0 * k, half.y * 2.0)), road)
	if Plan.level == "city": draw_circle(_put(Vector3.ZERO), 27.0 * k, road)
	if Plan.level == "carriers":
		for t in 2:
			var o := PackedVector2Array()
			for p2 in Geo.P(Carriers.HULL): o.append(_put(Carriers.ship(t) * Vector3(p2.x, 0, p2.y)))
			draw_colored_polygon(o, Color(game.colors[t][0], 0.7))
			for l in Carriers.LANES: draw_rect(Rect2(_put(Carriers.ship(t) * Vector3(l, 0, 37.0)) - Vector2(17, 5.5) * k, Vector2(34, 11) * k), Color(game.colors[t][0], 0.45))
			txt(F6, _put(Carriers.ship(t) * Vector3(0, 0, -4)), "%s SHIP" % game.names[t], 15, game.colors[t][1], HORIZONTAL_ALIGNMENT_CENTER)
	for t in (2 if not game.tight and Plan.level != "carriers" else 0):
		var a := _put(Vector3(72, 0, -236 if t == 0 else 197))
		draw_rect(Rect2(a, Vector2(39, 144) * k), Color(game.colors[t][0], 0.45))
		txt(F6, a + Vector2(19.5 * k, -8), "%s BASE" % game.names[t], 15, game.colors[t][1], HORIZONTAL_ALIGNMENT_CENTER)
	if Plan.level == "mesa":
		for q in Mesa.ROCKS:
			for i in 2: draw_circle(_put(Vector3(q[1], 0, q[2]) * (1 - 2 * i)), {"mesa_1": 4.6, "mesa_2": 2.4, "mesa_3": 3.8}[q[0]] * q[4] * k, Color(0.5, 0.3, 0.2))
	for s in game.city.structures:
		if s.kind == "span" or s.kind.begins_with("shell"): continue
		var h := Vector2(s.size.x, s.size.z) * 0.5 * k
		var pts := PackedVector2Array()
		for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var w: Vector3 = s.transform * Vector3(e.x * s.size.x * 0.5, 0, e.y * s.size.z * 0.5)
			pts.append(_put(w))
		if s.dead:                     # rubble: a rough brown patch
			for i in 5: draw_circle(_put(s.global_position + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * s.size.x * 0.32), 3.2 * k, Color(0.42, 0.34, 0.27))
		else: draw_colored_polygon(pts, Color(0.62, 0.67, 0.71) if s.hp >= s.hp_max else Color(0.72, 0.55, 0.36))
	for s in game.city.structures:
		if s.kind == "span" and not s.dead: draw_rect(Rect2(_put(s.global_position + Vector3(10, 0, -5.9)), Vector2(11.8, 20) * k), Color(0.36, 0.72, 0.82, 0.75))
	for x in ([-120, 70] if Plan.level == "city" else []): draw_rect(Rect2(_put(Vector3(x + 50, 0, -5.9)), Vector2(11.8, 50) * k), Color(0.36, 0.72, 0.82, 0.45))
	for u in game.units:
		if u.up and (u.team == p.team or game.now - u.shot_at < 1.5 or u.seen > game.now): draw_circle(_put(u.global_position), 4.0, game.colors[u.team][1])
	if game.rounds != null: for q in _spots(): _dot(_put(q[0]), q, 16)
	for i in (5 if game.rounds == null else 0):
		var at := _put(Plan.FLAGS[i][2])
		draw_arc(at, 17.0 * k, 0, TAU, 36, Color(1, 1, 1, 0.35), 1.5, true)
		_flag(at, i, 18)
		txt(F6, at + Vector2(0, 38), Plan.FLAGS[i][1], 14, INK, HORIZONTAL_ALIGNMENT_CENTER)
	for v in game.vehicles:
		if v.up and v.driver == null and v.team >= 0:
			var at := _put(v.global_position)
			draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color(1.0, 0.85, 0.25))
	if mark != null:
		var at := _put(mark)
		draw_line(_put(p.global_position), at, Color(1.0, 0.85, 0.25, 0.5), 2.0, true)
		draw_arc(at, 24, 0, TAU, 32, Color(1.0, 0.85, 0.25), 3, true)
	var me := _put(p.global_position)
	var f := -p.global_transform.basis.z
	var d := Vector2(f.z, -f.x).normalized()
	var side := Vector2(-d.y, d.x)
	draw_circle(me, 20.0 + 4.0 * sin(game.now * 5.0), Color(1, 1, 1, 0.22))
	draw_primitive(PackedVector2Array([me + d * 17, me - d * 10 + side * 11, me - d * 10 - side * 11]), PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE]), PackedVector2Array())
	txt(F8, Vector2(30, 46), where(), 28, INK)
	txt(F6, Vector2(30, 72), "Tap the map to mark a place" if mark == null else "%d m to your mark" % p.global_position.distance_to(mark), 16, DIM)
	if not game.tight: txt(F6, Vector2(size.x - 130, 72), "Yellow squares: vehicles", 16, Color(1.0, 0.85, 0.25), HORIZONTAL_ALIGNMENT_RIGHT)
	var x := Vector2(size.x - 60, 150)
	draw_circle(x, 30, Color(1, 1, 1, 0.14))
	for e in [Vector2(1, 1), Vector2(1, -1)]: draw_line(x - e * 11, x + e * 11, INK, 4, true)

var ART: Texture2D = preload("res://assets/ui/menu.webp")
func _mx() -> float: return maxf(size.x * 0.36, 425.0)       # the middle of the menu; the art keeps the right side

func _front() -> void:
	var c := size * 0.5
	var k := maxf(size.x / ART.get_width(), size.y / ART.get_height())
	var whole := ART.get_size() * k
	draw_texture_rect(ART, Rect2((size - whole) * Vector2(1.0, 0.3), whole), false)
	var dark := Color(0.02, 0.03, 0.05, 0.84); var thin := Color(0.02, 0.03, 0.05, 0.0)
	draw_rect(Rect2(0, 0, size.x * 0.3, size.y), dark)
	draw_polygon(PackedVector2Array([Vector2(size.x * 0.3, 0), Vector2(size.x * 0.82, 0), Vector2(size.x * 0.82, size.y), Vector2(size.x * 0.3, size.y)]), PackedColorArray([dark, thin, thin, dark]))
	if game.over < 0: c.x = _mx()
	if game.over >= 0:
		txt(F8, Vector2(c.x, size.y * 0.42), "%s WINS" % game.names[game.over], 72, game.colors[game.over][1], HORIZONTAL_ALIGNMENT_CENTER)
		txt(F6, Vector2(c.x, size.y * 0.5), "%d kills, %d deaths" % [game.score.kills, game.score.deaths], 24, INK, HORIZONTAL_ALIGNMENT_CENTER)
		txt(F6, Vector2(c.x, size.y * 0.66), "Tap to play again", 22, DIM, HORIZONTAL_ALIGNMENT_CENTER)
		return
	txt(F8, Vector2(c.x, size.y * 0.23), "FUTURE WARFRONT", 72, INK, HORIZONTAL_ALIGNMENT_CENTER)
	txt(F6, Vector2(c.x, size.y * 0.3), "Pick the game", 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 3:
		var r := _mode_card(i)
		var on: bool = game.mode == MODES[i][0]
		draw_rect(r, Color(0.95, 0.8, 0.25) if on else Color(1, 1, 1, 0.12))
		var ink := Color(0.06, 0.07, 0.09) if on else INK
		draw_string(F8, r.position + Vector2(0, 34), MODES[i][1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, ink)
		draw_string(F6, r.position + Vector2(0, 59), MODES[i][2], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(ink, 0.8))
	for i in Plan.LEVELS[game.mode].size():
		var r := _map_chip(i)
		var on: bool = game.map_for(game.mode) == Plan.LEVELS[game.mode][i][0]
		draw_rect(r, Color(0.95, 0.8, 0.25, 0.9) if on else Color(1, 1, 1, 0.1))
		draw_string(F6, r.position + Vector2(0, 23), Plan.LEVELS[game.mode][i][1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(0.06, 0.07, 0.09) if on else INK)
	if busy:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, 0.86))
		txt(F8, size * 0.5, "BUILDING " + Plan.LEVELS[game.mode][clampi(game.maps.get(game.mode, 0), 0, Plan.LEVELS[game.mode].size() - 1)][1], 44, INK, HORIZONTAL_ALIGNMENT_CENTER)
		return
	txt(F6, Vector2(c.x, size.y * 0.53), {"conquest": "Pick your side to start", "bomb": "Left side guards, right side plants. Pick yours to start", "hostage": "Left side rescues, right side holds. Pick yours to start"}[game.mode], 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	for t in 2:
		var r := _card(t)
		draw_rect(r, game.colors[t][0])
		draw_rect(Rect2(r.position, Vector2(r.size.x, 7)), game.colors[t][1])
		txt(F8, r.get_center() + Vector2(0, 16), game.names[t], 40, INK if game.picks[t][0] != 6 else Color(0.08, 0.09, 0.1), HORIZONTAL_ALIGNMENT_CENTER)
		for s in 2:
			txt(F6, _swatch(t, s, 0).position + Vector2(0, -6), ["Main color", "Second color"][s], 14, DIM)
			for i in 8:
				var w := _swatch(t, s, i)
				draw_rect(w, game.PAINT[i][1 + s])
				if game.picks[t][s] == i: draw_rect(w.grow(2), INK, false, 3.0)
				if s == 0 and game.picks[1 - t][0] == i: draw_line(w.position, w.end, Color(0, 0, 0, 0.8), 3.0)
	txt(F6, Vector2(c.x, size.y * 0.955), "Hold JUMP in the air to hover, then glide" if touch else "WASD, mouse, Shift to run, 1 and 2 to switch. Hold Space in the air to hover, then glide", 17, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	txt(F6, Vector2(size.x - 16, size.y - 14), game.VERSION, 14, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
