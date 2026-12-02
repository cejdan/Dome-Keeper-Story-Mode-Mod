extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 457: the toxin's green screen edges ramp up more strongly, everywhere.
# Shots at a row of bar levels down in the mine, then at the dome's console in
# a wave (with gas in the dome); the vignette's amount at each is logged. The
# keeper's small bar draws over the dome's haze and glass, so it shows in the
# dome too.

const GasData = preload("res://mods-unpacked/flantor-StoryMode/data/gas.gd")
const Mp = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t234_mp_e2e_host.gd")
static var _Mp = Mp  # calls go through this: lazy_preload makes const-preload calls slow
const TIMEOUT := 300
const LEVELS := [0.15, 0.25, 0.35, 0.5, 0.7, 0.9]


func boot() -> Dictionary:
	return {"seed": 12345}


func _levels(h, field, fx, k, where: String) -> Dictionary:
	var seen := {}
	for sh in LEVELS:
		field.set_toxin_of(k, sh * GasData.TOXIN_MAX)
		await h.wait(1.5)
		seen[sh] = snappedf(fx.vignette, 0.01)
		await h.shot("%s_%02d" % [where, int(round(sh * 100.0))])
	return seen


func run(h) -> void:
	h.disable_waves()
	await h.until(func(): return Level.map.get_node_or_null("StoryGasField") != null, 10.0)
	var field = Level.map.get_node("StoryGasField")
	var fx = field.get_node("ToxinFx")
	var lava = Level.map.get_node("StoryLavaField")
	Level.map.get_tree().process_frame.connect(func(): lava.heat = 0.0)
	var k = h.keeper()
	var dome = Level.getDome("team1")
	var home: Vector2 = k.global_position
	field.freeze_toxin = true
	await h.wait(1.0)

	# ---- 1. down in the mine
	await h.dig_room(Vector2i(-6, 8), Vector2i(6, 11))
	await h.teleport_tile(Vector2i(0, 11))
	await h.frames(5)
	h.snap_camera()
	await h.wait(1.0)
	var mine: Dictionary = await _levels(h, field, fx, k, "mine")
	h.note("vignette by bar share, in the mine", mine)
	h.check("the edges start at 15% and grow at every step", mine[0.15] < mine[0.25] and mine[0.25] < mine[0.35] and mine[0.35] < mine[0.5] and mine[0.5] < mine[0.7] and mine[0.7] < mine[0.9], mine)
	field.set_toxin_of(k, 0.0)
	await h.wait(2.0)

	# ---- 2. at the console in a wave, gas in the dome
	k.teleport(home)
	await h.frames(5)
	h.snap_camera()
	field.dome.amount = 3 * GasData.DOME_POCKET_MASS
	var inside: bool = await _Mp.enter_station(h, dome.stations[0], k)
	h.check("the keeper takes the console", inside)
	Data.apply("team1.dome.maxHealth", 1000000)
	Data.apply("team1.dome.health", 1000000)
	h.enable_waves()
	GameWorld.runStarted = true
	Data.apply("team1.monsters.wavecooldown", 2)
	var came: bool = await h.until(func(): return Data.ofOr("team1.monsters.wavepresent", false) and _Mp.monsters(h).size() > 0, 90.0)
	h.check("a wave comes", came)
	await h.wait(2.0)
	var console: Dictionary = await _levels(h, field, fx, k, "console")
	h.note("vignette by bar share, at the console", console)
	h.check("still at the console", k.isInsideStation)
