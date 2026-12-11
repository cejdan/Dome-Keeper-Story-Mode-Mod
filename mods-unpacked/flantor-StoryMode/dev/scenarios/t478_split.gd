extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 478 in splitscreen, two players or `-Extra "--players=4"` (all four
# keepers): keeper 1 (keyboard) builds the communicator. From then on there is
# one picture over the whole window, with everyone's keeper in every scene and
# the team's words; only player one walks, sings and skips, the gamepads can't.
# One end screen, then Show Mine.

const TIMEOUT := 600
const Split = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t231_split_restart.gd")
static var _Split = Split  # calls go through this: lazy_preload makes const-preload calls slow
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const PactRun = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_pact.gd")
const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow


func boot() -> Dictionary:
	return {"loadout": true, "splitscreen": true}


func run(h) -> void:
	var n: int = clampi(int(_Story.user_arg("players", "2")), 2, 4)
	if not await _Split.start_split(h, ["keeper1", "keeper3", "keeper2", "keeper4"].slice(0, n)):
		return
	h.disable_waves()
	await h.wait(1.0)
	h.set_inv("translator", 3)
	await h.until(func(): return GameWorld.upgrades.has("team1.storycommunicator"), 4.0)
	h.set_inv("money", 20000)
	h.check("bought", await h.buy("storycommunicator"))
	var d = PactDirector.find()
	var views: Array = []
	var moved: Array = []
	var nag := func():
		# the other players try everything
		var jn = d.journey
		if not is_instance_valid(jn) or jn.scene == null:
			return
		views.append(Level.viewports.viewportContainersByKeeperId.values().filter(func(v): return v.is_visible_in_tree()).size())
		var x0: float = jn.scene.kx if jn.scene_name == "city" else 0.0
		for i in range(1, n):
			await h.pad_press(i, "ui_select")
		await h.pad_stick(1, Vector2(-1, 0), 0.4)
		if is_instance_valid(jn) and jn.scene_name == "city" and jn.scene != null and jn.scene.kx < x0 - 2.0:
			moved.append([x0, jn.scene.kx])
	var r: Dictionary = await Play.play(h, 5.0, {"flight": 20.0, "song": 12.0, "orbit": 12.0, "home": 14.0, "fall": 3.0}, 900.0, true, nag)
	h.check("all of it, once", r["scenes"] == ["parley", "flight", "city", "song", "orbit", "home", "fall", "landing"], r["scenes"])
	h.check("everyone is in every scene", [r["pups"], r["riders"], r["walkers"], r["settlers"]] == [n, n, n, n], [r["pups"], r["riders"], r["walkers"], r["settlers"]])
	h.check("one picture", views.size() > 4 and views.all(func(v): return v == 1), views)
	h.check("only player one walks", moved.is_empty(), moved)
	h.check("the team's words", Pact.TEAM_LINES.values().has(r["shown"][0]), r["shown"].slice(0, 3))
	h.check("one end screen, You Stayed", await h.until(func(): return Level.stage.endingPanel != null, 20.0) and Level.stage.endingPanel.titleLabel.text == Pact.TITLE and Level.mode.end_screens == 1)
	await h.wait(2.0)
	await h.shot("end")
	await PactRun.show_mine(h)
