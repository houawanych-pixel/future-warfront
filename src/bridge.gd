extends Node
# Tells the page around the game what is going on (Aurora reads it), does what she asks, and keeps the frame
# rate up on slower phones by drawing the 3D picture smaller, which gives it a slightly pixelated look.
var game: Node
var _t := 0.0
var _f := 0.0
var _good := 0.0
var scale := 0.8 if OS.has_feature("web") else 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = scale

	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.search", true)).contains("demo"):
		var d: Node = load("res://src/demo.gd").new()
		d.game = game
		add_child(d)

func _process(dt: float) -> void:
	if not OS.has_feature("web"): return
	_t -= dt
	if _t > 0.0: return
	_t = 0.4
	_tune(0.4)
	_watch(0.4)
	JavaScriptBridge.eval("window.WARFRONT=" + JSON.stringify(look()), true)
	var ask = JavaScriptBridge.eval("(()=>{const q=window.WARFRONT_DO&&window.WARFRONT_DO.shift();return q||''})()", true)
	if ask == "pause" and game.live: get_tree().paused = true
	elif ask == "resume": get_tree().paused = false

# If the city ever stops being drawn (it happened once on a phone), take the world out of the picture and put it back.
var _blank := 0.0
var fixes := 0
var note := ""
func _watch(dt: float) -> void:
	var n := RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
	_seen = n
	_blank = _blank + dt if n < 6 and game.live and not get_tree().paused else 0.0
	if _blank < 1.0: return
	_blank = -4.0
	fixes += 1
	var c: Camera3D = get_viewport().get_camera_3d()
	note = "picture restarted %d (saw %d, cam %s, scale %.2f, ride %s)" % [fixes, n, c.global_position.snapped(Vector3.ONE) if c != null else "none", scale, game.player.ride.kind if game.player.ride != null else "no"]
	push_warning(note)
	game.world.visible = false
	game.fx.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	game.world.visible = true
	game.fx.visible = true
var _seen := 0

func _tune(dt: float) -> void:
	if not game.live or get_tree().paused: return
	var fps := Engine.get_frames_per_second()
	if fps < 34: _f += dt; _good = 0.0
	elif fps > 55: _good += dt; _f = 0.0
	else: _f = 0.0; _good = 0.0
	var want := scale
	if _f > 1.6: want = maxf(0.45, scale - 0.1); _f = 0.0
	if _good > 12.0: want = minf(0.9, scale + 0.05); _good = 0.0
	if want != scale:
		scale = want
		get_viewport().scaling_3d_scale = scale
	# the first luxuries to go. The light and the glow stay switched on, only smaller: switching them off mid-battle
	# makes the phone rebuild every surface at once
	if scale <= 0.7 and fps < 32: game.day.sun.directional_shadow_max_distance = 45.0
	if scale <= 0.5 and fps < 28: game.day.sun.directional_shadow_max_distance = 12.0

func look() -> Dictionary:
	var p: Player = game.player
	var o := {"screen": "over" if game.over >= 0 else ("battle" if game.live else "menu"), "fps": Engine.get_frames_per_second(), "scale": scale, "paused": get_tree().paused, "version": game.VERSION, "objects": _seen, "trouble": note}
	if o.screen == "menu": return o
	o.merge({"team": (game.names[p.team] as String).capitalize(), "tickets": game.tickets, "hour": game.day.clock(), "night": game.day.night > 0.5, "kills": game.score.kills, "deaths": game.score.deaths,
		"up": p.up, "health": int(p.hp), "weapon": (Player.W[p.weapon].name as String).to_lower(), "ammo": p.ammo[p.weapon], "spare": p.spare[p.weapon], "height": int(p.global_position.y), "yaw": snappedf(rad_to_deg(p.rotation.y), 0.1), "x": snappedf(p.global_position.x, 0.1), "z": snappedf(p.global_position.z, 0.1), "auto": p.auto, "mode": game.mode, "round": "" if game.rounds == null else "%d to %d, %s" % [game.rounds.wins[0], game.rounds.wins[1], game.rounds.head()], "names": game.names, "riding": "" if p.ride == null else (p.ride.K.name as String).to_lower(), "machine": 0 if p.ride == null else int(100.0 * p.ride.hp / p.ride.K.hp), "hooked": p.hook.used, "use": game.use.say.call() if game.use != null and is_instance_valid(game.use.who) else "",
		"down": game.city.structures.filter(func(s): return s.dead).size(), "won": game.over == p.team})
	o.flags = range(5).map(func(i): return {"n": Plan.FLAGS[i][0] + " " + (Plan.FLAGS[i][1] as String).capitalize(), "who": "nobody" if game.owner_of[i] < 0 else (game.names[game.owner_of[i]] as String).capitalize(), "m": int(p.global_position.distance_to(Plan.FLAGS[i][2]))})
	return o
