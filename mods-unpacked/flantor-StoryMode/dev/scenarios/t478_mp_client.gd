extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# Ticket 478 online, client half: the entry is in the client's own shop once
# the team has three translators; bought with the client's keys, its shop
# closes and the ending plays here in step with the host's: the same scenes,
# walk and notes. The client's own keys (walk, sing, hurry, hold to skip) do
# nothing. `-Extra "--eight"`: with four local players. Pair: t478_mp_host.

const TIMEOUT := 700
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
const K = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t297_keeper2.gd")
static var _K = K  # calls go through this: lazy_preload makes const-preload calls slow
const ID := "team1.storycommunicator"


func boot() -> Dictionary:
	if Story.has_user_arg("eight"):
		return {"netjoin": true, "splitscreen": true, "loadout": true}
	return {"netjoin": true}


func before(h) -> void:
	if Story.has_user_arg("eight"):
		GameWorld.figuredOutMovementInLoadout = true
		for i in 4:
			h.check("client: device %d joined" % i, await h.join_device(i))
		h.check("client: the run starts", await h.until(func(): return Level.stage is LevelStage and Level.stage.get("keeperInputStarted") == true and Level.map != null and Level.map.isMapReady(), 240.0))


func run(h) -> void:
	var n: int = 8 if Story.has_user_arg("eight") else 2
	h.check("the host is ready", await shared(h, "go", 150.0) == true)
	h.check("client: on offer", await h.until(func(): return GameWorld.upgrades.has(ID), 8.0))
	var shop = await _K.open_shop(h, h.keeper())
	h.check("client: it is in the shop", shop != null and await _K.focus(h, shop, ID))
	await h.shot("client_shop")
	await h.press("ui_select")
	h.check("client: bought by key", await h.until(func(): return GameWorld.boughtUpgrades.has(ID), 8.0))
	var skipped: Array = []
	var hints: Array = []
	var nag := func():
		var jn = PactDirector.find().journey
		if not is_instance_valid(jn) or jn.scene == null:
			return
		var sc = jn.scene
		h.down("ui_left")
		await h.hold("ui_select", 1.5)           # SKIP_HOLD_S is 1.1
		h.up("ui_left")
		if is_instance_valid(jn) and is_instance_valid(sc) and jn._held > 0.0:
			skipped.append(jn.scene_name)
		if is_instance_valid(jn) and jn.hud.hint_a > 0.0:
			hints.append(jn.hint)
	var r: Dictionary = await Play.watch(h, 5.0, nag)
	h.check("client: every scene", r["scenes"] == ["parley", "flight", "city", "song", "orbit", "home", "fall", "landing"], r["scenes"])
	h.check("client: everyone is in every scene", [r["pups"], r["riders"], r["walkers"], r["settlers"]] == [n, n, n, n], [r["pups"], r["riders"], r["walkers"], r["settlers"]])
	h.check("client: its keys do nothing, and no key is shown", skipped.is_empty() and hints.is_empty(), [skipped, hints])
	var led = await shared(h, "led", 60.0)
	h.check("client: the host's walk", led != null and absf(float(led["well_x"]) - r["well_x"]) < 4.0, [led["well_x"] if led != null else null, r["well_x"]])
	h.check("client: the host's song", led != null and JSON.stringify(_keeper(led["sung"])) == JSON.stringify(_keeper(r["sung"])), _keeper(r["sung"]))
	h.check("client: the host's words, the team's", led != null and r["shown"][0] == led["shown"][0] and Pact.TEAM_LINES.values().has(r["shown"][0]), r["shown"].size())
	h.check("client: the end screen", await h.until(func(): return Level.stage.endingPanel != null, 60.0) and Level.stage.endingPanel.titleLabel.text == Pact.TITLE and GameWorld.won)
	h.check("client: one end screen", Level.mode.end_screens == 1, Level.mode.end_screens)
	await h.wait(2.0)
	await h.shot("end")


func _keeper(sung: Array) -> Array:
	return sung.filter(func(s): return s[0] == "keeper").map(func(s): return s[1])
