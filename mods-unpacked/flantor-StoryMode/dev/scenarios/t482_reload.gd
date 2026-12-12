extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 482, after `t482_quota -Extra "--save --until=collect"`: a run saved
# with Fill Quota bought and the ending not over (slot 92). Loaded, it starts
# the ending again by itself, from the collection at the dome, and wins.

const TIMEOUT := 700
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t482_play.gd")
const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")
const QuotaDirector = preload("res://mods-unpacked/flantor-StoryMode/quota/quota_director.gd")


func boot() -> Dictionary:
	return {"load": 92}


func run(h) -> void:
	await h.until(func(): return not SaveGame.currentLoadingSavegame and Level.stage != null and Level.stage.keeperInputStarted, 30.0)
	h.check("the save holds the purchase", GameWorld.boughtUpgrades.has("team1.storyretirerich"))
	h.check("the ending starts on its own", await h.until(func(): return QuotaDirector.find().state == "playing", 8.0))
	var r: Dictionary = await Play.play(h, {"every": 15.0})
	h.check("from the collection to the end", r["scenes"] == ["collect", "ascent", "dock", "station", "launch", "fall", "landing"], r["scenes"])
	h.check("the end screen", await h.until(func(): return Level.stage.endingPanel != null, 30.0) and Level.stage.endingPanel.titleLabel.text == Quota.TITLE and GameWorld.won)
	h.check("one end screen", Level.mode.end_screens == 1, Level.mode.end_screens)
	await h.wait(2.0)
	await h.shot("end")
