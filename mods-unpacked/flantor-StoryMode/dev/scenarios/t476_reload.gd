extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 476, after t476_art (slot 176): the three translator chambers keep
# their designs through a save and reload, open ones still show their last
# frame, and each translator on the ground keeps its own design, also the one
# moved far from its chamber.

const Art = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t476_art.gd")
const TranslatorArt = preload("res://mods-unpacked/flantor-StoryMode/data/translator_art.gd")
static var _TranslatorArt = TranslatorArt  # calls go through this: lazy_preload makes const-preload calls slow


func boot() -> Dictionary:
	return {"load": 176}


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.wait(2.0)
	h.disable_waves()
	var chs: Array = Art.chambers()
	var designs: Array = chs.map(func(c): return c.design)
	h.note("designs", designs)
	h.check("3 chambers, still this seed's deal", chs.size() == 3 and designs == _TranslatorArt.deal().slice(0, 3), [designs, _TranslatorArt.deal()])
	for i in chs.size():
		var ch = chs[i]
		h.check("chamber %d plays its design's sheet after the reload" % (i + 1), Art.frames_ok(ch, ch.design).is_empty(), Art.frames_ok(ch, ch.design))
		var spr: AnimatedSprite2D = ch.get_node("Sprite2D")
		h.check("chamber %d shows the empty frame (used)" % (i + 1), spr.animation == &"empty", [spr.animation, spr.frame])
	var ts: Array = Art.translators()
	var got: Array = ts.map(func(d): return d.design)
	got.sort()
	var want: Array = designs.duplicate()
	want.sort()
	h.note("translators", ts.map(func(d): return {"design": d.design, "x": d.global_position.x, "y": d.global_position.y}))
	h.check("the three translators keep their designs", got == want, [got, want])
	var art_ok: bool = true
	for d in ts:
		art_ok = art_ok and d.get_node("Sprite2D").texture == _TranslatorArt.icon(d.design)
	h.check("each translator wears its design", art_ok)
	if not ts.is_empty():
		ts.sort_custom(func(a, b): return a.global_position.y > b.global_position.y)
		await h.teleport_tile(Level.map.getTileCoord(ts[0].global_position) + Vector2i(-1, 0))
		await h.wait(1.0)
		await h.shot("far_translator")
