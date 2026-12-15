extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 482 in splitscreen, two players or `-Extra "--players=4"`: keeper 1
# (keyboard) fills the quota. From then on there is one picture over the whole
# window with everyone's keeper in every scene; only player one walks the
# station and opens the logs, the gamepads can't.
# One end screen.

const TIMEOUT := 700
const Split = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t231_split_restart.gd")
static var _Split = Split  # calls go through this: lazy_preload makes const-preload calls slow
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t482_play.gd")
const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")
const QuotaDirector = preload("res://mods-unpacked/flantor-StoryMode/quota/quota_director.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow


func boot() -> Dictionary:
	return {"loadout": true, "splitscreen": true}


func run(h) -> void:
	var n: int = clampi(int(_Story.user_arg("players", "2")), 2, 4)
	if not await _Split.start_split(h, ["keeper1", "keeper3", "keeper2", "keeper4"].slice(0, n)):
		return
	h.disable_waves()
	await h.wait(1.0)
	var q = QuotaDirector.find()
	h.set_inv("money", q.price() + 10)
	await h.wait(1.0)
	h.check("bought", await h.buy("storyretirerich"))
	var views: Array = []
	var moved: Array = []
	var nag := func():
		# the other players try everything
		var jn = q.journey
		if jn == null or not is_instance_valid(jn) or jn.scene == null:
			return
		views.append(Level.viewports.viewportContainersByKeeperId.values().filter(func(v): return v.is_visible_in_tree()).size())
		var sc = jn.scene
		var v0 = sc.get("kx")
		for i in range(1, n):
			await h.pad_press(i, "ui_select")
		await h.pad_stick(1, Vector2(-1, 0), 0.4)
		if is_instance_valid(sc) and v0 != null and sc.get("kx") < v0 - 0.5:
			moved.append([jn.scene_name, v0, sc.get("value")])
	var r: Dictionary = await Play.play(h, {"every": 10.0, "nag": nag})
	h.note("keepers in each scene", r["pups"])
	h.check("all of it, once", r["scenes"] == ["collect", "ascent", "dock", "station", "launch", "fall", "landing"], r["scenes"])
	h.check("everyone is in every scene", r["pups"].keys().all(func(k): return r["pups"][k] == n), r["pups"])
	h.check("one picture once the journey is on", views.size() > 4 and views.all(func(v): return v <= 1), views)
	h.check("only player one walks", moved.is_empty(), moved)
	h.check("the team's words: the logs and the end say Keepers", Quota.log_lines(1, n).any(func(l): return str(l).contains("Keepers")) and q.subtitle().begins_with("Keepers"), q.subtitle())
	h.check("one end screen, Quota Fulfilled", await h.until(func(): return Level.stage.endingPanel != null, 30.0) and Level.stage.endingPanel.titleLabel.text == Quota.TITLE and Level.mode.end_screens == 1)
	await h.wait(2.0)
	await h.shot("end")
