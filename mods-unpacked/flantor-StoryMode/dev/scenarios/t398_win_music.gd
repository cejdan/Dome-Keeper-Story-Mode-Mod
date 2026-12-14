extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t368_land.gd"

# #398: the won run's end screen plays vanilla's win music (Audio.startEnding,
# the keeper's ending track), as a won Relic Hunt run does. Huge map, seed
# 12345, every chain broken quietly. The final battle won (the director's own
# finale_done), the mining music comes on while the keeper walks to the ship
# (vanilla's LevelStage starts it in the mine after a wave; a load starts it
# too), the keeper boards, the saved ending's cards play, and on the end
# screen the music player is playing an ending track. `-Extra "--nomining"`
# boards with no music on.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow


func boot() -> Dictionary:
	return {"seed": 12345, "free": true}


# `own`: the track is the given keeper's (vanilla picks by the music keeper,
# set at the loadout; #486 found the dev boot leaving it stale).
static func music_state(keeper: String = "") -> Dictionary:
	var m = Audio.get_node("Music")
	var file: String = m.stream.resource_path.get_file() if m.stream != null else ""
	var ending: bool = false
	for k in ["keeper1", "keeper2", "keeper3", "keeper4"]:
		for f in ["m_ending_%s", "m_ending_loop_%s", "m_ending_2_%s", "m_ending_2_loop_%s"]:
			if m.stream != null and Audio.get(f % k) == m.stream:
				ending = true
	var own: bool = keeper != "" and m.stream != null and ["m_ending_%s", "m_ending_loop_%s", "m_ending_2_%s", "m_ending_2_loop_%s"].any(func(f): return Audio.get(f % keeper) == m.stream)
	return {"playing": bool(m.playing), "db": snappedf(m.volume_db, 0.1), "file": file, "ending": ending, "own": own}


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	var ok: bool = await h.until(func(): return _Ship.find() != null and h.keeper() != null, 30.0)
	if not h.check("the run has a ship", ok):
		return
	ship = _Ship.find()
	h.disable_waves()
	await h.until(func(): return ship.mode == "dome", 5.0)
	var k = h.keeper()
	var boss = Level.mode.get_node_or_null("StoryBoss")
	Data.apply(Story.BOSS_STATE, "finale")
	await h.wait(1.0)
	boss._finale_done()
	await h.until(func(): return _Director.current() == "won" and _Ship.phase() == "home", 4.0)
	await go_home(h, k)
	if not _Story.has_user_arg("nomining"):
		Audio.startMusic(0)
		await h.wait(4.0)
		h.note("mining music on before boarding", music_state())
	# Since #435 the ship takes everyone aboard on its own once the monsters'
	# thanks are over: the keeper boards by the hatch if it gets there first.
	var lifting: bool = ship.mode == "lifting" or ship.mode == "gone"
	if not lifting:
		var got: bool = await walk_to_hatch(h, k)
		lifting = ship.mode == "lifting" or ship.mode == "gone"
		if not lifting:
			h.check("at the hatch", got, str(k.focussedUsable))
			h.down("ui_select")
			lifting = await h.until(func(): return ship.mode == "lifting", 3.0)
			h.up("ui_select")
	h.check("boarded: the lift-off (by the hatch or all aboard)", lifting, ship.mode)
	h.note("music at boarding", music_state())
	await h.until(func(): return Level.stage.endingPanel != null, 90.0)
	h.note("music when the end screen opens", music_state())
	await h.wait(4.0)
	await h.shot("end_screen")
	var st: Dictionary = music_state()
	h.check("the end screen is up", Level.stage.endingPanel != null and GameWorld.won, GameWorld.won)
	h.check("vanilla's win music plays on the end screen", st["playing"] and st["ending"] and st["db"] > -10.0, st)
	h.check("the keeper's own win music", load("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t398_win_music.gd").music_state(h.keeper().techId)["own"], [st["file"], h.keeper().techId])
