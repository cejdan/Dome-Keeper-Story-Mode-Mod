extends "res://mods-unpacked/flantor-StoryMode/dev/mp_scenario.gd"

# #479: client half. Its keeper walks home, then dies in the suit after the
# last chain (RisingLava.lost_in_lava, the real route to the host): "You died"
# shows here while the run goes on; the host's keeper boards, the ship lifts
# off without this keeper, the ending plays here and its end screen is the
# win. Pair: t479_mp_died_host.

const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
static var _Ship = Ship  # calls go through this: lazy_preload makes const-preload calls slow
const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
const Base = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t368_land.gd")
const TIMEOUT := 420


func boot() -> Dictionary:
	return {"netjoin": true}


func run(h) -> void:
	h.check("this is a client", not h.multiplayer.is_server())
	var ready = await shared(h, "ready", 150.0)
	if not h.check("host ready", ready != null):
		return
	var ok: bool = await h.until(func(): return _Ship.find() != null and h.keeper() != null, 30.0)
	if not h.check("client: the ship is built from the host's map facts", ok):
		return
	var ship = _Ship.find()
	h.check("client: in the ocean", ship.mode == "ocean", ship.mode)
	var k = h.keeper()
	var base = Base.new()
	base.ship = ship
	await base.go_home(h, k)
	var landed: bool = await h.until(func(): return ship.mode == "dome", 45.0)
	var whats: Array = _Ship.events.map(func(e): return e["what"])
	h.check("client: the host's last chain plays here live: the cutscene takes the ship, then at the dome", landed and whats.has("free_live") and whats.has("taken")
		and _Ship.events.any(func(e): return e["what"] == "landed" and e["live"]), _Ship.events)
	await shared(h, "landed", 45.0)
	var LastChain = load("res://mods-unpacked/flantor-StoryMode/endgame/last_chain.gd")
	await h.until(func(): return LastChain.is_done() and not GameWorld.paused, 40.0)
	await h.wait(0.5)
	await h.shot("client_ship_at_dome")
	var RL = load("res://mods-unpacked/flantor-StoryMode/endgame/rising_lava.gd")
	h.check("client: the rise's rule is on (a suit death would end the run)", RL.ends_run(), RL.state())
	RL.lost_in_lava(k, "lava")
	var shown: bool = await h.until(func(): return Level.mode.you_died_shown.has(k.playerId), 10.0)
	await h.wait(1.0)
	h.check("client: its keeper died: \"You died\" here, the run goes on, the keeper gone", shown and not Level.mode.is_ending() and not k.visible and k.disabled, [Level.mode.you_died_shown, Level.mode.is_ending(), k.visible])
	await h.shot("client_you_died")
	# A load's view of it: the keeper back, alive, no line; escapedead (Data) makes it dead again.
	var cam0 = Level.viewports.getPlayerCam(k.playerId)
	if cam0 != null and cam0.get_node_or_null("StoryYouDied") != null:
		cam0.get_node("StoryYouDied").free()
	Level.mode._gone.clear()
	Level.mode._dead_seen.clear()
	k.visible = true
	k.disabled = false
	var again: bool = await h.until(func(): return not k.visible and k.disabled and Level.mode.you_died_shown.size() == 2, 4.0)
	h.check("client: as after a load, escapedead makes this keeper dead again, \"You died\" again, no moment", again and Level.mode.too_late_shown.size() == 1, [k.visible, k.disabled, Level.mode.you_died_shown, Level.mode.too_late_shown])
	await h.shot("client_you_died_again")
	var lifting: bool = await h.until(func(): return ship.mode == "lifting", 60.0)
	var lift: Array = _Ship.events.filter(func(e): return e["what"] == "lift_off")
	h.check("client: the host's keeper boards: one lift-off without this keeper", lifting and lift.size() == 1 and lift[0]["player"] != k.playerId and not k.visible, _Ship.events)
	await h.wait(0.5)
	var cam = Level.viewports.getPlayerCam(k.playerId)
	h.check("client: \"You died\" is gone once the ending takes the cameras", cam != null and cam.get_node_or_null("StoryYouDied") == null, cam)
	await h.wait(2.5)
	await h.shot("client_liftoff")
	var gone: bool = await h.until(func(): return ship.mode == "gone", 10.0)
	h.check("client: the ship climbs out of sight", gone, ship.mode)
	# #433: the host's flee scene plays here: the lava breaks through, the horror bursts out.
	var HorrorRises = load("res://mods-unpacked/flantor-StoryMode/endings/horror_rises.gd")
	var risen: bool = await h.until(func(): return HorrorRises.events.any(func(e): return e["what"] == "eye_open"), 30.0)
	await h.wait(1.0)
	await h.shot("client_horror_risen")
	var ed0 = Level.mode.get_node_or_null("StoryEndings")
	h.check("client: the host's scene steps play here (watch, breach, horror)", risen and ed0 != null and ed0.scene_steps == ["watch", "breach", "horror"], ed0.scene_steps if ed0 != null else null)
	var panel: bool = await h.until(func(): return Level.stage.endingPanel != null, 90.0)
	await h.wait(1.0)
	await h.shot("client_end_screen")
	h.check("client: the doom ending's end screen", panel and GameWorld.won and Level.stage.endingPanel.titleLabel.text == Endings.DOOM_TITLE, [GameWorld.won, Level.stage.endingPanel.titleLabel.text if panel else null])
	var ed = Level.mode.get_node_or_null("StoryEndings")
	# (The doom ending's narration cards were cut in #424: none unless the script has some again.)
	h.check("client: the host's cards showed here (none since #424)", ed != null and ed.cards_shown == (0 if Endings.DOOM_CARDS.is_empty() else 1), ed.cards_shown if ed != null else null)
	await shared(h, "done", 30.0)
