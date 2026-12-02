extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t369_rise.gd"

# #424 (the user's script pass 3): too late after a suit death. Huge map, seed
# 12345, the chains broken quietly, shaft A dug, the rise started a few rows
# under the keeper (as t369_death). The suit gives out in the lava: the death
# card, then the camera eases up to the dome where the lava breaks through at
# the surface (no beat, no boarding window: the run is lost), then the
# horror's last lines (too_late_thanks, read page by page), then the end screen
# "Too Late" / "Your ship was right there waiting.".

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
	var ed = Level.mode.get_node_or_null("StoryEndings")
	await h.until(func(): return ed.playing == "too_late" and ed.last_step == "cards", 15.0)
	var seen: Array = []
	var t_end: float = h.now() + 30.0
	while h.now() < t_end and ed.last_step == "cards":
		var box = h.beat_box()
		if box != null and box.get("cards") != null and box.current_card() != "" and not seen.has(box.current_card()):
			await h.wait(1.2)
			seen.append(box.current_card())
			await h.shot("card_%d" % seen.size())
		await h.wait(0.2)
	h.check("the death card shows", seen == Endings.TOO_LATE_DEATH_CARDS, seen)
	h.check("then the surface step", ed.last_step == "surface", ed.last_step)
	var cam = Level.viewports.getPlayerCam(k.playerId)
	var dome = Level.getDome("team1")
	await h.wait(0.6)
	await h.shot("pan_mid")
	await h.wait(1.4)
	await h.shot("at_the_dome")
	var off: float = cam.global_position.distance_to(dome.global_position) if cam != null and dome != null else INF
	h.check("the camera is up at the dome", off < 200.0, off)
	h.check("the lava breaks through at the surface", SurfaceBreach.phase_now() == "break", SurfaceBreach.phase_now())
	await h.burst("breakthrough", 8, 6)
	var id: String = await h.read_beat("thanks", 10.0)
	h.check("the horror's last lines play", id == "too_late_thanks", id)
	h.check("no boarding window opened", SurfaceBreach.events.all(func(e): return e["what"] != "window"), SurfaceBreach.events)
	await h.until(func(): return Level.stage.endingPanel != null, 20.0)
	await h.wait(3.0)
	var panel = Level.stage.endingPanel
	await h.shot("too_late_end_screen")
	var sub = panel.find_child("StorySubtitle", true, false) if panel != null else null
	h.check("the end screen reads \"%s\" / \"%s\"" % [Endings.TOO_LATE_TITLE, Endings.TOO_LATE_SUBTITLE], panel != null and panel.titleLabel.text == Endings.TOO_LATE_TITLE and sub != null and sub.text == Endings.TOO_LATE_SUBTITLE, [panel.titleLabel.text if panel != null else "", sub.text if sub != null else ""])
	h.check("the run lost, one end screen", GameWorld.lost and not GameWorld.won and Level.mode.end_screens == 1, [GameWorld.lost, Level.mode.end_screens])
