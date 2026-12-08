extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #476 online, client half (with t476_mp_host): the client's own translator
# chambers deal the host's designs, and the translator the host takes out
# wears its chamber's design here too (the spawn message carries no design;
# the client finds the chamber it came from).

const TIMEOUT := 360
const Art = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t476_art.gd")
const TranslatorArt = preload("res://mods-unpacked/flantor-StoryMode/data/translator_art.gd")
static var _TranslatorArt = TranslatorArt  # calls go through this: lazy_preload makes const-preload calls slow


func boot() -> Dictionary:
	return {"netjoin": true}


func run(h) -> void:
	h.check("this is a client", not h.multiplayer.is_server())
	var host_designs = await shared(h, "designs", 60.0)
	await h.wait(1.0)
	var mine: Array = Art.chambers().map(func(c): return c.design)
	h.note("client designs", mine)
	h.check("the client's chambers deal the host's designs", host_designs != null and mine == Array(host_designs), [mine, host_designs])
	var t = await shared(h, "translator", 90.0)
	h.check("the host took a translator", t != null)
	if t == null:
		return
	await h.until(func(): return Art.translators().any(func(d): return d.UID == int(t["uid"])), 10.0)
	var drop = null
	for d in Art.translators():
		if d.UID == int(t["uid"]):
			drop = d
	h.check("the client sees the translator in design %s" % t["design"], drop != null and drop.design == str(t["design"]) and drop.get_node("Sprite2D").texture == _TranslatorArt.icon(drop.design), drop.design if drop else null)
	await h.shot("client_end")
