extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t402_chain_beats.gd"

# #402, part two: run t402_chain_beats first. Loads its save (slot 102, five
# chains broken, chain_1 and chain_5 read) in a fresh process: both are still
# played, nothing is queued, no beat opens; the 6th chain plays nothing.


func boot() -> Dictionary:
	return {"load": OUT_SLOT, "boss": false, "beats": true}


func run(h) -> void:
	await h.until(func(): return not SaveGame.currentLoadingSavegame, 20.0)
	if not await setup(h):
		return
	h.check("five chains broken after the load", _EndGame.chains_broken() == 5, _EndGame.state())
	h.check("chain_1 and chain_5 still played", _StoryBeats.has_played("chain_1") and _StoryBeats.has_played("chain_5"), Data.ofOr(StoryBeats.PLAYED, ""))
	h.check("nothing queued", str(Data.ofOr(StoryBeats.QUEUED, "")) == "", Data.ofOr(StoryBeats.QUEUED, ""))
	h.check("no beat opens after the load", await none_opens(h, 5.0), _StoryBeats.instance().open_id)
	await reveal_ocean(h)
	var a: Dictionary = anchors.anchors.filter(func(x): return not x["broken"])[0]
	await look_at(h, a["centre"] + Vector2(-signf(a["side"]) * 70.0, -40.0))
	await hit_break(h, a)
	cool(h)
	h.check("6 chains broken", _EndGame.chains_broken() == 6, _EndGame.state())
	h.check("chain 6: no beat", await none_opens(h, 3.0), _StoryBeats.instance().open_id)
	await h.shot("sixth_no_beat")
