extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 456: how much gas reaches the dome in a run, and what it does there.
# A model of a run's digging on a small map: the main shaft under the dome,
# two wide, down to the lava ocean's ceiling, with a branch tunnel each way
# every BRANCH_EVERY rows, dug top down a stretch at a time with the gas left
# to move between stretches (gas rock in the way bursts as a drill would burst
# it; metal is broken the Suit Blaster's way). Then the gas settles, and the
# dome's pockets are read: what a player who never vents would breathe in the
# dome by the time they reach the ocean. Reports the fill times of the toxin
# bar at that amount with the current numbers.
#
# -Extra "--seed=N" (default 12345), "--mapsize=regular-medium" (default small).

const GasData = preload("res://mods-unpacked/flantor-StoryMode/data/gas.gd")
static var _GasData = GasData  # calls go through this: lazy_preload makes const-preload calls slow
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const TIMEOUT := 600
const STRETCH_ROWS := 10
const BRANCH_EVERY := 8
const BRANCH_LEN := 12
const SETTLE_S := 6.0     # game seconds between stretches
const FINAL_S := 90.0     # game seconds for the rest to settle

var field


func boot() -> Dictionary:
	var b := {"mapsize": _Story.user_arg("mapsize", "regular-small")}
	if not _Story.has_user_arg("seed"):
		b["seed"] = 12345
	return b


func _fill_s(pockets: float) -> float:
	var r: float = _GasData.dome_toxin_rate(pockets)
	return GasData.TOXIN_MAX / r if r > 0.0 else -1.0


func run(h) -> void:
	h.disable_waves()
	await h.until(func(): return Level.map.get_node_or_null("StoryGasField") != null, 10.0)
	field = Level.map.get_node("StoryGasField")
	field.freeze_toxin = true
	var lava = Level.map.get_node("StoryLavaField")
	Level.map.get_tree().process_frame.connect(func(): lava.heat = 0.0)
	var ocean: Dictionary = Level.map.tileData.get_meta("story_ocean")
	var bottom: int = int(ocean["ceiling"]) - 2
	var col := -999
	for x in range(-3, 4):
		if col == -999 and field._is_sky(Vector2i(x, -1)) and field.under_dome(Vector2i(x, 0)) and field.under_dome(Vector2i(x + 1, 0)):
			col = x
	h.check("a column under the dome", col != -999, col)
	var start_total: float = field.total()
	var cavern_mass := 0.0
	for cav: Array in field.caverns:
		for c in cav:
			cavern_mass += field.mass.get(c, 0.0)
	h.note("map gas at the start", {"mapsize": _Story.user_arg("mapsize", "regular-small"), "seed": Level.levelSeed,
		"gas rock cells": field.rock.size(), "rock gas, pockets' worth": field.rock.size() * GasData.VOLUME_PER_ROCK_CELL / GasData.DOME_POCKET_MASS,
		"caverns": field.caverns.size(), "cavern gas, pockets' worth": cavern_mass / GasData.DOME_POCKET_MASS,
		"ocean ceiling": ocean["ceiling"], "shaft col": col})

	var branches: bool = _Story.user_arg("branches", "1") != "0"
	h.speed(4.0)
	var dug: Array = []
	var y0 := 0
	var timeline: Array = []
	while y0 <= bottom:
		var y1: int = mini(y0 + STRETCH_ROWS - 1, bottom)
		var cells: Array = []
		for y in range(y0, y1 + 1):
			cells.append(Vector2i(col, y))
			cells.append(Vector2i(col + 1, y))
			if branches and y > 2 and y % BRANCH_EVERY == 0:
				for i in range(1, BRANCH_LEN + 1):
					cells.append(Vector2i(col - i, y))
					cells.append(Vector2i(col + 1 + i, y))
		await h.reveal(cells)
		await h.clear_tiles(cells)
		await h.frames(3)
		for c: Vector2i in cells:
			if not Level.map.is_tile_empty(c):
				await h.dig_room(c, c)
		load("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd").carve_leftovers(cells)
		await h.frames(3)
		var standing := 0
		for c: Vector2i in cells:
			if not Level.map.is_tile_empty(c):
				standing += 1
		if standing > 0:
			h.note("rows %d-%d: cells still standing" % [y0, y1], standing)
		dug.append_array(cells)
		h.keeper().global_position = Level.map.getTilePos(Vector2(col, maxi(y1 - 1, 1)))
		await h.wait(SETTLE_S)
		timeline.append([y1, snappedf(field.dome.pockets(), 0.01), field.breaches])
		y0 = y1 + 1
	h.note("dome pockets as the shaft went down [row, pockets, breaches]", timeline)
	h.keeper().global_position = Level.map.getTilePos(Vector2(col, 2))
	await h.wait(FINAL_S)
	h.speed(1.0)
	var p: float = field.dome.pockets()
	var st: Dictionary = field.stats()
	h.note("result", {"dome pockets": snappedf(p, 0.01), "breaches": st["breaches"], "vented to the sky": st["vented"],
		"faded": st["faded"], "burned": st["burned"], "gas still in the mine": snappedf(field.total(), 0.1),
		"gas at the start": snappedf(start_total, 0.1), "dug cells": dug.size(),
		"toxin fill s at this amount": snappedf(_fill_s(p), 0.1)})
	h.check("some gas reached the dome", p > 0.0, p)
	h.map_png("dug")
	h.keeper().global_position = Level.domesByTeamId["team1"].global_position + Vector2(0, -10)
	await h.frames(10)
	h.snap_camera()
	await h.wait(2.0)
	await h.shot("dome_haze")
