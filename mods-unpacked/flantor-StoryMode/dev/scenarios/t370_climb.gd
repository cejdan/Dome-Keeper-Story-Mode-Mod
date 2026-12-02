extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #370: each keeper climbs through the tentacle maze by real input, without
# the boss (no chase, so a slow climber isn't cut short): huge map, seed 12345
# (or `--seed=`), the maze stood up at once (maze.dev_up()), the keeper put in
# the lava pool over the left chamber entry (where it comes out of the lair),
# its heat held down. The route-following player (t370_bot.gd) climbs to the
# ceiling's corridor. `-Extra "--keeper=keeper2|3|4"` (keeper4 only through
# the dev harness), `--mapsize=regular-small` for the smallest maze. Shots on
# the way; the time and how far it got are logged.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const Bot = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t370_bot.gd")
const TIMEOUT := 420


func boot() -> Dictionary:
	var b: Dictionary = {"seed": int(_Story.user_arg("seed", "12345")), "free": true}
	if _Story.user_arg("mapsize", "") != "":
		b["mapsize"] = _Story.user_arg("mapsize", "")
	return b


func run(h) -> void:
	h.disable_waves()
	await h.wait(1.0)
	var maze = _Maze.find()
	if not h.check("the maze node is there", maze != null):
		return
	load("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd").give_gear()
	maze.dev_up()
	if not h.check("the maze stands", _Maze.is_up()):
		return
	var lava = Level.map.get_node("StoryLavaField")
	var gas = Level.map.get_node_or_null("StoryGasField")
	if gas != null:
		gas.freeze_toxin = true
	var f: Rect2i = maze.layout["region"]
	var cells: Array = []
	for y in range(f.position.y - 1, f.end.y + 1):
		for x in range(f.position.x - 1, f.end.x + 1):
			cells.append(Vector2i(x, y))
	await h.reveal(cells)
	var ocean: Dictionary = Level.map.tileData.get_meta("story_ocean")
	var ch: Rect2i = Level.map.tileData.get_meta("story_boss_chamber")
	var k = h.keeper()
	var entry: int = ch.position.x + 3
	await h.teleport_tile(Vector2i(entry, int(ocean["bottom"]) - 1), k)
	h.snap_camera(k)
	await h.wait(0.5)
	await h.shot("%s_in_the_pool" % k.techId)
	var bot = Bot.new()
	bot.setup(h, k, maze, Vector2i(entry, int(ocean["ceiling"]) + 1))
	if _Story.has_user_arg("botdraw"):
		bot.draw_route()
	var shots: Dictionary = {}
	var res: Dictionary = await bot.run_route(func(stage: String, _f: float):
		lava.set_heat_of(k, 0.0)
		if not shots.has(stage):
			shots[stage] = true
			h.call_deferred("shot", "%s_%s" % [k.techId, stage]), float(_Story.user_arg("climbtime", "240")))
	h.note("climb", res)
	await h.shot("%s_end" % k.techId)
	if k.techId != "keeper3":
		h.check("%s climbs from the pool up through the maze to the ceiling's corridor by real input" % k.techId, res["reached"], res)
		return
	# The Infiltrator: the scripted player is crude (wall jumps and hook throws
	# by rule), so the whole run is logged; then every climb on the route is
	# tried on its own, by real input, from the floor or rib under it.
	h.note("keeper3: the whole route in one go (scripted player)", {"reached": res["reached"], "legs": res["legs"], "of": res["of"], "rose rows": res["rose rows"]})
	var climbs: Array = []
	var i0: int = 0
	var cs: Array = bot.cells
	while i0 < cs.size() - 1:
		if cs[i0 + 1].y < cs[i0].y:
			var j: int = i0 + 1
			while j < cs.size() - 1 and cs[j + 1].y < cs[j].y:
				j += 1
			climbs.append([cs[i0], cs[j]])
			i0 = j
		else:
			i0 += 1
	var results: Array = []
	for c: Array in climbs:
		await h.teleport_tile(c[0], k)
		maze._refresh_near()
		await h.wait(0.6)
		lava.set_heat_of(k, 0.0)
		var r: Dictionary = await bot._climb_to(Level.map.getTilePos(Vector2(c[1])), func(_s, _f): lava.set_heat_of(k, 0.0), h.now(), 40.0)
		results.append({"from": c[0], "to": c[1], "ok": r["ok"], "wall jumps": r["jumps"], "hooks": r["hooks"]})
	h.note("keeper3: each climb on the route on its own", results)
	await h.shot("keeper3_last_climb")
	var ok_n: int = results.filter(func(r): return r["ok"]).size()
	h.check("keeper3: every climb on the route can be made by real input (%d of %d)" % [ok_n, results.size()], ok_n == results.size() and results.size() > 0, results)
