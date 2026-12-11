extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 478 in splitscreen: keeper 2 (gamepad) is down a shaft when keeper 1
# builds the communicator. The parley plays in both views with both keepers
# beside the dome, then the journey once, over the whole window; skipped by
# held key after a look at each scene; one end screen.

const TIMEOUT := 400
const Split = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t231_split_restart.gd")
static var _Split = Split  # calls go through this: lazy_preload makes const-preload calls slow
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")


func boot() -> Dictionary:
	return {"loadout": true, "splitscreen": true}


func run(h) -> void:
	if not await _Split.start_split(h):
		return
	h.disable_waves()
	await h.wait(1.0)
	h.set_inv("translator", 3)
	await h.until(func(): return GameWorld.upgrades.has("team1.storycommunicator"), 4.0)
	h.set_inv("money", 20000)
	h.check("bought", await h.buy("storycommunicator"))
	var r: Dictionary = await Play.play(h, 5.0, ["flight", "city", "song", "orbit", "home"])
	h.check("all of it, once", r["scenes"] == ["parley", "flight", "city", "song", "orbit", "home"], r["scenes"])
	var d = PactDirector.find()
	h.check("both keepers stood at the parley", d.parley != null and d.parley.pups.size() == 2, d.parley.pups.size() if d.parley != null else -1)
	h.check("one end screen, You Stayed", await h.until(func(): return Level.stage.endingPanel != null, 20.0) and Level.stage.endingPanel.titleLabel.text == Pact.TITLE and Level.mode.end_screens == 1)
	await h.wait(2.0)
	await h.shot("end")
