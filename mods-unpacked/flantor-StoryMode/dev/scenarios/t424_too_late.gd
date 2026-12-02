extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t369_rise.gd"

# #424 (the user's script pass 3): too late after a suit death. Huge map, seed
# 12345, the chains broken quietly, shaft A dug, the rise started a few rows
# under the keeper (as t369_death). The suit gives out in the lava: since
# #434 the one too-late scene (the camera up to the dome, the lava breaks
# through with no beat or boarding window and takes the ship, the horror
# bursts out, its last lines read page by page, the card, the end screen
# "Too Late" / "Your ship was right there waiting.").

const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
const SurfaceBreach = preload("res://mods-unpacked/flantor-StoryMode/endgame/surface_breach.gd")


func run(h) -> void:
	if not await setup(h):
		return
	var played: Array = Array(str(Data.ofOr(StoryBeats.PLAYED, "")).split(",", false))
	played.erase("too_late_thanks")
	Data.apply(StoryBeats.PLAYED, ",".join(PackedStringArray(played)))
	var k = h.keeper()
	await dig_clean(h, Vector2i(3, 100), Vector2i(4, ceiling))
	await place(h, k, Vector2i(3, 120))
	rise.dev_start(124.5)
	await h.frames(2)
	await wait_until_below(h, k, -0.6, 30.0)
	lava.set_heat_of(k, lava.HEAT_MAX * 0.97)
	var ended: bool = await h.until(func(): return Level.mode.is_ending(), 10.0)
	h.check("the suit gives out: too late (lava)", ended and Level.mode.too_late_shown == ["lava"], Level.mode.too_late_shown)
	# Since #434 the scene is the one too-late scene (t369_death, t406_breach).
	await too_late_scene(h, k, false)
	h.check("no boarding window opened", SurfaceBreach.events.all(func(e): return e["what"] != "window"), SurfaceBreach.events)
