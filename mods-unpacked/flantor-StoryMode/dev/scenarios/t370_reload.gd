extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #370: a run saved mid-climb (slot 70, `t370_maze -Extra "--save"`), loaded
# the way Continue does. At once: the maze stands (built from the map facts
# and the seed, every tentacle out), the flood line stays drained, the ocean
# stays a pool (the lava's own save), the boss state is the chase and the
# chase runs again (from under the keeper, its head start), the ship is
# locked. Then the keeper climbs on out through the maze by real input and
# home; the final dome battle starts.
# `-Extra "--slot=71"`: a run saved while the beat after Velle was open
# (`t370_maze -Extra "--savebeat"`): the beat plays again, then the reveal,
# with the chase held, then the maze stands.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const Base = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t370_maze.gd")
const TIMEOUT := 420


func boot() -> Dictionary:
	return {"load": int(_Story.user_arg("slot", "70")), "keeper": _Story.user_arg("keeper", "keeper1"), "beats": _Story.user_arg("slot", "70") == "71"}


func run(h) -> void:
	var base = Base.new()
	if not await base.setup(h, false):
		return
	var maze = _Maze.find()
	base.maze = maze
	base.ch = Level.map.tileData.get_meta("story_boss_chamber")
	var k = h.keeper()
	var slot: String = _Story.user_arg("slot", "70")
	h.check("loaded in the chase", _Director.current() == "chase", _Director.current())
	if slot == "71":
		h.check("saved in the beat: the maze key says so", _Maze.state() == "beat", _Maze.state())
		var beat: String = await h.read_beat("velle_dead_again", 15.0)
		h.check("the beat after Velle plays again", beat == "velle_dead", beat)
		var boss = _Director.instance()
		h.check("the chase waits for the maze", boss.chase != null and boss.chase.held)
		var rev: bool = await h.until(func(): return maze.step == "reveal", 6.0)
		h.check("then the reveal plays", rev)
		await h.wait(3.0)
		await h.shot("reveal_after_load")
	var up: bool = await h.until(func(): return _Maze.is_up(), 20.0)
	h.check("the maze stands after the load", up and maze.rigs.size() > 4 and maze.rigs.all(func(r): return r.extend >= 1.0), [maze.step, maze.rigs.size()])
	if not up:
		return
	await h.wait(1.0)
	await base.after_reveal_checks(h)
	await h.shot("after_load")
	await base.climb(h, false)
