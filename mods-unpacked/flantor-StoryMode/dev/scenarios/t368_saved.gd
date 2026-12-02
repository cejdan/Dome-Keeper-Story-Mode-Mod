extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t368_land.gd"

# #368: the ship after the fight (huge map, seed 12345, every chain broken
# quietly: `free`). Velle's body is dead and the final dome battle is on
# (the boss state "finale"): the ship is locked. The tube is folded away,
# the hatch is red, the prompt shows a padlock and the locked line; holding
# the use key buzzes, the keeper says the locked line and nothing boards.
# The final battle won (#435: its end played for real, the director's own
# finale, finished by dev kills, the keeper in the dome's middle): the
# monsters' thanks play out with the ship still locked, the hatch opens (a
# chime), the tube comes out, and with no input every keeper walks to the
# hatch and is taken aboard: the lift-off, the saved ending's cards and the
# end screen "The Planet Is Saved". A won run. (t435_auto_end.gd watches it.)

const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")


func boot() -> Dictionary:
	return {"seed": 12345, "free": true}


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	var ok: bool = await h.until(func(): return _Ship.find() != null and h.keeper() != null, 30.0)
	if not h.check("the run has a ship", ok):
		return
	ship = _Ship.find()
	h.disable_waves()
	await h.until(func(): return ship.mode == "dome", 5.0)
	h.check("every chain broken quietly: the ship stands at the dome from the start", ship.mode == "dome" and _EndGame.is_free(), [ship.mode, _EndGame.state()])
	var k = h.keeper()
	var boss = Level.mode.get_node_or_null("StoryBoss")
	# ---- the final dome battle on: locked
	Data.apply(Story.BOSS_STATE, "finale")
	await h.wait(1.0)
	h.check("during the final dome battle the ship is locked", _Ship.phase() == "locked" and _Ship.board_kind() == "", _Ship.phase())
	h.check("its tube folded away", ship.tube_ext < 0.05, ship.tube_ext)
	await go_home(h, k)
	var got: bool = await walk_to_hatch(h, k)
	h.check("the hatch still takes the keeper's focus (to say it's locked)", got and ship._prompt.visible, [str(k.focussedUsable), ship._prompt.visible])
	await h.shot("locked_prompt")
	h.down("ui_select")
	await h.wait(1.8)
	var lines: Array = h.get_tree().get_nodes_in_group("story-ship-line").map(func(n): return n.get_meta("text"))
	await h.shot("locked_line")
	h.up("ui_select")
	h.check("holding the use key: the keeper says the locked line", lines.has(Endings.SHIP_LOCKED), lines)
	h.check("with the denied buzz", int(Sfx.played.get("ship_denied", 0)) >= 1, Sfx.played)
	h.check("and nothing boards", ship.mode == "dome" and not Level.mode.is_ending() and not _Ship.events.any(func(e): return e["what"] == "board_asked"), [ship.mode, _Ship.events])
	h.check("the host refuses it even if asked", not Level.mode.board_ship(k.playerId), Level.mode.is_ending())
	# ---- the final battle, its end played for real (#435): the keeper stands
	# in the dome's middle, away from the hatch; the battle is finished by dev
	# kills; the eye falls, the monsters come and thank the keeper; from the
	# last kill on nothing is pressed.
	await h.hold("ui_right", 0.5)
	await h.wait(0.5)
	h.check("the keeper is away from the hatch", not ship.can_focus(k), to_local_x(k))
	boss._dev_boss("finale")
	var fin_ok: bool = await h.until(func(): return boss.finale != null and is_instance_valid(boss.finale), 5.0)
	if not h.check("the final battle starts", fin_ok):
		return
	var fin = boss.finale
	var t_kill: float = h.now()
	while not fin.step in ["allies", "thanks", "done"] and h.now() - t_kill < 150.0 and not GameWorld.lost:
		for m in fin.alive:
			if is_instance_valid(m) and not m.dead and not m.invulnerable:
				m.hit("laser", 999999.0, 0.0)
		await h.wait(0.5)
	h.check("the battle is won: the monsters come", fin.step in ["allies", "thanks", "done"], fin.step)
	var w = load("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t435_auto_end.gd").new()
	w.start(h)
	await h.until(func(): return w.thanks_said.size() >= 1, 15.0)
	await h.wait(1.0)
	await h.shot("thanks_1")
	await h.until(func(): return w.thanks_said.size() >= 3, 15.0)
	await h.wait(1.0)
	await h.shot("thanks_3")
	h.check("the ship still locked while they speak", _Director.current() == "finale" and _Ship.phase() == "locked", [_Director.current(), _Ship.phase()])
	await h.until(func(): return _Director.current() == "won", 15.0)
	var home: bool = await h.until(func(): return _Ship.phase() == "home" and ship.tube_ext > 0.95, 4.0)
	h.check("the battle won: the hatch opens, the tube comes out", home, [_Ship.phase(), ship.tube_ext])
	h.check("with a chime", int(Sfx.played.get("ship_ready", 0)) == 1, Sfx.played)
	await h.shot("home_open")
	await w.liftoff_and_saved(h, func(label): return await h.shot(label))


func to_local_x(k) -> float:
	return snappedf(ship.to_local(k.global_position).x - ship.hatch_at.x, 0.1)
