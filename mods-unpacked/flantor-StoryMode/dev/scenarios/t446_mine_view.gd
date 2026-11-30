extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t368_land.gd"

# #446: the end screen's "Show Mine" view scrolls after every story ending.
# Huge map, seed 12345, every chain broken quietly (`free`): the ship at the
# dome. `-Extra "--ending=doom|saved|toolate|vanilla"`:
#   doom     the keeper boards in the escape phase: the flee ending (#433)
#   saved    the final battle counted won (the director's _finish_won): the way
#            home on its own (#435)
#   toolate  Storymode.too_late("lava"): the too-late ending (#434)
#   vanilla  Relic Hunt, the dome destroyed (vanilla's own loss screen)
# Beats on the way are read (select). At the end screen the Show Mine button
# gets the focus and is pressed (ui_accept), then each arrow key is held by
# real input (down first, then left, right, up) and the camera must move
# that way; Q leaves the view.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")


func boot() -> Dictionary:
	if _Story.user_arg("ending", "doom") == "vanilla":
		return {"mode": "relichunt", "seed": 12345}
	return {"seed": 12345, "free": true}


func scenario_tag() -> String:
	return "t446_" + _Story.user_arg("ending", "doom")


func run(h) -> void:
	var ending: String = _Story.user_arg("ending", "doom")
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.until(func(): return h.keeper() != null and Level.stage != null and Level.stage.keeperInputStarted, 30.0)
	h.disable_waves()
	await h.wait(1.0)
	var k = h.keeper()
	match ending:
		"vanilla":
			Data.apply("team1.dome.health", 0)
		_:
			ship = _Ship.find()
			if not h.check("the run has a ship at the dome", ship != null and await h.until(func(): return ship.mode == "dome", 5.0)):
				return
			match ending:
				"doom":
					h.check("boarding in the escape phase starts the flee ending", Level.mode.board_ship(k.playerId), _Ship.phase())
				"saved":
					Data.apply(Story.BOSS_STATE, "won")
					Director.instance()._finish_won()
				"toolate":
					h.check("too late (lava)", Level.mode.too_late("lava", k.playerId))
	# On to the end screen, reading any beat on the way.
	var t_end: float = h.now() + 150.0
	while h.now() < t_end and (Level.stage.endingPanel == null or not Level.stage.endingPanel.visible):
		if load(Story.MOD_DIR + "beats/story_beats.gd").is_open():
			await h.read_beat("beat", 2.0, false)
		await h.wait(0.3)
	var panel = Level.stage.endingPanel
	if not h.check("the end screen is up", panel != null, ending):
		return
	await h.wait(4.0)
	await h.shot("end_screen")
	h.check("Show Mine is offered", panel.mineViewButton.visible, panel.mineViewButton.visible)
	panel.focusMineViewButton()
	await h.wait(0.3)
	await h.press("ui_accept")
	var open: bool = await h.until(func(): return not panel.visible, 3.0)
	if not h.check("Show Mine opens the mine view (ui_accept on the focused button)", open, panel.visible):
		return
	await h.wait(1.0)
	var cam = InputSystem.getCamera()
	await h.shot("mine_view")
	var moved: Dictionary = {}
	# Down into the mine first: at the surface vanilla keeps the view over the
	# dome (CameraMineViewInputProcessor.keepInBounds), so left and right
	# only move it below.
	for dir: String in ["ui_down", "ui_left", "ui_right", "ui_up"]:
		var from: Vector2 = cam.global_position
		await h.hold(dir, 2.5 if dir == "ui_down" else 1.5)
		await h.wait(0.3)
		var d: Vector2 = cam.global_position - from
		moved[dir] = [snappedf(d.x, 0.1), snappedf(d.y, 0.1)]
		var want: Vector2 = {"ui_down": Vector2.DOWN, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_left": Vector2.LEFT}[dir]
		h.check("holding %s moves the camera that way" % dir, d.dot(want) > 60.0, moved[dir])
		if dir == "ui_down":
			await h.shot("mine_view_down")
	await h.shot("mine_view_after")
	await h.press("dome_ability1")
	await h.wait(1.0)
	await h.press("ui_cancel")
	var back: bool = await h.until(func(): return panel.visible, 3.0)
	h.check("Q / cancel goes back to the end screen", back, panel.visible)
	await h.shot("back_to_end_screen")
