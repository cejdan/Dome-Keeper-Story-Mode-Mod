extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 478: Build Communicator, end to end. Not in the shop at the start, nor
# with two translators; the third puts it beside Fill Quota at $20,000. Bought
# by real input in the open shop, in a wave (`-Extra "--wave"`): the shop
# closes, the parley plays at the dome, the keeper lays down the drill (held
# key), then the flight, the walk and the song by real input, the company, the
# years after, and the run is won on "You Stayed". `-Extra "--skip"` holds
# through every scene instead (the skip path); `--save` saves slot 78 right
# after the purchase (t478_reload); `--keeper=` and `--chains=N` are the dev boot's.

const TIMEOUT := 900
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")
const ID := "team1.storycommunicator"


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage() and Level.stage != null and Level.stage.keeperInputStarted, 30.0)
	if not Story.has_user_arg("wave"):
		h.disable_waves()
	await h.wait(1.0)
	h.check("not in the shop at the start", not GameWorld.upgrades.has(ID))
	h.set_inv("money", 19999)
	for n in [1, 2]:
		h.set_inv("translator", n)
		await h.wait(1.2)
		h.check("nor with %d" % n, not GameWorld.upgrades.has(ID))
	h.set_inv("translator", 3)
	h.check("the third translator puts it there", await h.until(func(): return GameWorld.upgrades.has(ID), 4.0))
	h.check("its name and words are the user's", tr("upgrades.storycommunicator.title") == "Build Communicator" and tr("upgrades.storycommunicator.desc") == "Form a pact with the surface creatures, agree to stop mining.")
	h.check("$20,000", GameWorld.upgrades[ID].get("cost", {}) == {"money": 20000}, GameWorld.upgrades[ID].get("cost", {}))
	h.check("$19,999 isn't enough", not await h.buy("storycommunicator"))
	h.check("and nothing starts", PactDirector.find().state == "")
	h.set_inv("money", 20500)
	if Story.has_user_arg("wave"):
		GameWorld.runStarted = true
		h.enable_waves()
		Data.apply("team1.monsters.wavedelay", 0)
		Data.apply("team1.monsters.wavecooldown", 2)
		h.check("a wave is on", await h.until(func(): return get_monsters().size() > 0, 60.0))
		await h.wait(4.0)
	Level.stage.startUpgradesInput(h.keeper())
	await h.wait(1.5)
	await _focus(h)
	await h.shot("shop")
	await h.press("ui_select")
	h.check("bought by key", await h.until(func(): return GameWorld.boughtUpgrades.has(ID), 3.0))
	if not GameWorld.boughtUpgrades.has(ID):
		await h.buy("storycommunicator")
	if Story.has_user_arg("save"):
		await h.wait(0.3)
		SaveGame.saveGame("singleplayer", 78, true)
	if Story.has_user_arg("wave"):
		await h.burst("ghosts", 8, 14)
	var all: Array = ["parley", "flight", "city", "song", "orbit", "home"]
	var r: Dictionary = await Play.play(h, float(Story.user_arg("every", "4")), all if Story.has_user_arg("skip") else [])
	h.note("played", r)
	h.check("every scene played in order", r["scenes"] == all, r["scenes"])
	if not Story.has_user_arg("skip"):
		h.check("every line was shown", r["shown"].size() >= Pact.CALL.size() + Pact.PARLEY_A.size() + Pact.PARLEY_B.size() + Pact.PARLEY_C.size() + Pact.FLIGHT_LINES.size() + Pact.COMPANY_LINES.size() + Pact.HOME_A.size() + 2, r["shown"].size())
		h.check("the last words are the creatures' first", r["shown"][-1] == Pact.LAST_LINE, r["shown"][-1] if not r["shown"].is_empty() else "")
		h.check("the key hints came up", Pact.LAY_DOWN in r["hints"] and Pact.SING_HINT in r["hints"], r["hints"])
	h.check("the end screen comes", await h.until(func(): return Level.stage.endingPanel != null, 20.0))
	await h.wait(2.5)
	await h.shot("end")
	if Level.stage.endingPanel != null:
		h.check("You Stayed", Level.stage.endingPanel.titleLabel.text == Pact.TITLE, Level.stage.endingPanel.titleLabel.text)
	h.check("a won run, one end screen", GameWorld.won and not GameWorld.lost and Level.mode.end_screens == 1)
	h.check("the picture stays behind it", is_instance_valid(PactDirector.find().journey) and PactDirector.find().journey.visible)
	await h.wait(14.0)
	h.check("then vanilla's ending music", await h.until(func(): return Audio.isMusicPlaying(), 45.0))
	await h.shot("end_later")


func get_monsters() -> Array:
	return Engine.get_main_loop().get_nodes_in_group("team1-monster")


# Opens on the entry: focuses its panel the way the cursor would.
func _focus(h) -> void:
	var pop = null
	for n in Engine.get_main_loop().root.find_children("*", "", true, false):
		if n.get_script() != null and n.has_method("updateCostLabels"):
			pop = n
	if pop == null:
		return
	for p in pop.find_children("*", "", true, false):
		if "techId" in p and str(p.techId) == ID:
			h.note("panel", p.get_path())
			if p is Control:
				p.grab_focus()
	await h.wait(0.6)
