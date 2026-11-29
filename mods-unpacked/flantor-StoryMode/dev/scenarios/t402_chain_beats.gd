extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t365_anchors.gd"

# #402: the chain beats. Huge map, seed 12345, the Engineer; every other beat
# marked played. The first chain breaks with the keeper beside it in the lava
# ocean: its beat (chain_1) waits a moment (data/anchors.gd BEAT_HOLD_S) so the
# break lands, then opens and pauses the game (the keeper's heat doesn't climb
# while it is open). Chains 2..4 play nothing; the 5th plays chain_5. Nothing
# is left queued. Saves slot 102 for t402_reload (no replay after a load).
# The 10th chain's beat is the last-chain cutscene's own (`last_chain`); see
# t367_cutscene -Extra "--midsave" -> t367_reload -Extra "--slot=70" to read it.
# Shots: each beat's pages, the break before the box.

const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const BeatData = preload("res://mods-unpacked/flantor-StoryMode/data/beats.gd")

const OUT_SLOT := 102
const OURS := ["chain_1", "chain_5", "last_chain"]


func boot() -> Dictionary:
	return {"seed": 12345, "boss": false, "beats": true}


# Every beat but ours played, nothing queued: only the chain beats can open.
func mute_others() -> void:
	var ids: PackedStringArray = []
	for b: Dictionary in BeatData.BEATS + load("res://mods-unpacked/flantor-StoryMode/data/logs.gd").LOGS:
		if not OURS.has(b["id"]):
			ids.append(b["id"])
	ids.append("keeper_welcome")
	Data.apply(StoryBeats.PLAYED, ",".join(ids))
	Data.apply(StoryBeats.QUEUED, "")


# Waits `sec` and says whether any beat opened meanwhile.
func none_opens(h, sec: float) -> bool:
	var t0: float = h.now()
	while h.now() - t0 < sec:
		if _StoryBeats.is_open():
			return false
		await h.frames(1)
	return true


func run(h) -> void:
	mute_others()
	if not await setup(h):
		return
	mute_others()
	await h.wait(0.5)
	h.check("no beat open at the start", not _StoryBeats.is_open(), _StoryBeats.instance().open_id)
	h.check("chain:1 and chain:5 carry a beat, chain:10 none", BeatData.ids_for("chain:1") == ["chain_1"] and BeatData.ids_for("chain:5") == ["chain_5"] and BeatData.ids_for("chain:10").is_empty(), [BeatData.ids_for("chain:1"), BeatData.ids_for("chain:5"), BeatData.ids_for("chain:10")])
	var last_lines: Array = BeatData.by_id("last_chain").get("lines", [])
	h.check("the last chain's beat says the lava is rising", last_lines.any(func(l): return str(l).to_lower().contains("lava is rising")), last_lines)
	await reveal_ocean(h)
	# 1. The lowest anchor of tentacle 0, the keeper beside it in the lava.
	var low: Array = anchors.anchors.duplicate()
	low.sort_custom(func(x, y): return x["centre"].y > y["centre"].y)
	var first: Dictionary = low.filter(func(x): return x["tentacle"] == 0)[0]
	var spot: Dictionary = stand_by(first)
	h.check("an open cell beside the first anchor", not spot.is_empty(), first["cell"])
	if spot.is_empty():
		return
	var k = h.keeper()
	await h.teleport_tile(spot["cell"])
	tents.refresh_near()
	h.snap_camera()
	cool(h)
	await h.wait(0.4)
	await hit_break(h, first)
	var t_break: float = h.now()
	h.check("1 chain broken", _EndGame.chains_broken() == 1, _EndGame.state())
	h.check("chain_1 is queued at the break", str(Data.ofOr(StoryBeats.QUEUED, "")).contains("chain_1"), Data.ofOr(StoryBeats.QUEUED, ""))
	await h.shot("first_break")
	var opened: bool = await h.until(func(): return _StoryBeats.is_open(), 6.0)
	var waited: float = h.now() - t_break
	h.check("chain_1 opens after a moment for the break (%.1f s)" % waited, opened and _StoryBeats.instance().open_id == "chain_1" and waited >= 0.8, [waited, _StoryBeats.instance().open_id])
	var in_lava: bool = lava != null and lava.keeper_in_lava(k)
	var heat0: float = lava.heat_of(k) if lava != null else 0.0
	await h.wait(1.5)
	var heat1: float = lava.heat_of(k) if lava != null else 0.0
	h.note("keeper at chain_1", {"in lava": in_lava, "heat at open": heat0, "1.5 s later": heat1})
	h.check("the game is paused under the box; the heat holds", GameWorld.paused and is_equal_approx(heat0, heat1), [GameWorld.paused, heat0, heat1])
	var id: String = await h.read_beat("chain_1", 3.0)
	h.check("chain_1 read and closed", id == "chain_1" and not _StoryBeats.is_open() and _StoryBeats.has_played("chain_1"), id)
	await h.wait(0.5)
	h.check("play resumes after the beat", not GameWorld.paused, GameWorld.paused)
	cool(h)
	# 2..4: nothing plays.
	var rest: Array = anchors.anchors.filter(func(x): return not x["broken"])
	for i in 3:
		await hit_break(h, rest[i])
		cool(h)
		h.check("chain %d: no beat" % (i + 2), await none_opens(h, 2.5), _StoryBeats.instance().open_id)
		cool(h)
	# 5: chain_5.
	var fifth: Dictionary = rest[3]
	await look_at(h, fifth["centre"] + Vector2(-signf(fifth["side"]) * 70.0, -40.0))
	await hit_break(h, fifth)
	h.check("5 chains broken", _EndGame.chains_broken() == 5, _EndGame.state())
	id = await h.read_beat("chain_5", 6.0)
	h.check("chain_5 plays at the fifth chain", id == "chain_5" and _StoryBeats.has_played("chain_5"), id)
	cool(h)
	h.check("nothing left queued", str(Data.ofOr(StoryBeats.QUEUED, "")) == "", Data.ofOr(StoryBeats.QUEUED, ""))
	h.check("the last chain's beat not played yet", not _StoryBeats.has_played("last_chain"))
	await SaveGame.saveGame("singleplayer", OUT_SLOT, true)
	await h.wait(1.0)
	h.note("saved slot %d" % OUT_SLOT, _EndGame.state())
