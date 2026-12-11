extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# Ticket 478 online, host half: the client buys Build Communicator with its own
# keys (t478_mp_client). Both play the ending at their own pace: the host skips
# scenes and gets to the end first, waits for the client, then the end screen
# comes on both. Pair: t478_mp_client.

const TIMEOUT := 500
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")
const ID := "team1.storycommunicator"


func boot() -> Dictionary:
	return {"loadout": true, "nethost": true}


func run(h) -> void:
	if not await host_start(h, 2, "storymode"):
		return
	h.mute_beats()
	h.disable_waves()
	h.set_inv("translator", 3)
	h.set_inv("money", 20000)
	h.check("host: on offer", await h.until(func(): return GameWorld.upgrades.has(ID), 6.0))
	share("go", true)
	h.check("host: the client's purchase lands", await h.until(func(): return GameWorld.boughtUpgrades.has(ID), 90.0))
	var r: Dictionary = await Play.play(h, 6.0, ["flight", "city", "song", "orbit", "home"])
	h.check("host: every scene", r["scenes"] == ["parley", "flight", "city", "song", "orbit", "home"], r["scenes"])
	var d = PactDirector.find()
	await h.wait(2.0)
	await h.shot("waiting")
	h.check("host: it says it is waiting", d.journey.note != "", d.journey.note)
	h.check("host: both keepers at the parley", d.parley != null and d.parley.pups.size() == 2)
	h.check("host: the end screen", await h.until(func(): return Level.stage.endingPanel != null, 120.0) and Level.stage.endingPanel.titleLabel.text == Pact.TITLE and GameWorld.won)
	h.check("host: it waited for the client", d.waited > 2.0 and d.waited < Pact.WAIT_CLIENTS_S, d.waited)
	await h.wait(2.0)
	await h.shot("end")
	await host_wait_clients_left(h, 90.0)
