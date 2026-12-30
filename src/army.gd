class_name Army
extends RefCounted
# The people of the war: Homelancer's soldiers for both sides, and its scientists and medics for the ones who need saving.
# `team.gdshader` turns the same armour to whichever colour a side picked in the menu.
const SHEETS := {"unity": preload("res://assets/army/unity.webp"), "orion": preload("res://assets/army/orion.webp"), "imperium": preload("res://assets/army/imperium.webp"), "savagers": preload("res://assets/army/savagers.webp")}
const LOOKS := [["unity_01_trooper", "orion_01_survey_trooper", "unity_01_trooper", "orion_01_survey_trooper", "orion_05_vanguard"],
	["imperium_01_trooper", "savagers_01_soldier", "imperium_01_trooper", "savagers_01_soldier", "savagers_05_brakk"]]
const FOLK := ["orion_07_scientist_a", "orion_08_scientist_b", "orion_10_medic_b", "imperium_07_scientist_a", "orion_09_medic_a", "unity_07_scientist_a", "imperium_08_scientist_b"]
static var _mats := {}

static func skin(tex: Texture2D, g: Node, t: int, wash := 0.5) -> ShaderMaterial:
	var id := "%s%d" % [tex.resource_path, t]
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/team.gdshader")
		m.set_shader_parameter("tex", tex)
		m.set_shader_parameter("wash", wash)
		m.set_shader_parameter("camo", 1.0 if tex.resource_path.contains("machines") else 0.0)
		m.set_shader_parameter("lift", 1.35 if tex.resource_path.contains("army") else 0.95)
		m.set_shader_parameter("deep", 1.55 if tex.resource_path.contains("army") else 0.95)
		_mats[id] = [m, t]
	_dye(_mats[id][0], g, t)
	return _mats[id][0]

static func _dye(m: ShaderMaterial, g: Node, t: int) -> void:
	m.set_shader_parameter("main", g.colors[t][0])
	m.set_shader_parameter("glow", g.colors[t][1])

static func dress(g: Node) -> void:      # the sides changed colour in the menu
	for q in _mats.values(): _dye(q[0], g, q[1])

static func soldier(b: BodyDriver, g: Node, t: int, i: int, h := 1.8) -> void:
	var n: String = LOOKS[t][i % LOOKS[t].size()]
	b.setup(load("res://assets/army/%s.scn" % n), h, preload("res://assets/slim/wpn_gunnar_rifle.scn"), 0.92)
	wear(b, skin(SHEETS[n.get_slice("_", 0)], g, t))

static func folk(b: BodyDriver, i: int, h := 1.76) -> void:
	var n: String = FOLK[i % FOLK.size()]
	var id := "folk" + n.get_slice("_", 0)
	if not _mats.has(id) :
		var m := StandardMaterial3D.new()
		m.albedo_texture = SHEETS[n.get_slice("_", 0)]
		m.roughness = 0.8
		m.rim_enabled = true; m.rim = 0.4
		_folk[id] = _folk.get(id, m)
	b.setup(load("res://assets/army/%s.scn" % n), h)
	wear(b, _folk[id])
static var _folk := {}

static func wear(b: BodyDriver, m: Material) -> void:
	for q in b.model.find_children("*", "MeshInstance3D", true, false): q.material_override = m
