extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 478: Build Communicator, end to end. Not in the shop at the start, nor
# with two translators; the third puts it beside Fill Quota at $20,000. Bought
# by real input in the open shop, in a wave (`-Extra "--wave"`): the shop
# closes, the parley plays at the dome (the keeper inside it), then the flight,
# the walk (the bells ring low to high) and the song (everyone sings the
# keeper's rune) by real input, the village, the company, whose pod comes down
# on land, the fall and the landing on this run's mine, and the run is won on
# "You Stayed"; then Show Mine by real input. `-Extra "--skip"` holds
# through every scene instead (the skip path); `--save` saves slot 78 right
# after the purchase (t478_reload); `--keeper=` and `--chains=N` are the dev boot's.

const TIMEOUT := 900
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t478_play.gd")
const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")
const ID := "team1.storycommunicator"


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage() and Level.stage != null and Level.stage.keeperInputStarted, 30.0)
	if not Story.has_user_arg("wave"):
		h.disable_waves()
	await h.wait(1.0)
	await h.dig_room(Vector2i(-3, 1), Vector2i(3, 22))      # something for Show Mine to show
	h.check("not in the shop at the start", not GameWorld.upgrades.has(ID))
	h.set_inv("money", 19999)
	for n in [1, 2]:
		h.set_inv("translator", n)
		await h.wait(1.2)
		h.check("nor with %d" % n, not GameWorld.upgrades.has(ID))
	h.set_inv("translator", 3)
	h.check("the third translator puts it there", await h.until(func(): return GameWorld.upgrades.has(ID), 4.0))
	h.check("its name and words are the user's", tr("upgrades.storycommunicator.title") == "Build Communicator" and tr("upgrades.storycommunicator.desc") == "Tell the creatures you will stop mining. You're not sure what will happen, or how you'll make it home.")
	h.check("$20,000", GameWorld.upgrades[ID].get("cost", {}) == {"money": 20000}, GameWorld.upgrades[ID].get("cost", {}))
	h.check("$19,999 isn't enough", not await h.buy("storycommunicator"))
	h.check("and nothing starts", PactDirector.find().state == "")
	h.set_inv("money", 20500)
	if Story.has_user_arg("wave"):
		GameWorld.runStarted = true
		h.enable_waves()
		Data.apply("team1.monsters.wavedelay", 0)
		Data.apply("team1.monsters.wavecooldown", 2)
		h.check("a wave is on", await h.until(func(): return get_monsters().size() > 0, 60.0))
		await h.wait(4.0)
	Level.stage.startUpgradesInput(h.keeper())
	await h.wait(1.5)
	await _focus(h)
	await h.shot("shop")
	await h.press("ui_select")
	h.check("bought by key", await h.until(func(): return GameWorld.boughtUpgrades.has(ID), 3.0))
	if not GameWorld.boughtUpgrades.has(ID):
		await h.buy("storycommunicator")
	if Story.has_user_arg("save"):
		await h.wait(0.3)
		SaveGame.saveGame("singleplayer", 78, true)
	if Story.has_user_arg("wave"):
		await h.burst("ghosts", 8, 14)
	var all: Array = ["parley", "flight", "city", "song", "orbit", "home", "fall", "landing"]
	var r: Dictionary = await Play.play(h, float(Story.user_arg("every", "4")), all if Story.has_user_arg("skip") else [])
	h.note("played", r)
	h.check("every scene played in order", r["scenes"] == all, r["scenes"])
	if not Story.has_user_arg("skip"):
		h.check("every line was shown", r["shown"].size() >= Pact.CALL.size() + Pact.PARLEY_A.size() + Pact.PARLEY_B.size() + Pact.PARLEY_C.size() + Pact.FLIGHT_LINES.size() + Pact.COMPANY_LINES.size() + Pact.HOME_A.size() + 12, r["shown"].size())
		# (the walk's hint only comes up for a player who stands still)
		h.check("the song's hint, and no drill to lay down", Pact.SING_HINT in r["hints"] and r["hints"].all(func(x): return x in [Pact.WALK_HINT, Pact.SING_HINT]), r["hints"])
		var rung: Array = r["music"].filter(func(m): return str(m).begins_with("bell"))
		h.check("the seven bells, low to high", rung.slice(0, 7) == ["bell00", "bell10", "bell20", "bell30", "bell40", "bell50", "bell60"], rung)
		_check_runes(h, r["sung"])
		var cm: Dictionary = _times(r["marks"]["city"])
		h.check("the little one follows before they speak of it", cm.has("hatch") and cm.has("nest") and cm["nest"] - cm["hatch"] > 2.2, cm)
	if not Story.has_user_arg("skip"):
		var mk: Dictionary = _times(r["marks"].get("orbit", []))
		h.check("the company says so first, then sends the pod", mk.has("sent") and mk.has("pod") and float(mk["sent"]) > float(mk["company"]) + 2.4 * Pact.COMPANY_LINES.size(), mk)
	h.check("the pod comes down on land", _on_land(), "scene_orbit.gd LAND")
	h.check("the end screen comes", await h.until(func(): return Level.stage.endingPanel != null, 20.0))
	await h.wait(2.5)
	await h.shot("end")
	if Level.stage.endingPanel != null:
		h.check("You Stayed", Level.stage.endingPanel.titleLabel.text == Pact.TITLE, Level.stage.endingPanel.titleLabel.text)
	h.check("a won run, one end screen", GameWorld.won and not GameWorld.lost and Level.mode.end_screens == 1)
	var d = PactDirector.find()
	h.check("the new dome stands behind it", not d.journey.pic.visible and d.landing != null and d.landing.landed and Level.getDome("team1").visible)
	var kp: Vector2 = Level.getDome("team1").getKeeperPosition()
	h.check("the team is in the new dome (#486 notes 3)", Keepers.getAll().all(func(k): return k.visible and k.global_position.distance_to(kp) < 48.0), Keepers.getAll().map(func(k): return [k.visible, k.global_position - kp]))
	await h.wait(14.0)
	h.check("then vanilla's ending music", await h.until(func(): return Audio.isMusicPlaying(), 45.0))
	var ms: Dictionary = load("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t398_win_music.gd").music_state(h.keeper().techId)
	h.check("the keeper's own win music", ms["own"], [ms, h.keeper().techId])
	await h.shot("end_later")
	await show_mine(h)


# marks ([what, when], ...) by name, the first of each.
static func _times(marks: Array) -> Dictionary:
	var out: Dictionary = {}
	for m: Array in marks:
		if not out.has(m[0]):
			out[m[0]] = float(m[1])
	return out


# Every creature's rune is the one the keeper sang at that place in the line.
func _check_runes(h, sung: Array) -> void:
	var want: Array = []
	for line: Array in Pact.TUNE:
		want.append(line.map(func(n): return Pact.NOTE_RUNE[n]))
	var lines: Array = []            # per line: [the keeper's, the creatures' in order]
	for s: Array in sung:
		if s[0] == "keeper":
			if lines.is_empty() or lines[-1][0].size() == 4:
				lines.append([[], []])
			lines[-1][0].append(s[1])
		elif lines[-1][1].is_empty() or lines[-1][1][-1] != s[1]:
			lines[-1][1].append(s[1])
	h.check("the city answers with the keeper's own runes", lines.size() == 4 and lines.map(func(l): return l[0]) == want and lines.map(func(l): return l[1]) == want, lines)


# Where the pod lands, through the globe shader's own turn of the planet: on
# land whether the company's lines were read out or hurried through.
func _on_land() -> bool:
	var Orbit = load(Story.MOD_DIR + "pact/scene_orbit.gd")
	var g: float = Orbit.GLOBE
	var q: Vector2 = (Orbit.LAND * g - Vector2(g, g) / 2.0) / (g * 0.46)
	var z: float = sqrt(1.0 - q.length_squared())
	var n := Vector3(q.x, q.y * 0.94 - z * 0.34, q.y * 0.34 + z * 0.94)
	var img: Image = load(Story.MOD_DIR + "util/assets.gd").tex(Orbit.ART + "globe.png").get_image()
	for at: float in [34.0, 38.0, Pact.ORBIT_S]:
		var turn: float = 0.985 + at / Pact.ORBIT_S * 0.10
		var uv := Vector2(fposmod(atan2(n.x, n.z) / TAU + 0.5 + turn, 1.0), 0.5 + asin(n.y) / PI)
		for dx in range(-6, 7, 3):
			for dy in range(-6, 7, 3):
				var c: Color = img.get_pixel(posmod(int(uv.x * 512.0) + dx, 512), clampi(int(uv.y * 256.0) + dy, 0, 255))
				if c.b >= c.r:
					return false
	return true


# Vanilla's Show Mine view from the end screen, by real input: the same mine.
static func show_mine(h) -> void:
	var panel = Level.stage.endingPanel
	if not h.check("Show Mine is offered", panel != null and panel.mineViewButton.visible):
		return
	panel.focusMineViewButton()
	await h.wait(0.3)
	await h.press("ui_accept")
	h.check("it opens", await h.until(func(): return not panel.visible, 3.0))
	await h.wait(1.0)
	await h.shot("mine_view")
	var cam = InputSystem.getCamera()
	var from: Vector2 = cam.global_position
	await h.hold("ui_down", 0.9)
	await h.wait(0.3)
	h.check("and scrolls down the mine", cam.global_position.y - from.y > 60.0, cam.global_position - from)
	h.check("which is there to see", Level.map.tiles_node.visible)
	await h.shot("mine_view_down")


func get_monsters() -> Array:
	return Engine.get_main_loop().get_nodes_in_group("team1-monster")


# Opens on the entry: focuses its panel the way the cursor would.
func _focus(h) -> void:
	var pop = null
	for n in Engine.get_main_loop().root.find_children("*", "", true, false):
		if n.get_script() != null and n.has_method("updateCostLabels"):
			pop = n
	if pop == null:
		return
	for p in pop.find_children("*", "", true, false):
		if "techId" in p and str(p.techId) == ID:
			h.note("panel", p.get_path())
			if p is Control:
				p.grab_focus()
	await h.wait(0.6)
