extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")

# Ticket 482 (v2 #486): Fill Quota's ending, "Quota Fulfilled". Buys Fill
# Quota in the shop (its price by the map's size), then plays all of it by
# real input: the use key grabs a mineral going up, right walks the station, the use
# key replays the logs at the console and closes them, and shoots it as it
# goes; the landing, the end screen.
# `-Extra "--from=collect|ascent|dock|station|launch|fall|landing"` starts there
# without the shop (`--until=<scene>` stops after it); `--every=<s>` between
# shots, `--fine=<a>-<b>` a shot every 0.2 s between those seconds of a
# scene; `--save` saves slot 92 right after the purchase (t482_reload);
# `--idle` leaves the console alone (the logs open and close by themselves);
# `--quotacast=keeper1,...`.

const TIMEOUT := 900
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t482_play.gd")

var Story


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	Story = load("res://mods-unpacked/flantor-StoryMode/story.gd")
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.wait(1.0)
	h.disable_waves()
	for m: Array in [["iron", 60], ["bronze", 30], ["gold", 14], ["sapphire", 8], ["ruby", 4], ["diamond", 2]]:
		h.set_inv(m[0], m[1])
	var from: String = Story.user_arg("from", "")
	var until: String = Story.user_arg("until", "landing")
	var every: float = float(Story.user_arg("every", "2.0"))
	var q = Level.mode.get_node("StoryQuota")
	if from == "":
		var price: int = q.price()
		h.check("the price follows the map's size", price == 105000, price)
		h.set_inv("money", price + 10)
		await h.wait(1.0)
		var cost = GameWorld.upgrades["team1.storyretirerich"].get("cost", {})
		h.check("the shop asks that", int(cost.get("money", -1)) == price, cost)
		await h.buy("storyretirerich")
		if Story.has_user_arg("save"):
			# a run saved with the quota filled (t482_reload)
			await h.wait(0.3)
			SaveGame.saveGame("singleplayer", 92, true)
			h.note("saved slot 92", GameWorld.boughtUpgrades.has("team1.storyretirerich"))
	else:
		q.begin("", "" if from == "collect" else from)
	var fine: PackedStringArray = Story.user_arg("fine", "0-0").split("-")
	var r: Dictionary = await Play.play(h, {"until": until, "every": every, "fine": [float(fine[0]), float(fine[1])],
		"idle": Story.has_user_arg("idle")})
	for sc_: String in r["marks"]:
		h.note("marks_" + sc_, r["marks"][sc_])
	h.note("shown", r["shown"])
	h.note("steps", r["steps"])
	h.note("music", r["music"])
	h.note("vanilla music", r["vmusic"])
	h.note("keepers in each scene", r["pups"])
	if r["scenes"].has("collect"):
		h.check("the keepers walk to the glass without flipping about", int(r["flips"]) <= r["pups"].get("collect", 1), r["flips"])
		h.check("the minerals stream on to \"Wait!\", the last ones out of the floor", float(r["dry"]) < 0.2 and int(r["popped"]) == 0, [r["dry"], r["popped"], r.get("dry_at", [])])
	if r["scenes"].has("station"):
		var sm: Array = r["marks"]["station"].map(func(m): return m[0])
		h.check("each tank's lamp as the keeper reaches it, then the bridge's lights (#486)", sm.has("hall_lights") and sm.has("lamp_3") and sm.has("bridge_lights") and sm.find("hall_lights") < sm.find("tank_0") and sm.find("lamp_1") < sm.find("lamp_2") and sm.find("lamp_2") < sm.find("lamp_3") and sm.find("lamp_3") < sm.find("bridge_lights") and sm.find("bridge_lights") < sm.find("console"), sm)
	var got: bool = r.get("done", false)
	h.check("the ending got there", got, r.get("last", ""))
	if got and until == "landing":
		await h.until(func(): return GameWorld.won, 60.0)
		await h.wait(8.0)
		await h.shot("end_screen")
		h.check("the run is won", GameWorld.won, null)
		if Level.stage.endingPanel != null:
			h.check("Quota Fulfilled", Level.stage.endingPanel.titleLabel.text == Quota.TITLE, Level.stage.endingPanel.titleLabel.text)
		h.check("one end screen", Level.mode.end_screens == 1, Level.mode.end_screens)
		var kp: Vector2 = Level.getDome("team1").getKeeperPosition()
		h.check("then vanilla's run-end music, the title theme gone", await h.until(func(): return Audio.isMusicPlaying() and not load("res://mods-unpacked/flantor-StoryMode/quota/quota_director.gd").find().music.vhas("title"), 45.0))
		h.check("the run-end music is the keeper's own", Audio.get_node("Music").stream == Audio.get("m_ending_" + h.keeper().techId) or Audio.get_node("Music").stream == Audio.get("m_ending_loop_" + h.keeper().techId) or not Options.adaptiveOst, [h.keeper().techId, GameWorld.ostKeeperId])
		h.check("the clones are in the new dome (#486 notes 3)", Keepers.getAll().all(func(k): return k.visible and k.global_position.distance_to(kp) < 48.0), Keepers.getAll().map(func(k): return [k.visible, k.global_position - kp]))
