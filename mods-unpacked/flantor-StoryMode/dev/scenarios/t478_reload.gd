extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 478, after `t478_pact -Extra "--save --skip"`: a run saved with the
# communicator bought and the ending not over (slot 78). Loaded, it starts the
# ending again by itself, from the parley, and wins.

const TIMEOUT := 400
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")


func boot() -> Dictionary:
	return {"load": 78}


func run(h) -> void:
	await h.until(func(): return not SaveGame.currentLoadingSavegame and Level.stage != null and Level.stage.keeperInputStarted, 30.0)
	h.check("the save holds the purchase", GameWorld.boughtUpgrades.has("team1.storycommunicator"))
	h.check("the ending starts on its own", await h.until(func(): return PactDirector.find().state == "playing", 8.0))
	var all: Array = ["parley", "flight", "city", "song", "orbit", "home", "fall", "landing"]
	var r: Dictionary = await Play.play(h, 8.0, all)
	h.check("from the parley to the end", r["scenes"] == all, r["scenes"])
	h.check("the end screen", await h.until(func(): return Level.stage.endingPanel != null, 20.0) and Level.stage.endingPanel.titleLabel.text == Pact.TITLE and GameWorld.won)
	await h.wait(2.0)
	await h.shot("end")
