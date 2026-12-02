extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t369_surface.gd"

# #406 + #403: the lava reaches the surface: the breakthrough, the narrator's
# [DRAFT] beat, the boarding window, then (nobody aboard) the lava takes the
# ship and the run is lost. Huge map, seed 12345, the chains broken quietly,
# shaft C dug from the dome down, the keeper waiting in the dome; the rise
# starts 6 rows down. Bursts the breakthrough and the wreck; shots in the
# window (the cracks running toward the ship, the ship shuddering).
#   default        the keeper waits: the window runs out, the wreck, the
#                  [DRAFT] surface card, "[DRAFT] Too Late", the run lost
#   -Extra "--board"  the keeper walks to the hatch in the window and boards
#                  by real input: the doom ending, a won run, no too-late
#   -Extra "--save"   saves slot 106 in the window (t406_reload loads it)

const SurfaceBreach = preload("res://mods-unpacked/flantor-StoryMode/endgame/surface_breach.gd")
static var _SurfaceBreach = SurfaceBreach  # calls go through this: lazy_preload makes const-preload calls slow
const BR = preload("res://mods-unpacked/flantor-StoryMode/data/surface_breach.gd")
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const _S = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var __S = _S  # calls go through this: lazy_preload makes const-preload calls slow
const SAVE_SLOT := 106


func boot() -> Dictionary:
	return {"seed": 12345, "free": true}


# The harness marks every beat played; this one should play.
func unmute_breach_beat() -> void:
	var played: Array = Array(str(Data.ofOr(StoryBeats.PLAYED, "")).split(",", false))
	played.erase(BR.BEAT_ID)
	Data.apply(StoryBeats.PLAYED, ",".join(PackedStringArray(played)))


func run(h) -> void:
	if not await setup(h):
		return
	var k = h.keeper()
	await dig_clean(h, Vector2i(0, 0), Vector2i(1, 40))
	await go_home(h, k)
	unmute_breach_beat()
	var ship = _Ship.find()
	h.check("the ship stands at the dome (free)", ship != null and _Ship.is_landed() and _Ship.phase() == "escape", [_Ship.phase()])
	var sig: Array = []
	rise.dev_start(6.0)
	var got: bool = await h.until(func(): return _SurfaceBreach.find() != null and _SurfaceBreach.phase_now() == "break", 25.0)
	var br = _SurfaceBreach.find()
	h.check("the lava reaches the surface: the breach starts, the run goes on", got and _RisingLava.state() == "breach" and not Level.mode.is_ending() and Level.mode.too_late_shown.is_empty(), [_RisingLava.state(), Level.mode.too_late_shown])
	if br == null:
		return
	br.window_opened.connect(func(s): sig.append(["window_opened", s]))
	br.window_closed.connect(func(w): sig.append(["window_closed", w]))
	br.ship_destroyed.connect(func():
		sig.append(["ship_destroyed"])
		await h.wait(0.4)
		var info: Array = []
		for pc in ship._pieces:
			info.append([pc.global_position.round(), snappedf(pc.global_rotation, 0.01), pc.is_visible_in_tree(), pc.tex != null])
		h.note("the halves after the blast", {"pieces": info, "carrier": ship.carrier.global_position.round(), "line": ship._wreck_line, "events": Ship.events.slice(maxi(0, Ship.events.size() - 3))}))
	br.ship_gone.connect(func(): sig.append(["ship_gone"]))
	await h.burst("breakthrough", 12, 9)
	var id: String = await h.read_beat("time_to_go", 6.0)
	h.check("the narrator's [DRAFT] beat plays", id == BR.BEAT_ID, id)
	var opened: bool = await h.until(func(): return _SurfaceBreach.phase_now() == "window", 3.0)
	var t_open: float = h.now()
	h.check("the beat closed: the boarding window opens (state window, saved)", opened and _RisingLava.state() == "window" and str(Data.ofOr(_RisingLava.STATE_KEY, "")) == "window" and sig.has(["window_opened", BR.WINDOW_S]), [_SurfaceBreach.phase_now(), _RisingLava.state(), sig])
	h.check("in the window the ship can be boarded (escape)", _Ship.phase() == "escape" and _Ship.board_kind() == "doom", [_Ship.phase(), _Ship.board_kind()])
	if __S.has_user_arg("save"):
		SaveGame.saveGame("singleplayer", SAVE_SLOT, true)
		h.note("saved slot %d in the window" % SAVE_SLOT)
	if __S.has_user_arg("board"):
		await _board_in_window(h, k, ship, br, sig)
		return
	await h.wait(BR.WINDOW_S * 0.3)
	await h.shot("window_30pct")
	await h.until(func(): return ship.shudder > 0.3, BR.WINDOW_S)
	await h.shot("window_ship_shudders")
	h.check("over the window's end the ship shudders", ship.shudder > 0.0, ship.shudder)
	var lost: bool = await h.until(func(): return _RisingLava.state() == "surfaced", BR.WINDOW_S)
	var took: float = h.now() - t_open
	h.check("nobody boarded: the window runs out (about WINDOW_S), too late", lost and absf(took - BR.WINDOW_S) < 1.0 and sig.has(["window_closed", "lost"]), [took, sig])
	await h.burst("wreck", 20, 16)
	h.check("the lava takes the ship: the blast breaks it, it sinks", sig.has(["ship_destroyed"]) and ship.mode in ["wreck", "wrecked"] and ship._pieces.size() == 2, [sig, ship.mode, ship._pieces.size()])
	await h.until(func(): return ship.mode == "wrecked", 4.0)
	await h.shot("after_the_wreck")
	h.check("the ship is gone under the lava", ship.mode == "wrecked" and not ship.carrier.visible and sig.has(["ship_gone"]), [ship.mode, sig])
	h.check("too late (surface), the run ending", Level.mode.is_ending() and Level.mode.too_late_shown == ["surface"], Level.mode.too_late_shown)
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
	h.check("the [DRAFT] surface card shows", seen == Endings.TOO_LATE_SURFACE_CARDS, seen)
	await h.until(func(): return Level.stage.endingPanel != null, 20.0)
	await h.wait(3.0)
	var panel = Level.stage.endingPanel
	await h.shot("too_late_end_screen")
	h.check("the end screen reads \"%s\"; the run lost" % Endings.TOO_LATE_TITLE, panel != null and panel.titleLabel.text == Endings.TOO_LATE_TITLE and GameWorld.lost and not GameWorld.won and Level.mode.end_screens == 1, [panel.titleLabel.text if panel != null else "", GameWorld.lost, GameWorld.won])
	h.note("breach events", {"breach": SurfaceBreach.events, "ship": Ship.events.slice(maxi(0, Ship.events.size() - 6))})


# The keeper walks to the hatch in the window and boards by real input.
func _board_in_window(h, k, ship, br, sig: Array) -> void:
	await h.wait(1.5)
	h.down("ui_left")
	var t_end: float = h.now() + 6.0
	while h.now() < t_end and not (ship.can_focus(k) and k.focussedUsable == ship._usable):
		await h.frames(1)
	h.up("ui_left")
	await h.wait(0.2)
	h.check("the hatch has the focus in the window", k.focussedUsable == ship._usable, str(k.focussedUsable))
	h.down("ui_select")
	await h.wait(1.6)
	h.up("ui_select")
	var ending: bool = await h.until(func(): return Level.mode.is_ending(), 5.0)
	h.check("boarding in the window starts the doom ending; the window closes", ending and sig.has(["window_closed", "boarded"]) and br.window_t < BR.WINDOW_S, [ending, sig, br.window_t])
	await h.wait(2.5)
	await h.shot("lift_off_over_the_breach")
	await h.wait(4.0)
	h.check("no wreck, no too-late while it lifts off", ship.mode in ["lifting", "gone"] and Level.mode.too_late_shown.is_empty() and _RisingLava.state() == "window", [ship.mode, Level.mode.too_late_shown, _RisingLava.state()])
	var won: bool = await h.until(func(): return GameWorld.won, 90.0)
	h.check("a won run (the doom ending)", won and not GameWorld.lost and Level.mode.too_late_shown.is_empty(), [GameWorld.won, GameWorld.lost])
	await h.until(func(): return Level.stage.endingPanel != null, 40.0)
	await h.wait(2.0)
	var panel = Level.stage.endingPanel
	await h.shot("doom_end_screen")
	h.check("the end screen reads \"%s\"" % Endings.DOOM_TITLE, panel != null and panel.titleLabel.text == Endings.DOOM_TITLE, panel.titleLabel.text if panel != null else "")
