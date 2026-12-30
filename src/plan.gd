class_name Plan
extends RefCounted
# The whole battlefield in numbers. Metres. North (-z) is blue, south (+z) is red. The layout is the same
# for both sides when you turn it half way round, so neither team has the better start.
const S := 3.0                       # the building kit is drawn at a third of real size
static var HALF := Vector2(150, 236)      # the fighting area
const CITY_X := [[-124.0, 6.0], [-62.0, 6.0], [0.0, 9.0], [62.0, 6.0], [124.0, 6.0]]
const CITY_Z := [[-190.0, 6.0], [-125.0, 6.0], [-62.0, 6.0], [0.0, 8.0], [62.0, 6.0], [125.0, 6.0], [190.0, 6.0]]
const CITY_FLAGS := [
	["A", "TRANSIT", Vector3(-93, 0, -93)], ["B", "GARDENS", Vector3(93, 0, -31)], ["C", "PLAZA", Vector3(0, 0, 0)],
	["D", "MARKET", Vector3(-93, 0, 31)], ["E", "POWER YARD", Vector3(93, 0, 93)]]
static var HQ := [Vector3(0, 0, -216), Vector3(0, 0, 216)]   # 0 blue, 1 red
static var ROAD_X: Array = CITY_X
static var ROAD_Z: Array = CITY_Z
static var FLAGS := CITY_FLAGS.duplicate()
# --- which map is up. Picking another one in the menu starts the game over with it.
static var level := "city"
static var last := []                # the game and maps picked last time
static var go := []                  # [mode, side]: start straight away once the new map is ready
const LEVELS := {"conquest": [["city", "NEW CITY"], ["mesa", "RED MESA"]], "bomb": [["carriers", "THE CARRIERS"], ["foundry", "FOUNDRY"], ["city", "CITY STREETS"]], "hostage": [["carriers", "THE CARRIERS"], ["lab", "RESEARCH LAB"], ["city", "CITY STREETS"]]}
const MESA_FLAGS := [
	["A", "RELAY", Vector3(-88, 0, -104)], ["B", "WELLS", Vector3(92, 0, -52)], ["C", "CROSSROADS", Vector3(0, 0, 0)],
	["D", "OUTPOST", Vector3(-92, 0, 52)], ["E", "DEPOT", Vector3(88, 0, 104)]]
static func staged() -> bool: return Stage.PLANS.has(level)
static func set_level(l: String) -> void:
	level = l
	ROAD_X = CITY_X; ROAD_Z = CITY_Z
	if staged():
		Stage.read(l)
		HALF = Vector2(Stage.H, Stage.W) * Stage.C * 0.5
		Rounds.SITES = [Stage.mid(Stage.find("A")), Stage.mid(Stage.find("B"))] if l == "foundry" else [Vector3.ZERO, Vector3.ZERO]
		Rounds.HELD = Stage.find("H")
		Rounds.SAFE = Stage.mid(Stage.find("S"))
		Rounds.STARTS = [Stage.find("1"), Stage.find("2")]
		HQ = [Stage.mid(Rounds.STARTS[0]), Stage.mid(Rounds.STARTS[1])]
	elif l == "carriers":
		HALF = Vector2(110, 172)
		HQ = [Vector3(0, 11, -140), Vector3(0, 11, 140)]
		ROAD_X = [[-70.0, 10.0], [0.0, 10.0], [70.0, 10.0], [900.0, 1.0], [901.0, 1.0]]
		ROAD_Z = [[-62.0, 6.0], [0.0, 8.0], [62.0, 6.0], [900.0, 1.0], [901.0, 1.0], [902.0, 1.0], [903.0, 1.0]]
		Carriers.plan()
	else:
		HALF = Vector2(150, 236)
		HQ = [Vector3(0, 0, -216), Vector3(0, 0, 216)]
		FLAGS = (CITY_FLAGS if l == "city" else MESA_FLAGS).duplicate()
		Rounds.SITES = [Vector3(-93, 0, -93), Vector3(93, 0, -31)]
		Rounds.HELD = [Vector3(-93, 0, 31)]
		Rounds.SAFE = Vector3(-93, 0, -93)
		Rounds.STARTS = []

const DECK_Y := 10.0                 # top of the skyway over the plaza
const LAMP_GAP := 26.0
# [kind, structure health, does it topple like a tower]
const KIND := {
	"office": [1300.0, false], "neo_a": [1500.0, true], "neo_b": [1300.0, true], "neo_c": [1400.0, true], "neo_d": [1100.0, false], "neo_e": [1300.0, true],
	"neo_f": [1400.0, true], "neo_hub": [850.0, false], "neo_deck": [800.0, false], "neo_dome": [900.0, true], "neo_pad": [700.0, false]}

# half the map by hand: [kind, x, z, degrees]. The other half is this one turned round.
const NORTH := [
	# row by the blue base
	["neo_b", -106, -170, 0], ["neo_d", -81, -171, 0], ["neo_f", -106, -143, 90], ["neo_hub", -80, -144, 0],
	["neo_a", -44, -171, 90], ["neo_e", -21, -170, 0], ["neo_deck", -43, -142, 0], ["neo_c", -20, -143, 0],
	["neo_c", 21, -171, 0], ["neo_b", 45, -170, 180], ["neo_f", 22, -143, 0], ["neo_deck", 45, -143, 90],
	["neo_dome", 81, -171, 0], ["neo_e", 106, -170, 90], ["neo_hub", 82, -143, 40], ["neo_a", 106, -143, 0],
	# flag A block (transit) and the middle of the north
	["neo_deck", -106, -111, 0], ["office", -80, -111, 0], ["neo_hub", -106, -75, 0], ["neo_f", -78, -76, 0],
	["neo_f", -44, -109, 0], ["neo_b", -21, -109, 0], ["neo_e", -44, -78, 180], ["office", -22, -78, 90],
	["neo_a", 21, -109, 90], ["neo_c", 45, -109, 0], ["neo_d", 22, -78, 0], ["neo_b", 45, -78, 90],
	["neo_e", 80, -109, 0], ["neo_c", 106, -110, 0], ["neo_a", 81, -78, 0], ["neo_d", 106, -78, 0],
	# just north of the plaza, and flag B block (gardens)
	["neo_deck", -106, -47, 0], ["neo_c", -81, -46, 0], ["neo_b", -106, -21, 90], ["neo_hub", -80, -22, 0],
	["office", -44, -46, 0], ["neo_f", -23, -46, 90], ["neo_dome", -45, -22, 0],
	["office", 23, -46, 0], ["neo_hub", 45, -46, 40], ["neo_pad", 45, -21, 0],
	["neo_dome", 107, -47, 0], ["office", 79, -51, 0], ["neo_dome", 107, -18, 0],
]

static func buildings() -> Array:
	var out: Array = NORTH.duplicate()
	for b in NORTH:
		out.append([b[0], -b[1], -b[2], b[3] + 180])
	return out

static func on_road(p: Vector2, extra := 0.0) -> bool:
	if level != "city": return false
	for r in ROAD_X:
		if absf(p.x - r[0]) < r[1] + extra: return true
	for r in ROAD_Z:
		if absf(p.y - r[0]) < r[1] + extra: return true
	return false
