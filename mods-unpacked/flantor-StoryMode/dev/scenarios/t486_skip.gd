extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 486: skipping parts of Fill Quota's ending by real input (hold the
# use key) leaves none of their vanilla music behind: the collection's
# hauler song is gone in the ascent, the station's speaker and tank themes
# are gone in the launch (before, they played on until the pod dropped).

const TIMEOUT := 300
const QuotaDirector = preload("res://mods-unpacked/flantor-StoryMode/quota/quota_director.gd")


func boot() -> Dictionary:
	return {"seed": 12345}


func _skip(h) -> void:
	h.down("ui_select")
	await h.wait(2.0)
	h.up("ui_select")


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.wait(1.0)
	h.disable_waves()
	var q = Level.mode.get_node("StoryQuota")
	q.begin("", "")
	await h.until(func(): return q.collect != null and is_instance_valid(q.collect) and q.collect.step == "beam", 60.0)
	await h.wait(1.0)
	h.check("the hauler's song plays at the beam", q.music.vhas("hauler"), q.music._v.keys())
	await h.shot("collect_beam")
	await _skip(h)
	var jn = q.journey
	await h.until(func(): return jn.scene_name == "ascent", 20.0)
	await h.wait(1.5)
	await h.shot("ascent")
	h.check("the collection skipped: the dome is gone", not Level.getDome("team1").visible, null)
	h.check("the collection skipped: no hauler song in the ascent", not q.music.vhas("hauler"), q.music._v.keys())
	await h.until(func(): return jn.scene_name == "station" and jn.scene != null and jn.scene.step == "walk", 90.0)
	await h.wait(2.0)
	h.check("the station's speaker plays", q.music.vhas("pa") and q.music.vhas("tank0"), q.music._v.keys())
	await h.shot("station")
	await _skip(h)
	await h.until(func(): return jn.scene_name == "launch", 20.0)
	await h.wait(2.0)
	await h.shot("launch")
	var left: Array = q.music._v.keys().filter(func(k): return k == "pa" or str(k).begins_with("tank"))
	h.check("the station skipped: its music is gone in the launch", left.is_empty(), q.music._v.keys())
