extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# Ticket 482 online, client half: Fill Quota in the client's own shop at the
# map's price; bought with the client's keys, the ending plays here in step
# with the host's: the same scenes, both keepers, the host's walk and the
# quota the host's player set. The client's own keys (walk, the dial, the use
# key, hold to skip) do nothing and no key is shown. `-Extra "--eight"`: with
# four local players. Pair: t482_mp_host.

const TIMEOUT := 900
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t482_play.gd")
const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")
const QuotaDirector = preload("res://mods-unpacked/flantor-StoryMode/quota/quota_director.gd")
const K = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t297_keeper2.gd")
static var _K = K  # calls go through this: lazy_preload makes const-preload calls slow
const ID := "team1.storyretirerich"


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
	var moved: Array = []
	var nag := func():
		var jn = QuotaDirector.find().journey if QuotaDirector.find() != null else null
		if jn == null or not is_instance_valid(jn) or jn.scene == null:
			return
		var sc = jn.scene
		var v0 = sc.get("value")
		h.down("ui_left")
		await h.hold("ui_select", 1.5)           # SKIP_HOLD_S is 1.1
		h.up("ui_left")
		if is_instance_valid(jn) and jn._held > 0.0:
			skipped.append(jn.scene_name)
		if is_instance_valid(sc) and v0 != null and sc.get("value") != v0 and sc.get("mode") == "dial" and jn.led_x < 0.0:
			moved.append(jn.scene_name)
	var r: Dictionary = await Play.watch(h, 10.0, nag)
	h.note("client: keepers in each scene", r["pups"])
	h.check("client: every scene", r["scenes"] == ["collect", "ascent", "hold", "reclaim", "board", "coda"], r["scenes"])
	h.check("client: every keeper in every scene (the coda shows the next keeper)", r["pups"].keys().all(func(k): return k == "coda" or r["pups"][k] == n), r["pups"])
	h.check("client: its keys do nothing, and no key is shown", skipped.is_empty() and r["hints"].is_empty(), [skipped, r["hints"]])
	var led = await shared(h, "led", 90.0)
	h.check("client: the quota the host's player set", led != null and int(led["set"]) == int(r["set"]) and r["set"] > 0, [led["set"] if led != null else null, r["set"]])
	h.check("client: the host's words, as many", led != null and int(led["shown"]) == r["shown"].size(), [led["shown"] if led != null else null, r["shown"].size()])
	h.check("client: the end screen", await h.until(func(): return Level.stage.endingPanel != null, 90.0) and Level.stage.endingPanel.titleLabel.text == Quota.TITLE and GameWorld.won)
	h.check("client: one end screen", Level.mode.end_screens == 1, Level.mode.end_screens)
	await h.wait(2.0)
	await h.shot("end")
