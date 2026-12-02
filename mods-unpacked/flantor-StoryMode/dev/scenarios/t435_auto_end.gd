extends RefCounted

# #435 helper (not a scenario): watches the way home end the run on its own.
# The final battle won, nobody presses anything: the monsters' thanks play
# out, the hatch opens, every keeper is taken aboard, the ship lifts off, the
# saved ending's cards, the end screen. Used by t368_saved, t363_full_run /
# t363_reload (--slot=84) and t230_mp_boss_finale_host / _client.
#
#   var w = load(".../t435_auto_end.gd").new()
#   w.start(h)                    # from the battle's end (or the load) on
#   await w.liftoff_and_saved(h, shot)   # shot: Callable(label) -> awaitable
#   w.timeline                    # [[seconds since start, what], ...]
#
# Checks made: nobody asked to board; every thanks line was said and gone
# before the lift-off (when `thanks` is true); no plea line on screen when it
# lifted; the run waited a moment at `won` with the hatch open; every keeper
# faded aboard; the ship gone; the saved cards; the end screen; a won run.

const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
const BossText = preload("res://mods-unpacked/flantor-StoryMode/data/boss_text.gd")

var timeline: Array = []
var t0: float = 0.0
var _h
var _seen: Dictionary = {}
var thanks_said: Array = []      # [seconds, line]
var plea_gone_t: float = -1.0
var pleas_at_lift: int = -1
var won_t: float = -1.0
var home_t: float = -1.0
var lift_t: float = -1.0
var gone_t: float = -1.0
var ending_t: float = -1.0       # when the ending began (play stops a few frames before the lift)
var hatch_x: float = 0.0
var keeper_x: Dictionary = {}    # playerId -> x when the lift-off started
var _pd


func start(h) -> void:
	_h = h
	t0 = h.now()
	_pd = load("res://mods-unpacked/flantor-StoryMode/pleas/plea_director.gd").instance()
	h.get_tree().process_frame.connect(_tick)
	mark("watching")


func mark(what: String) -> void:
	timeline.append([snappedf(_h.now() - t0, 0.01), what])


func _tick() -> void:
	if _h == null:
		return
	var now: float = _h.now() - t0
	if _pd != null:
		for e: Dictionary in _pd.shown:
			if BossText.THANKS.has(e["line"]) and not _seen.has(e["line"]):
				_seen[e["line"]] = true
				thanks_said.append([snappedf(now, 0.01), e["line"]])
				mark("thanks line %d said" % thanks_said.size())
	var pleas: int = _h.get_tree().get_nodes_in_group("story-plea").size()
	if pleas > 0:
		plea_gone_t = -1.0
	elif plea_gone_t < 0.0 and not thanks_said.is_empty():
		plea_gone_t = now
		mark("no line on screen")
	if won_t < 0.0 and Director.current() == "won":
		won_t = now
		mark("boss state won")
	var ship = Ship.find()
	if ship == null:
		return
	if home_t < 0.0 and Ship.phase() == "home" and ship.tube_ext > 0.95:
		home_t = now
		mark("hatch open, tube out")
	if lift_t < 0.0 and ship.mode == "lifting":
		lift_t = now
		pleas_at_lift = pleas
		hatch_x = ship.to_global(ship.hatch_at).x
		for k in Keepers.getAll():
			if is_instance_valid(k):
				keeper_x[k.playerId] = k.global_position.x
		mark("lift-off (no input)")
	if ending_t < 0.0 and Level.mode != null and Level.mode.is_ending():
		ending_t = now
		mark("ending begins (play stops)")
	if gone_t < 0.0 and ship.mode == "gone":
		gone_t = now
		mark("ship gone")


func stop() -> void:
	if _h != null and _h.get_tree().process_frame.is_connected(_tick):
		_h.get_tree().process_frame.disconnect(_tick)


# From the battle won (or the load) to the end screen. `thanks`: the thanks
# are expected in this run (false after a load in the won state).
func liftoff_and_saved(h, shot: Callable, thanks: bool = true) -> void:
	var ship = Ship.find()
	var lifting: bool = await h.until(func(): return ship.mode == "lifting", 60.0)
	h.check("the ship lifts off on its own (no input after the win)", lifting, [ship.mode, Ship.phase(), Director.current()])
	h.check("nobody asked to board", not Ship.events.any(func(e): return e["what"] == "board_asked"), Ship.events)
	if thanks:
		h.check("every thanks line was said before the lift-off", thanks_said.size() == BossText.THANKS.size() and thanks_said.all(func(e): return e[0] <= lift_t),
			{"said": thanks_said, "lift": lift_t})
	h.check("no line on screen when it lifts (none cut off)", pleas_at_lift == 0, {"pleas": pleas_at_lift, "lines gone": plea_gone_t, "lift": lift_t})
	h.check("the run waited at `won` with the hatch open first", won_t >= 0.0 and home_t >= 0.0 and lift_t - won_t >= 1.5 and ending_t >= 0.0 and lift_t - ending_t < 0.5,
		{"won": won_t, "home": home_t, "ending": ending_t, "lift": lift_t})
	await h.wait(0.6)
	await shot.call("auto_walk")
	await h.wait(1.0)
	await shot.call("auto_aboard")
	await h.until(func(): return ship._lift_t >= ship._walk_s + 3.0, 10.0)
	await shot.call("auto_liftoff")
	var gone: bool = await h.until(func(): return ship.mode == "gone", 12.0)
	var alphas: Dictionary = {}
	for k in Keepers.getAll():
		if is_instance_valid(k):
			alphas[k.playerId] = snappedf(k.modulate.a, 0.01)
	h.check("the ship is gone with every keeper aboard (each faded out)", gone and alphas.values().all(func(a): return a <= 0.02), alphas)
	h.note("keepers at the lift-off vs the hatch", {"hatch x": hatch_x, "keepers x": keeper_x})
	var ed = Level.mode.get_node_or_null("StoryEndings")
	await h.until(func(): return ed != null and ed.last_step == "cards", 8.0)
	mark("saved cards")
	if Network.is_client():
		# A client's cards follow the host's.
		await h.wait(2.0)
		await shot.call("auto_card")
	else:
		var seen: Array = []
		var t_end: float = h.now() + 50.0
		while h.now() < t_end and ed.last_step == "cards":
			var box = h.beat_box()
			if box != null and box.get("cards") != null and box.current_card() != "" and not seen.has(box.current_card()):
				await h.wait(1.0)
				seen.append(box.current_card())
				if seen.size() == 1:
					await shot.call("auto_card")
			await h.wait(0.2)
		h.check("the saved ending's cards", seen == Endings.SAVED_CARDS, seen)
	await h.until(func(): return Level.stage.endingPanel != null, 120.0)
	mark("end screen")
	await h.wait(3.0)
	var panel = Level.stage.endingPanel
	await shot.call("auto_end_screen")
	h.check("the end screen reads \"%s\"; the run is won" % Endings.SAVED_TITLE, panel != null and panel.titleLabel.text == Endings.SAVED_TITLE and GameWorld.won,
		panel.titleLabel.text if panel != null else null)
	stop()
	h.note("#435 timeline (s from the start of the watch)", timeline)
