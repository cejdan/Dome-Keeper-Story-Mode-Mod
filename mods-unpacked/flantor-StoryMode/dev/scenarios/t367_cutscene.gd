extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t368_land.gd"

# #367: the last-chain cutscene, live (huge map, seed 12345, the Engineer).
# Nine chains break quietly; the keeper hovers by the last anchor (the one
# nearest the ship) and the last one breaks by the real tile path. Then:
#   play freezes (the keeper doesn't move with a key held, its heat doesn't
#   change, the wave clock and the lava stop, nothing takes damage); every
#   step in order, shot at each and bursts over the moves (the pan, the pull,
#   the rise, the break-out, the carry, the set-down); the camera pans to the
#   far ship in the backdrop and the far coil pulls it under there, nothing in
#   the foreground (#415); then the ship comes up out of the ground by the dome in the coil,
#   is set down and the coil goes back in; the ship stands at the dome, clean
#   and lit (the beat "last_chain" opens first, before the pan, with the
#   rise's music, #424); the
#   camera pans down to the lair seal (#432): its opening, which waited
#   through the frozen play, plays in the shot (the blue breaks as the camera
#   arrives) and the camera holds on the purple seal (timed shots); then it
#   comes back to the keeper; play resumes with a fresh suit (heat and
#   gas toxin at zero, #416; they were high at the break); done once, live (signal,
#   waiter, Data); the seal stays open in play. Saves slot 67 after it (t367_reload).
# `-Extra "--midsave"`: saves slot 70 in the middle of the carry instead and
# stops there (t367_reload_mid loads it).

const LastChain = preload("res://mods-unpacked/flantor-StoryMode/endgame/last_chain.gd")
static var _LastChain = LastChain  # calls go through this: lazy_preload makes const-preload calls slow
const LairSeal = preload("res://mods-unpacked/flantor-StoryMode/endgame/lair_seal.gd")
static var _LairSeal = LairSeal  # calls go through this: lazy_preload makes const-preload calls slow
const Cut = preload("res://mods-unpacked/flantor-StoryMode/data/last_chain.gd")
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const GasData = preload("res://mods-unpacked/flantor-StoryMode/data/gas.gd")
const BD = preload("res://mods-unpacked/flantor-StoryMode/data/cave_backdrop.gd")
const ShipD = preload("res://mods-unpacked/flantor-StoryMode/data/ship.gd")
const AFTER_SLOT := 67
const MID_SLOT := 70


var cut
var steps_seen: Array = []
var finished: Array = []
var waited: Array = []
var cave := {"fg": 0, "frames": 0, "far_moved": false}
var seal_watch := {"purple_at": -1.0, "return_at": -1.0, "on_view": 0, "frames": 0}


# A shot every `every` s (frozen seconds pass as real ones), labelled with
# the cutscene's step and time: bursts go by frames, too fast here.
func timed_shots(h, label: String, n: int, every: float) -> void:
	for i in n:
		await h.shot("%s_%s_%.2f" % [label, cut.step, cut.total])
		await h.wait(every)


# Every frame of the pan and the pull (#415): the ship never shows in the
# foreground (its carrier), the far ship stays far back.
func _watch_cave() -> void:
	if cut == null or not cut.step in ["hold", "pull"]:
		return
	cave["frames"] += 1
	if ship.carrier.visible:
		cave["fg"] += 1
	if ship.ocean.z_as_relative or ship.ocean.z_index != BD.Z_SHIP or not is_equal_approx(ship._k, ShipD.FAR_SCALE):
		cave["far_moved"] = true


# Every frame of the seal shot (#432): when the seal shows purple, and that
# it is on the view once the camera has arrived.
func _watch_seal(seal) -> void:
	if cut == null or seal == null:
		return
	if cut.step == "seal":
		if seal_watch["purple_at"] < 0.0 and float(seal._vis["tint"]) >= 0.99:
			seal_watch["purple_at"] = cut.total
		if cut.t >= cut._seal_pan_s:
			seal_watch["frames"] += 1
			if seal._on_view:
				seal_watch["on_view"] += 1
	elif cut.step == "return" and seal_watch["return_at"] < 0.0:
		seal_watch["return_at"] = cut.total


func boot() -> Dictionary:
	return {"seed": 12345, "boss": false}


# The last_chain beat may play (every other beat stays muted).
func unmute_cut_beat() -> void:
	var played: Array = Array(str(Data.ofOr(_StoryBeats.PLAYED, "")).split(",", false))
	played.erase(Cut.BEAT_ID)
	Data.apply(_StoryBeats.PLAYED, ",".join(PackedStringArray(played)))


# Every chain but the one nearest the ship, quietly; returns that one.
func break_all_but_last(h) -> Dictionary:
	var home: Vector2 = ship.to_global(ship.ocean_home)
	var list: Array = anchors.anchors.duplicate()
	list.sort_custom(func(x, y): return x["centre"].distance_to(home) > y["centre"].distance_to(home))
	var last: Dictionary = list.pop_back()
	for a in list:
		anchors.dev_break(a["id"], false)
	await h.wait(1.0)
	return last


func run(h) -> void:
	if not await setup(h):
		return
	ship = _Ship.find()
	cut = _LastChain.find()
	if not h.check("the run has a ship and the cutscene", ship != null and cut != null, [ship, cut]):
		return
	unmute_cut_beat()
	cut.step_changed.connect(func(s): steps_seen.append([s, snappedf(cut.total, 0.01)]))
	cut.cutscene_finished.connect(func(l): finished.append(l))
	_LastChain.when_done(func(l): waited.append(l))
	var k = h.keeper()
	await reveal_ocean(h)
	var last: Dictionary = await break_all_but_last(h)
	h.check("nine chains: the ship still in the coil, no cutscene", ship.mode == "ocean" and cut.step == "idle" and not _LastChain.is_done(), [ship.mode, cut.step])
	# The keeper by the last anchor, its camera on it.
	var spot: Dictionary = stand_by(last)
	await h.teleport_tile(spot["cell"])
	cool(h)
	await h.wait(1.0)
	await h.shot("before_last_chain")
	var midsave: bool = _Story.has_user_arg("midsave")
	var seal = _LairSeal.find()
	var k_at: Vector2 = k.global_position
	# A hot, gassed suit when the last chain breaks: fresh when play resumes (#416).
	var gas = Level.map.get_node_or_null("StoryGasField")
	lava.set_heat_of(k, lava.HEAT_MAX * 0.9)
	if gas != null:
		gas.set_toxin_of(k, GasData.TOXIN_MAX * 0.8)
	h.down("ui_left")
	h.get_tree().process_frame.connect(_watch_cave)
	anchors.dev_break(last["id"], true)
	var started: bool = await h.until(func(): return cut.step == "beat", 3.0)
	h.check("the last chain starts the cutscene, at the beat", started and _EndGame.is_free() and ship.mode == "carried", [cut.step, ship.mode])
	# #424: the beat first, before the ship moves, the rise's music in with it.
	var id: String = await h.read_beat("beat", 12.0)
	var music = load(_Story.MOD_DIR + "boss/boss_director.gd").instance().music
	h.check("the beat plays first, the ship not moved yet: last_chain", id == Cut.BEAT_ID and not ship.is_pulled() and ship._pull_t < 0.0, [id, cut.step, ship._pull_t])
	h.check("the rise's music came in with the beat", music.mode == "rise" and music.rise_phase == "on", [music.mode, music.rise_phase])
	await h.until(func(): return cut.step == "hold", 4.0)
	h.check("play freezes", GameWorld.paused, GameWorld.paused)
	var heat0: float = lava.heat_of(k)
	k_at = k.global_position
	var wave0 = Data.ofOr("monsters.wavecooldown", null)
	# The pan to the far ship, then the far coil pulls it under (#415).
	await timed_shots(h, "pan", 9, 0.17)
	await h.until(func(): return cut.step == "pull", 4.0)
	var cam0 = Level.viewports.getPlayerCam(k.playerId)
	var c0: Dictionary = cut._cams[k.playerId]
	var far: Vector2 = ship.far_at()
	var half: Vector2 = cam0.get_viewport_rect().size / cam0.zoom.x * 0.5
	h.check("the camera is on the far ship when the pull starts, zoomed in on it", cam0.global_position.distance_to(c0["hold_end"]) < 2.0 and absf(cam0.zoom.x - float(c0["zf"])) < 0.03 * float(c0["zf"])
		and absf(far.x - cam0.global_position.x) < half.x - 60.0 and absf(far.y - cam0.global_position.y) < half.y - 30.0 and float(c0["zf"]) > float(c0["z0"]),
		{"cam": cam0.global_position, "far": far, "zoom": cam0.zoom.x, "zf": c0["zf"], "z0": c0["z0"], "half": half, "t": cut.total})
	h.check("the ship still in its far coil, still, when the camera gets there", ship.ocean.visible and ship._pull_t >= 0.0 and ship._pull_t < 0.4, [ship.ocean.visible, ship._pull_t])  # 0.4: the shots after the beat run a little late (#424)
	await timed_shots(h, "pull", 16, 0.17)
	await h.until(func(): return cut.step == "rise", 4.0)
	h.check("the pull happened far back: the ship never in the foreground, never brought forward", cave["frames"] > 30 and cave["fg"] == 0 and not cave["far_moved"]
		and _Ship.events.any(func(e): return e["what"] == "pull_under"), cave)
	await h.burst("rise", 10, 8)
	h.check("pulled under: the far coil is gone", ship.is_pulled() and not ship.ocean.visible, [ship.is_pulled(), ship.ocean.visible])
	await h.until(func(): return cut.step == "crack", 8.0)
	await h.wait(0.6)
	await h.shot("crack")
	await h.until(func(): return cut.step == "burst", 4.0)
	await h.burst("burst", 8, 3)
	await h.until(func(): return cut.step == "carry", 4.0)
	await h.wait(0.5)
	if midsave:
		SaveGame.saveGame("singleplayer", MID_SLOT, true)
		await h.wait(1.0)
		h.note("saved slot %d mid-cutscene" % MID_SLOT, {"step": cut.step, "done_key": Data.ofOr(_LastChain.DONE_KEY, null), "state": _EndGame.state()})
		h.check("saved mid-cutscene (the done key says it is playing)", float(Data.ofOr(_LastChain.DONE_KEY, 0.0)) < 0.0, Data.ofOr(_LastChain.DONE_KEY, null))
		h.up("ui_left")
		return
	await h.burst("carry", 10, 6)
	await h.until(func(): return cut.step == "set", 4.0)
	await h.burst("set_down", 6, 4)
	await h.until(func(): return cut.step == "mend", 4.0)
	await h.wait(0.35)
	await h.shot("mend")
	await h.until(func(): return cut.step == "release", 4.0)
	await h.wait(0.5)
	await h.shot("coil_unwinds")
	await h.wait(0.6)
	await h.shot("arm_pulls_back")
	await h.until(func(): return cut.step == "dock", 4.0)
	h.check("the ship stands at the dome, set down live, clean and lit", ship.mode == "dome" and _Ship.is_landed() and not ship._scorched and ship._lights_on
		and _Ship.events.any(func(e): return e["what"] == "landed" and e["live"]), [ship.mode, ship._scorched, ship._lights_on])
	h.check("no coil left on the ship", ship.carrier.get_node_or_null("CutGripBack") == null or ship.carrier.get_node("CutGripBack").is_queued_for_deletion(), ship.carrier.get_children().map(func(c): return c.name))
	await h.wait(0.6)
	await h.shot("docked")
	h.check("frozen all through: the keeper (a key held) and its heat never changed", k.global_position.distance_to(k_at) < 0.5 and is_equal_approx(lava.heat_of(k), heat0) and GameWorld.paused, [k.global_position - k_at, lava.heat_of(k), heat0])
	h.check("the wave clock stopped", Data.ofOr("monsters.wavecooldown", null) == wave0, [wave0, Data.ofOr("monsters.wavecooldown", null)])
	h.check("the seal's opening waits (play is frozen)", seal == null or seal.mode in ["pending", "sealed"], seal.mode if seal != null else null)
	h.up("ui_left")
	# The seal shot (#432): down to the lair seal, its opening, the hold.
	h.get_tree().process_frame.connect(_watch_seal.bind(seal))
	var to_seal: bool = await h.until(func(): return cut.step == "seal", 4.0)
	h.check("after the dock the cameras go down to the seal", to_seal and seal != null and seal.cut_hold, [cut.step, seal.cut_hold if seal != null else null])
	await timed_shots(h, "seal", int(ceil(cut._seal_s / 0.4)) + 1, 0.4)
	await h.until(func(): return cut.step == "return", 4.0)
	var cam_s = Level.viewports.getPlayerCam(k.playerId)
	var shot_seal: Dictionary = {}
	for e in _LastChain.events:
		if e["what"] == "seal_shot":
			shot_seal = e
	var seal_whats: Array = _LairSeal.events.map(func(e): return e["what"])
	h.check("the seal's opening played in the shot, live, once: blue to purple", seal.mode in ["opening", "open"] and seal_whats.count("opening") == 1 and seal_whats.has("break") and seal_whats.has("cutscene_show"), _LairSeal.events)
	var held: float = float(seal_watch["return_at"]) - float(seal_watch["purple_at"])
	h.check("the camera held on the purple seal about %.1f s, the seal on the view all through the hold" % Cut.SEAL_HOLD_S, seal_watch["purple_at"] > 0.0 and held >= Cut.SEAL_HOLD_S - 0.15 and held <= Cut.SEAL_HOLD_S + 0.6
		and seal_watch["frames"] > 20 and seal_watch["on_view"] == seal_watch["frames"], {"held": held, "watch": seal_watch, "shot": shot_seal})
	h.note("seal shot", {"shot": shot_seal, "held": held, "seal_c": cut._seal_c, "cam_at_return": cam_s.global_position})
	await h.wait(cut._ret_s * 0.8)
	await h.shot("return")
	var done: bool = await h.until(func(): return cut.step == "done", 8.0)
	var heat_end: float = lava.heat_of(k)
	var toxin_end: float = gas.toxin_of(k) if gas != null else 0.0
	h.check("a fresh suit when play resumes: heat and toxin at zero (#416)", done and heat0 >= lava.HEAT_MAX * 0.85 and heat_end <= lava.HEAT_MAX * 0.01 and toxin_end <= 0.01 and _LastChain.events.any(func(e): return e["what"] == "fresh_suits"),
		[heat0, heat_end, toxin_end, lava.HEAT_MAX])
	await h.wait(0.3)
	await h.shot("back_on_keeper")
	var cam = Level.viewports.getPlayerCam(k.playerId)
	h.check("the cutscene ends: play resumes, the camera is back on the keeper at its zoom", done and not GameWorld.paused and cam.global_position.distance_to(k.global_position + cam.targetOffset) < 40.0 and is_equal_approx(cam.zoom.x, float(cam.zoomStagePx)),
		[done, GameWorld.paused, cam.global_position - k.global_position, cam.zoom, cam.zoomStagePx])
	h.check("the rise's music plays on into the rise", music.mode == "rise" and music.rise_phase == "on", [music.mode, music.rise_phase])
	var order: Array = steps_seen.map(func(s): return s[0])
	h.check("every step, in order", order == ["beat", "hold", "pull", "rise", "crack", "burst", "carry", "set", "mend", "release", "dock", "seal", "return", "done"], steps_seen)
	h.check("done once, live: the signal, a waiter from before, the Data", finished == [true] and waited == [true] and float(Data.ofOr(_LastChain.DONE_KEY, -1.0)) > 0.0 and _LastChain.is_done(), [finished, waited, Data.ofOr(_LastChain.DONE_KEY, null)])
	var late: Array = []
	_LastChain.when_done(func(l): late.append(l))
	await h.frames(2)
	h.check("a waiter after it is told at once, not live", late == [false], late)
	h.check("with the game's sounds", int(Sfx.played.get("grow", 0)) >= 1 and int(Sfx.played.get("boom", 0)) >= 1 and int(Sfx.played.get("ship_land", 0)) == 1 and int(Sfx.played.get("burrow", 0)) >= 2, Sfx.played)
	h.note("cutscene length (frozen seconds)", {"total": cut.total, "steps": steps_seen, "rise_s": cut._rise_s, "return_s": cut._ret_s})
	await h.hold("ui_up", 1.0)
	await h.shot("play_resumed")
	h.check("the keeper moves again by real input", k.global_position.distance_to(k_at) > 2.0, k.global_position - k_at)
	# The seal, opened in the cutscene (#432), stays open in play.
	if seal != null:
		var ch: Rect2i = Level.map.tileData.get_meta("story_boss_chamber")
		await h.teleport_tile(Vector2i(ch.position.x + ch.size.x / 2, ch.position.y - 3))
		var opened: bool = await h.until(func():
			cool(h)
			return seal.mode == "open", 12.0)
		h.check("the seal is open in play, its opening played once (in the cutscene), live", opened and not seal.cut_hold and _LairSeal.events.filter(func(e): return e["what"] == "opening").size() == 1
			and _LairSeal.events.any(func(e): return e["what"] == "open" and e["live"]), _LairSeal.events)
		await h.shot("seal_opened_after")
	_check_at_dome(h, k)
	SaveGame.saveGame("singleplayer", AFTER_SLOT, true)
	await h.wait(1.5)
	h.note("saved slot %d" % AFTER_SLOT, {"state": _EndGame.state(), "done": Data.ofOr(_LastChain.DONE_KEY, null)})
