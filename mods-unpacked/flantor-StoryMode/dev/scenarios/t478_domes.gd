extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 478: the parley in any dome (`-Extra "--dome=dome1|dome2|dome3|dome4|
# dome5"`, `--keeper=`): the keeper stands inside it, whoever comes to talk
# outside, and the landing brings the same dome down. Skips the rest. Look at
# the pictures.

const TIMEOUT := 300
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")


func boot() -> Dictionary:
	return {"seed": 12345}


func scenario_tag() -> String:
	return "t478_domes_" + _Story.user_arg("dome", "dome1")


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage() and Level.stage != null and Level.stage.keeperInputStarted, 30.0)
	h.disable_waves()
	await h.wait(1.0)
	var d = PactDirector.find()
	h.check("it starts", d.begin(""))
	var seen: Dictionary = {}
	h.check("the stag comes to the glass", await h.until(func(): return d.parley != null and d.parley.step == "talk", 60.0))
	await h.wait(9.0)
	var p = d.parley
	seen = {"foot": p.foot, "top": p.top, "keeper": p.keeper_at().x - p.dome.x, "guest": p.gx - p.dome.x}
	h.check("the keeper inside, the stag outside", absf(seen["keeper"]) < p.foot - 12.0 and seen["guest"] > p.foot + 20.0, seen)
	await h.shot("talk")
	await h.until(func(): return d.journey.shown.any(func(l): return l[1] == "keeper" and str(l[2]).begins_with("I know")), 40.0)
	await h.wait(2.5)
	await h.shot("keeper_speaks")
	var r: Dictionary = await Play.play(h, 60.0, ["parley", "flight", "city", "song", "orbit", "home", "fall"])
	h.check("down to the landing", r["scenes"][-1] == "landing", r["scenes"])
	await h.wait(1.0)
	await h.shot("landed")
