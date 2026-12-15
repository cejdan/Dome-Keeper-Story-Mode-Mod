extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 489: the stuck check, step by step on one run (huge, seed 12345).
#   1. A whole map at $0: counted, not stuck (and what a count costs on Huge).
#   2. $200 in the bank: the cheap test stops it, no count.
#   3. $150 + $60 of minerals lying in the mine: owned $210, not stuck.
#   4. $0, $240 of iron left in the map and the Iron Tree cave's grown gold:
#      over $250 with the fruit, so not stuck (a grown mineral counts).
#   5. The fruit taken, a wave on: mining one more iron tile (the event) makes
#      the team stuck, but the delivery waits for the wave's end; once it ends
#      the delivery starts, the wave timer holds still through it and runs on
#      after.

const Credit = preload("res://mods-unpacked/flantor-StoryMode/credit/credit.gd")
static var _Credit = Credit  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")
const DevCredit = preload("res://mods-unpacked/flantor-StoryMode/dev/dev_credit.gd")
static var _DevCredit = DevCredit  # calls go through this: lazy_preload makes const-preload calls slow

const MONEY := "team1.inventory.money"
const COOLDOWN := "team1.monsters.waveCooldown"
const WAVE := "team1.monsters.wavepresent"


func boot() -> Dictionary:
	return {"seed": 12345}


func _tree_cave():
	for n in Level.map.find_children("*", "", true, false):
		if n.scene_file_path.ends_with("IronTreeCave.tscn"):
			return n
	return null


func _fruits(cave) -> Array:
	var out: Array = []
	for i in range(1, 6):
		var f = cave.get_node_or_null("%Iron" + str(i))
		if f != null:
			out.append(f)
	return out


func run(h) -> void:
	h.disable_waves()
	await h.wait(1.0)
	var credit = _Credit.instance()
	h.check("armed on a new run", _Credit.armed and _Credit.state() == "")

	# 1. The whole map.
	Data.apply(MONEY, 0)
	var counted: bool = await h.until(func(): return credit.counts >= 1, CreditData.COUNT_EVERY_S + 2.0)
	h.check("a whole map at $0: counted, not stuck", counted and credit.verdicts.is_empty() and int(credit.last_count.get("unmined", 0)) > CreditData.STUCK_AT, credit.last_count)
	var us: Array = []
	for i in 15:
		us.append(int(_Credit.count()["usec"]))
		await h.frames(1)
	us.sort()
	h.note("count cost, whole huge map (usec)", {"median": us[7], "max": us[14], "all": us})

	# 2. $200 in the bank.
	var counts0: int = credit.counts
	var stops0: int = credit.cheap_stops
	var left: Dictionary = _DevCredit.farm_out(200, 24)
	h.note("farmed out but 24 iron tiles", left)
	await h.wait(CreditData.COUNT_EVERY_S + 1.0)
	h.check("$200 in the bank: the cheap test stops it, no count", credit.counts == counts0 and credit.cheap_stops > stops0 and _Credit.state() == "", {"counts": credit.counts, "stops": credit.cheap_stops})
	us.clear()
	for i in 15:
		us.append(int(_Credit.count()["usec"]))
		await h.frames(1)
	us.sort()
	h.note("count cost, farmed out (usec)", {"median": us[7], "max": us[14]})

	# 3. $150 + $60 lying in the mine.
	await h.dig_room(Vector2i(6, 6), Vector2i(9, 7))
	var at: Vector2 = Level.map.getTilePos(Vector2(7, 7))
	for i in 6:
		Level.drops.network_spawn({"type": "gold", "position": at + Vector2(i * 4 - 10, 0), "impulse": Vector2.ZERO})
	await h.frames(10)
	counts0 = credit.counts
	Data.apply(MONEY, 150)
	await h.until(func(): return credit.counts > counts0, CreditData.COUNT_EVERY_S + 2.0)
	h.check("$150 + $60 of loose gold: owned $210, not stuck", credit.counts > counts0 and int(credit.last_count["loose"]) == 60 and int(credit.last_count["owned"]) == 210 and _Credit.state() == "", credit.last_count)

	# 4. The tree cave's gold.
	var cave = _tree_cave()
	if cave == null:
		cave = Data.CAVE_SCENES["iron"].instantiate()
		cave.updateUsedTileCoords()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		Level.map.addCave(rng, cave, 1, 6)
		h.note("placed an Iron Tree cave", cave.coord)
	var fruits: Array = _fruits(cave)
	var grown_now: int = int(_Credit.count()["grown"])
	h.check("the tree cave's fruit counts as grown gold", grown_now == 10 * fruits.filter(func(f): return not f.taken).size() and grown_now > 0, {"grown": grown_now, "fruits": fruits.size(), "cave": cave.coord})
	for d in Level.drops.synchronizer.drops.values():
		if is_instance_valid(d) and str(d.get("type")) == "gold":
			Level.drops.network_free_drop(d.UID)
	await h.frames(5)
	counts0 = credit.counts
	Data.apply(MONEY, 0)
	await h.until(func(): return credit.counts > counts0, CreditData.COUNT_EVERY_S + 2.0)
	var c4: Dictionary = credit.last_count
	h.check("$0, $240 of iron + grown gold: over $250, not stuck", credit.counts > counts0 and int(c4["owned"]) == 0 and int(c4["tiles"]) == 240 and int(c4["grown"]) > 10 and _Credit.state() == "", c4)

	# 5. The fruit taken, a wave on; one more iron tile mined.
	for f in fruits:
		f.taken = true
		f.visible = false
		f.regrowCooldown = 1.0e6
	# A stand-in wave (the flag; real monsters need a wave's set-up): waves
	# stay off while it is on, and on from its end.
	Data.apply(COOLDOWN, 600.0)
	Data.apply(WAVE, true)
	await h.frames(3)
	var iron: Array = Level.map.tileData.get_resource_cells_by_id(0).filter(func(c): return Level.map.tileData.get_biomev(c) <= CreditData.TOP_BIOME)
	h.check("24 iron tiles left above the gate", iron.size() == 24, iron.size())
	var cell: Vector2i = iron[0]
	await h.reveal([cell])
	counts0 = credit.counts
	var tile = Level.map.getTile(Vector2(cell))
	Level.map.destroyTile("team1", "", tile)
	var due: bool = await h.until(func(): return _Credit.state() == "due", CreditData.COUNT_EVERY_S + 2.0)
	h.check("mining one more tile makes the team stuck (the tile is the event)", due and credit.counts == counts0 + 1, {"state": _Credit.state(), "count": credit.last_count})
	await h.wait(3.0)
	h.check("no delivery during a wave", _Credit.state() == "due" and credit.scene == null, _Credit.state())
	Data.apply(WAVE, false)
	h.enable_waves()
	var started: bool = await h.until(func(): return _Credit.state() == "delivering", 3.0)
	h.check("the wave is over: the delivery starts", started, _Credit.state())
	var cd0: float = float(Data.ofOr(COOLDOWN, 0))
	await h.until(func(): return credit.scene != null, 4.0)
	await h.wait(3.0)
	await h.shot("delivery_after_wave")
	h.check("the wave timer holds still through the delivery", Level.monstersByTeamId["team1"].disabled and is_equal_approx(float(Data.ofOr(COOLDOWN, 0)), cd0), [cd0, Data.ofOr(COOLDOWN, 0)])
	await h.until(func(): return _Credit.state() == "done" and credit.scene == null, 20.0)
	h.check("delivered", _Credit.state() == "done", _Credit.state())
	await h.wait(2.0)
	h.check("the wave timer runs on after it", not Level.monstersByTeamId["team1"].disabled and float(Data.ofOr(COOLDOWN, 0)) < cd0 - 1.0, [cd0, Data.ofOr(COOLDOWN, 0)])
	h.check("in debt: owned $10 of loose iron, -$300 in the bank", int(Data.ofOr(MONEY, 0)) == -CreditData.CHARGE, Data.ofOr(MONEY, 0))
