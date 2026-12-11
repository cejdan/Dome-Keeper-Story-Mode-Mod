extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# Ticket 478 online, host half: the client buys Build Communicator with its own
# keys (t478_mp_client) and both games play the ending together, with every
# player's keeper in every scene. The host's player one leads: walks, sings,
# skips; the client's game follows and its keys do nothing.
# `-Extra "--eight"`: four local players on each side (splitscreen online), the
# most the game takes: eight keepers. Pair: t478_mp_client.

const TIMEOUT := 700
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
const ID := "team1.storycommunicator"


func boot() -> Dictionary:
	var b: Dictionary = {"loadout": true, "nethost": true}
	if Story.has_user_arg("eight"):
		b["splitscreen"] = true
	return b


func run(h) -> void:
	var n: int = 8 if Story.has_user_arg("eight") else 2
	if n == 8:
		GameWorld.figuredOutMovementInLoadout = true
		for i in 4:
			h.check("host: device %d joined" % i, await h.join_device(i))
	if not await host_start(h, n, "storymode", "", ["keeper1", "keeper2", "keeper3", "keeper4", "keeper3", "keeper1", "keeper4", "keeper2"].slice(0, n)):
		return
	h.mute_beats()
	h.disable_waves()
	h.check("host: %d keepers" % n, Keepers.getAll().size() == n, Keepers.getAll().map(func(k): return [k.playerId, k.techId, k.peerId]))
	h.set_inv("translator", 3)
	h.set_inv("money", 20000)
	h.check("host: on offer", await h.until(func(): return GameWorld.upgrades.has(ID), 6.0))
	share("go", true)
	h.check("host: the client's purchase lands", await h.until(func(): return GameWorld.boughtUpgrades.has(ID), 90.0))
	var r: Dictionary = await Play.play(h, 5.0, {"flight": 24.0, "song": 14.0, "orbit": 14.0, "home": 16.0})
	share("led", {"sung": r["sung"], "well_x": r["well_x"], "shown": r["shown"]})
	h.check("host: every scene", r["scenes"] == ["parley", "flight", "city", "song", "orbit", "home", "fall", "landing"], r["scenes"])
	h.check("host: everyone is in every scene", [r["pups"], r["riders"], r["walkers"], r["settlers"]] == [n, n, n, n], [r["pups"], r["riders"], r["walkers"], r["settlers"]])
	var d = PactDirector.find()
	h.check("host: the end screen", await h.until(func(): return Level.stage.endingPanel != null, 120.0) and Level.stage.endingPanel.titleLabel.text == Pact.TITLE and GameWorld.won)
	h.check("host: hardly a wait, they were together", d.waited < 6.0, d.waited)
	await h.wait(2.0)
	await h.shot("end")
	await host_wait_clients_left(h, 90.0)
