extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t369_rise.gd"

# #369: the lava reaches the surface with nobody aboard the ship or fighting:
# the "too late" loss. Huge map, seed 12345, the chains broken quietly, shaft
# C dug from the dome down. The keeper waits in the dome (not boarding); the
# rise starts 14 rows down. The warning grows in the dome as it comes up the
# shaft; it reaches the surface: since #406 the breach and the boarding window
# (beats muted here: no beat; t406_breach plays it), then the state
# "surfaced", the moment (the lava takes the ship, #403), the [DRAFT] card,
# the end screen ("[DRAFT] Too Late"),
# the run lost. `-Extra "--board"` (t369_board): the keeper boards the ship
# mid-rise instead: the doom ending, a won run, no too-late, and the lava stops
# where it was once the ending starts.

const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
static var _Ship = Ship  # calls go through this: lazy_preload makes const-preload calls slow


func boot() -> Dictionary:
	return {"seed": 12345, "free": true}


func dome():
	return Level.getDome("team1")


func go_home(h, k) -> void:
	k.teleport(dome().global_position + Vector2(10, -12))
	h.snap_camera(k)
	await h.wait(1.5)


func run(h) -> void:
	if not await setup(h):
		return
	var k = h.keeper()
	await dig_clean(h, Vector2i(0, 0), Vector2i(1, 40))
	await go_home(h, k)
	var ship = _Ship.find()
	h.check("the ship stands at the dome (free)", ship != null and _Ship.is_landed() and _Ship.phase() == "escape", [_Ship.phase()])
	rise.dev_start(14.0)
	var surfaced: Array = []
	rise.surfaced.connect(func(): surfaced.append(true))
	await h.wait(2.0)
	var u0: float = float(rise.closeness.get(k.playerId, 0.0))
	await h.until(func(): return rise.row < 6.0, 20.0)
	var u1: float = float(rise.closeness.get(k.playerId, 0.0))
	h.check("in the dome too, the warning grows as it comes up the shaft", u1 > u0 and u1 > 0.6, [u0, u1])
	await h.shot("lava_under_the_dome")
	if load("res://mods-unpacked/flantor-StoryMode/story.gd").has_user_arg("board"):
		await _board(h, k, ship)
		return
	var got: bool = await h.until(func(): return _RisingLava.state() == "surfaced", 32.0)
	h.check("it reaches the surface: surfaced", got and surfaced == [true] and is_equal_approx(rise.row, float(Flood.SURFACE_ROW)), [_RisingLava.state(), rise.row])
	await h.wait(0.3)
	await h.shot("at_the_surface")
	h.check("nobody boarded or fighting: too late", Level.mode.is_ending() and Level.mode.too_late_shown == ["surface"], Level.mode.too_late_shown)
	await h.burst("the_ground_heaves", 8, 20)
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
	h.check("the surface card shows", seen == Endings.TOO_LATE_SURFACE_CARDS, seen)
	await h.until(func(): return Level.stage.endingPanel != null, 20.0)
	await h.wait(3.0)
	var panel = Level.stage.endingPanel
	await h.shot("too_late_end_screen")
	h.check("the end screen reads \"%s\"" % Endings.TOO_LATE_TITLE, panel != null and panel.titleLabel.text == Endings.TOO_LATE_TITLE, panel.titleLabel.text if panel != null else "")
	h.check("the run is lost, not won; one end screen", GameWorld.lost and not GameWorld.won and Level.mode.end_screens == 1, [GameWorld.lost, GameWorld.won, Level.mode.end_screens])


# Boarding mid-rise: the doom ending wins the run; the lava stops with it.
# #433, the flee ending: every camera on the surface from the lift-off; the
# ship goes, the lava breaks through round the dome, then the tentacles and
# the great eye burst out, then the horror's beat doom_thanks (unmuted here),
# then the end screen "You Saved Yourself" / "You can still hear the screams
# below.". The music is sampled (the "out" stinger, nothing over the horror,
# vanilla's ending music at the end screen).
func _board(h, k, ship) -> void:
	var StoryBeats = load("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
	var played: Array = Array(str(Data.ofOr(StoryBeats.PLAYED, "")).split(",", false))
	played.erase("doom_thanks")
	Data.apply(StoryBeats.PLAYED, ",".join(PackedStringArray(played)))
	var MusicLog = load("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t405_music_log.gd")
	var HorrorRises = load("res://mods-unpacked/flantor-StoryMode/endings/horror_rises.gd")
	var mlog = MusicLog.new()
	mlog.run(h)
	var ed = Level.mode.get_node_or_null("StoryEndings")
	var steps: Array = []
	ed.step.connect(func(s): steps.append([s, snappedf(h.now(), 0.01), HorrorRises.find() != null]))
	h.down("ui_left")
	var t_end: float = h.now() + 6.0
	while h.now() < t_end and not (ship.can_focus(k) and k.focussedUsable == ship._usable):
		await h.frames(1)
	h.up("ui_left")
	await h.wait(0.3)
	h.check("the hatch has the focus mid-rise", k.focussedUsable == ship._usable, str(k.focussedUsable))
	h.down("ui_select")
	await h.wait(1.6)
	h.up("ui_select")
	var ending: bool = await h.until(func(): return Level.mode.is_ending(), 5.0)
	h.check("boarding mid-rise starts the doom ending", ending, Level.mode.is_ending())
	var row_at: float = rise.row
	var t_board: float = h.now()
	await h.shot("boarded_mid_rise")
	h.check("every camera goes to the surface from the lift-off", ed.scene_steps.has("watch"), ed.scene_steps)
	await h.wait(2.2)
	await h.shot("lift_off_seen_from_the_surface")
	await h.wait(1.8)
	h.check("the lava stops where it was once the ending starts", absf(rise.row - row_at) < 0.3 and rise.row > float(Flood.SURFACE_ROW), [row_at, rise.row])
	await h.shot("the_ship_climbs_away")
	var dome_at: Vector2 = dome().global_position
	var cam = Level.viewports.getPlayerCam(k.playerId)
	h.check("the camera is on the surface by the dome", cam != null and cam.global_position.distance_to(dome_at) < 260.0, cam.global_position - dome_at if cam != null else null)
	var broke: bool = await h.until(func(): return ed.last_step == "breach", 10.0)
	h.check("once the ship has gone, the lava breaks through at the surface", broke and ship.mode == "gone" and load("res://mods-unpacked/flantor-StoryMode/endgame/surface_breach.gd").phase_now() == "break", [ed.last_step, ship.mode])
	await h.burst("lava_breaks_through", 10, 9)
	var hr: bool = await h.until(func(): return ed.last_step == "horror", 10.0)
	h.check("then the horror bursts out", hr and HorrorRises.find() != null, ed.last_step)
	var music_at_horror: Dictionary = mlog.sample(h, "the horror rises")
	await h.burst("horror_bursts_out", 16, 10)
	await h.until(func(): return HorrorRises.events.any(func(e): return e["what"] == "eye_open"), 10.0)
	await h.wait(0.15)
	await h.shot("the_great_eye_opens")
	await h.wait(1.4)
	await h.shot("the_horror_looks_at_you")
	var id: String = await h.read_beat("thanks", 12.0)
	var hn = HorrorRises.find()
	h.check("then the horror's beat doom_thanks, after the burst (the eye is open)", id == "doom_thanks" and hn != null and HorrorRises.events.any(func(e): return e["what"] == "risen"), [id, HorrorRises.events])
	var order: Array = steps.map(func(s): return s[0])
	h.check("the ending's steps in order: breach, horror, thanks", order.slice(0, 3) == ["breach", "horror", "thanks"], steps)
	var won: bool = await h.until(func(): return GameWorld.won, 90.0)
	h.check("a won run (the doom ending), no too-late", won and Level.mode.too_late_shown.is_empty() and _RisingLava.state() == "rising", [GameWorld.won, Level.mode.too_late_shown, _RisingLava.state()])
	await h.until(func(): return Level.stage.endingPanel != null, 40.0)
	await h.wait(2.5)
	await h.shot("doom_end_screen")
	mlog.on = false
	var end: Dictionary = mlog.sample(h, "end screen")
	var panel = Level.stage.endingPanel
	var sub = panel.find_child("StorySubtitle", true, false) if panel != null else null
	h.check("the end screen reads \"%s\" / \"%s\"" % [Endings.DOOM_TITLE, Endings.DOOM_SUBTITLE], panel != null and panel.titleLabel.text == Endings.DOOM_TITLE and sub != null and sub.text == Endings.DOOM_SUBTITLE, [panel.titleLabel.text if panel != null else "", sub.text if sub != null else ""])
	# The music: the "out" stinger at boarding, then only the horror's own sounds
	# (no rise loop, no mining music), then vanilla's ending music.
	var s_out: Dictionary = mlog.first(func(s): return s.get("rise_end", "") == "out")
	h.check("music: the \"out\" stinger at boarding", not s_out.is_empty() and float(s_out["t"]) - t_board <= 1.0, [t_board, s_out])
	var rise_loop: bool = music_at_horror.get("layers", {}).get("rise", []).any(func(v): return v != null)
	h.check("music: as the horror rises the rise's loop is gone and no mining music plays", not rise_loop and not bool(music_at_horror.get("mining_music", true)), music_at_horror)
	var t_thanks: float = float(steps[2][1]) if steps.size() > 2 else h.now()
	var mining: Array = mlog.samples.filter(func(s): return float(s["t"]) > t_board and float(s["t"]) < t_thanks and bool(s.get("mining_music", false)))
	h.check("music: no mining music from the lift-off through the horror", mining.is_empty(), mining.slice(0, 3))
	h.check("music: vanilla's ending music at the end screen", bool(end.get("vanilla", {}).get("playing", false)), end)
	h.note("music samples", mlog.samples)
	h.note("horror events", HorrorRises.events)
