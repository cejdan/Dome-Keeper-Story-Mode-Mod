extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# Ticket 478 online, client half: the entry is in the client's own shop once
# the team has three translators; bought with the client's keys, its shop
# closes and the whole ending plays here too, slower than the host's (the
# flight is watched to its end). Pair: t478_mp_host.

const TIMEOUT := 500
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")
const K = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t297_keeper2.gd")
static var _K = K  # calls go through this: lazy_preload makes const-preload calls slow
const ID := "team1.storycommunicator"


func boot() -> Dictionary:
	return {"netjoin": true}


func run(h) -> void:
	h.check("the host is ready", await shared(h, "go", 150.0) == true)
	h.check("client: on offer", await h.until(func(): return GameWorld.upgrades.has(ID), 8.0))
	var shop = await _K.open_shop(h, h.keeper())
	h.check("client: it is in the shop", shop != null and await _K.focus(h, shop, ID))
	await h.shot("client_shop")
	await h.press("ui_select")
	h.check("client: bought by key", await h.until(func(): return GameWorld.boughtUpgrades.has(ID), 8.0))
	var r: Dictionary = await Play.play(h, 6.0, ["city", "song", "orbit", "home"])
	h.check("client: every scene", r["scenes"] == ["parley", "flight", "city", "song", "orbit", "home"], r["scenes"])
	h.check("client: the end screen", await h.until(func(): return Level.stage.endingPanel != null, 60.0) and Level.stage.endingPanel.titleLabel.text == Pact.TITLE and GameWorld.won)
	h.check("client: one end screen", Level.mode.end_screens == 1, Level.mode.end_screens)
	await h.wait(2.0)
	await h.shot("end")
