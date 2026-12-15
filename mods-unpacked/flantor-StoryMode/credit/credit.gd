extends Node

# The Suit Blaster on credit (#489). A team that spent its money elsewhere and
# then farmed the top section (B1 to B3) until it can't pay the Blaster's $200
# can never pass the gate: a soft-lock. Halcyon sends one by drone instead,
# and takes the price plus a delivery fee, which leaves the team in debt.
#
# `StoryCredit`, a child of the mode node on every peer. The host decides
# (stuck check, delivery, Data); each peer draws the scene
# (credit/delivery_scene.gd) when the host says so (_net_scene).
#
# The stuck check (host): no keeper owns the Blaster, the gate is sealed (no
# gate metal broken, by any means), the team owns under PRICE (its money plus
# every mineral mined and not yet delivered: carried, on the ground, anywhere)
# and owned + unmined is at most STUCK_AT. Unmined is counted from the live
# map when it is needed: every mineral (and miner bones) tile left in B1 to
# B3, plus what sources have grown and nobody has collected (mineral tree
# fruit, the seed caves' gold, the Extractor's extra iron). Never every frame:
# it wakes on the events that can make a team stuck (money going down, a
# mineral tile mined, the end of a wave), drops out at once while the money is
# PRICE or more, and counts the map at most every COUNT_EVERY_S. Once anyone
# owns the Blaster, the gate has an opening or the drone has come, it lets go
# of every listener for the rest of the run; a save in that state never
# connects it (state "off" / "done" in Data).
#
# The delivery (host leads): once stuck ("due") it waits for no wave to be on
# and for player 1's keeper (online: the host's) to be at the dome, then holds
# the wave countdown (the monsters' `disabled`), opens the company's memo, and
# plays the scene: the drone flies in with the crate and drops it beside the
# dome; when it hits the ground the crate cracks open and player 1's keeper has
# the Suit Blaster (its shop entry bought, so Heat Shielding opens); the drone
# moves over the dome and its beam takes CHARGE in minerals ("granted" ->
# "done"); it flies off and the countdown runs on. Once per run, ever.
#
# Debt: the balance goes below $0. The HUD and the shop show the minus
# (hud/MoneyHud.gd, extensions/.../TechTreePopup.gd); nothing can be bought
# until it is $0 or more (extensions/.../TechTree.gd); deliveries pay it back
# as they pay any balance; a death in debt takes nothing (lava/lava_field.gd
# team_death halves only a positive balance).

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")
static var _CreditData = CreditData  # calls go through this: lazy_preload makes const-preload calls slow
const Minerals = preload("res://mods-unpacked/flantor-StoryMode/data/minerals.gd")
static var _Minerals = Minerals  # calls go through this: lazy_preload makes const-preload calls slow
const Bones = preload("res://mods-unpacked/flantor-StoryMode/data/bones.gd")
static var _Bones = Bones  # calls go through this: lazy_preload makes const-preload calls slow
const Metal = preload("res://mods-unpacked/flantor-StoryMode/data/metal.gd")
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const KeeperUpgrades = preload("res://mods-unpacked/flantor-StoryMode/gamemode/keeper_upgrades.gd")
static var _KeeperUpgrades = KeeperUpgrades  # calls go through this: lazy_preload makes const-preload calls slow

const NAME := "StoryCredit"
const MONEY := "team1.inventory.money"
const WAVE := "team1.monsters.wavepresent"
# Things that grow minerals register in this group (the Mineral Tree's fruit,
# extensions/.../FruitGrowth.gd; the seed cave's gold, .../treecave/Iron.gd).
const GROWN_GROUP := "story_grown_minerals"

# The check is listening. Read first by the map's hooks (one bool), so a run
# past the gate pays nothing for them.
static var armed: bool = false
static var _me = null

# For playtests: what the check did.
var checks: int = 0            # events that got past the armed test
var cheap_stops: int = 0       # ... and stopped at money >= PRICE
var counts: int = 0            # live counts of the map
var last_count: Dictionary = {}
var verdicts: Array = []       # "due", "off: <why>"
var scenes: int = 0            # delivery scenes started on this peer
var scene = null               # the scene on this peer, while it plays

var _scheduled: bool = false
var _last_count_ms: int = -1000000
var _delivering: bool = false


func _init() -> void:
	name = NAME


func _ready() -> void:
	_me = self
	armed = false


func _exit_tree() -> void:
	if _me == self:
		_me = null
		armed = false


static func instance():
	return _me


static func state() -> String:
	return str(Data.ofOr(_CreditData.STATE, ""))


# The host, once the run is set up (Storymode.afterInitialized). A save's Data
# is restored after that: then it waits for the load.
func start() -> void:
	if not multiplayer.is_server() or not _Story.is_story():
		return
	if SaveGame.currentLoadingSavegame:
		GameWorld.savegame_loaded.connect(_begin, CONNECT_ONE_SHOT)
	else:
		# A new run holds the key from its start (an old save doesn't).
		Data.apply(_CreditData.STATE, "")
		_begin()


func _begin() -> void:
	if not is_inside_tree():
		return
	match state():
		"off", "done":
			return
		"granted":
			# Saved between the crate and the fee: the fee now, no scene.
			_charge()
			_resume_waves()
			return
		"due", "delivering":
			_wait_and_deliver()
			return
	if blaster_owned():
		_set_off("a keeper owns the Blaster")
		return
	if _gate_broken_before():
		_set_off("the gate has an opening")
		return
	armed = true
	Data.listen(self, MONEY)
	Data.listen(self, WAVE)
	GameWorld.upgradeAdded.connect(_on_upgrade_added)
	ModLoaderLog.info("Credit: the stuck check is on", Story.LOG)
	poke()


# Lets go of everything for the rest of the run.
func _disarm() -> void:
	if not armed:
		return
	armed = false
	Data.unlisten(self, MONEY)
	Data.unlisten(self, WAVE)
	if GameWorld.upgradeAdded.is_connected(_on_upgrade_added):
		GameWorld.upgradeAdded.disconnect(_on_upgrade_added)


func _set_off(why: String) -> void:
	_disarm()
	if state() == "":
		Data.apply(_CreditData.STATE, "off")
	verdicts.append("off: " + why)
	ModLoaderLog.info("Credit: never needed this run (%s); the check is off" % why, Story.LOG)


# --- the events -----------------------------------------------------------

func propertyChanged(property: String, oldValue, newValue) -> void:
	if not armed:
		return
	if property == MONEY:
		if newValue == null or oldValue == null or int(newValue) < int(oldValue):
			poke()
	elif property == WAVE and not bool(newValue):
		# A wave is over: drops may have gone in it; a stuck team waited for it.
		poke()


func _on_upgrade_added(id: String, _team: String) -> void:
	if armed and id.ends_with("suitblaster"):
		_set_off("a keeper owns the Blaster")


# Map hooks (extensions/content/map/Map.gd), host only.
# A tile broke or a cat or worm emptied it.
static func tile_gone(type: String, coord: Vector2) -> void:
	if not armed or _me == null:
		return
	if type == Metal.GATE_TYPE:
		_me._set_off("the gate has an opening")
		return
	if _Minerals.is_mineral(type) or type == Bones.TYPE:
		if Level.map != null and Level.map.tileData != null and Level.map.tileData.get_biomev(Vector2i(coord)) <= CreditData.TOP_BIOME:
			_me.poke()


# The gate's metal came into view: the narrator's reminder (#489), unless a
# keeper owns the Blaster already. Host only; the map calls it once a run.
static func gate_seen() -> void:
	if not _Story.is_story() or blaster_owned():
		return
	_StoryBeats.trigger(CreditData.BEAT_TRIGGER)


# Something that can make the team stuck happened. The cheap test first.
func poke() -> void:
	if not armed:
		return
	checks += 1
	if int(Data.ofOr(MONEY, 0)) >= CreditData.PRICE:
		cheap_stops += 1
		return
	if _scheduled:
		return
	_scheduled = true
	var wait: float = maxf(0.05, CreditData.COUNT_EVERY_S - (Time.get_ticks_msec() - _last_count_ms) / 1000.0)
	get_tree().create_timer(wait, false).timeout.connect(_check)


func _check() -> void:
	_scheduled = false
	if not armed or not is_inside_tree():
		return
	# The money may have come back while it waited: the cheap test again.
	if int(Data.ofOr(MONEY, 0)) >= CreditData.PRICE:
		cheap_stops += 1
		return
	_last_count_ms = Time.get_ticks_msec()
	var c: Dictionary = count()
	counts += 1
	last_count = c
	if int(c["owned"]) >= CreditData.PRICE:
		return
	if int(c["owned"]) + int(c["unmined"]) > CreditData.STUCK_AT:
		return
	_disarm()
	Data.apply(_CreditData.STATE, "due")
	verdicts.append("due")
	ModLoaderLog.info("Credit: the team is stuck before the gate (%s): the company sends a Suit Blaster" % str(c), Story.LOG)
	_wait_and_deliver()


# --- the count ------------------------------------------------------------

# What the team owns and what is left above the gate, in dollars, with how
# long the count took. Host (drops and the map are the host's).
static func count() -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var out: Dictionary = {"money": int(Data.ofOr(MONEY, 0)), "loose": 0, "tiles": 0, "grown": 0, "extractor": 0}
	# Mined, not yet delivered: every drop that pays when delivered.
	if Level.drops != null and Level.drops.synchronizer != null:
		for d in Level.drops.synchronizer.drops.values():
			if not is_instance_valid(d):
				continue
			var t = d.get("type")
			if t == null:
				continue
			if _Minerals.is_mineral(str(t)):
				out["loose"] += _Minerals.value_of(str(t))
			elif str(t) == Bones.TYPE:
				out["loose"] += int(d.get("value")) if d.get("value") != null else 0
	var map = Level.map
	var td = map.tileData if map != null else null
	if td != null:
		var top: int = CreditData.TOP_BIOME
		for m: String in Minerals.ORDER:
			var row: Dictionary = Minerals.TABLE[m]
			var value: int = int(row["value"])
			var pieces: float = float(row["drops"]) if row.has("drops") else (float(Data.ofOr("map.ironrichness", 2)) if m == "iron" else float(row["richness"]))
			for c: Vector2i in td.get_resource_cells_by_id(int(row["tile_id"])):
				if td.get_biomev(c) > top:
					continue
				var tile = map.tiles.get(Vector2(c))
				var p: float = pieces if tile == null else maxf(0.0, float(tile.richness))
				out["tiles"] += int(round(value * p))
		for c: Vector2i in td.get_resource_cells_by_id(Bones.TILE_ID):
			var b: int = td.get_biomev(c)
			if b <= top:
				out["tiles"] += _Bones.value_for(b)
		# Grown and not collected: fruit on a mineral tree, a seed cave's gold.
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		for n in tree.get_nodes_in_group(GROWN_GROUP):
			if not is_instance_valid(n) or not n.is_inside_tree() or td.get_biomev(map.getTileCoord(n.global_position)) > top:
				continue
			if "remainingCycles" in n:
				if n.visible and str(n.type) != "":
					out["grown"] += _Minerals.value_of(str(n.type))
			elif "taken" in n and not n.taken:
				out["grown"] += _Minerals.value_of("gold")
		# The Extractor's worms add iron to the tiles they infest.
		for n in tree.get_nodes_in_group("pauseL"):
			if not is_instance_valid(n) or not ("additionalIronByTileCoord" in n):
				continue
			for coord in n.additionalIronByTileCoord:
				if td.get_biomev(Vector2i(coord)) <= top:
					out["extractor"] += int(n.additionalIronByTileCoord[coord]) * _Minerals.value_of("iron")
	out["owned"] = int(out["money"]) + int(out["loose"])
	out["unmined"] = int(out["tiles"]) + int(out["grown"]) + int(out["extractor"])
	out["usec"] = Time.get_ticks_usec() - t0
	return out


static func blaster_owned() -> bool:
	for id in GameWorld.boughtUpgrades:
		if str(id).ends_with("suitblaster"):
			return true
	return false


# Gate metal broke this run (Map.destroyTile records it). A save from before
# #489 holds no credit keys: its gate is open if the gate beat was ever fired
# (Map.destroyTile fires it for any gate metal broken).
static func _gate_broken_before() -> bool:
	if bool(Data.ofOr(CreditData.GATE_OPEN, false)):
		return true
	if Data.has(CreditData.STATE):
		return false
	for key: String in [StoryBeats.PLAYED, StoryBeats.QUEUED]:
		if Array(str(Data.ofOr(key, "")).split(",", false)).has("gate_broken"):
			return true
	return false


# --- the delivery (host) --------------------------------------------------

# Player 1's keeper: online the host's (player 1 is the host's first).
static func recipient():
	var best = null
	for k in Keepers.getAll():
		if not is_instance_valid(k):
			continue
		if k.playerId == "player1":
			return k
		if best == null and int(k.peerId) == 1:
			best = k
	if best == null and not Keepers.getAll().is_empty():
		best = Keepers.getAll()[0]
	return best


# Whether the delivery may start now, and if not, why (for the log).
func _blocked() -> String:
	if _Story.run_over():
		return "run over"
	var stage = Level.stage
	if stage == null or not is_instance_valid(stage) or not stage.keeperInputStarted or SaveGame.currentLoadingSavegame:
		return "not started"
	var mode = Level.mode
	if mode != null and mode.has_method("is_ending") and mode.is_ending():
		return "ending"
	if GameWorld.paused or _StoryBeats.is_open() or _StoryBeats.team_open():
		return "paused"
	if bool(Data.ofOr(WAVE, false)):
		return "wave"
	var k = recipient()
	var dome = Level.getDome("team1")
	if k == null or dome == null or not is_instance_valid(dome):
		return "no keeper"
	if not k.isInsideDome and k.global_position.distance_to(dome.global_position) > CreditData.NEAR_DOME_PX:
		return "away"
	return ""


func _wait_and_deliver() -> void:
	if _delivering:
		return
	_delivering = true
	var why: String = ""
	while is_inside_tree():
		if state() != "delivering":
			# Still due: given the Blaster some other way, or the gate opened.
			if blaster_owned() or _gate_broken_before():
				Data.apply(_CreditData.STATE, "off")
				verdicts.append("off: not needed after all")
				ModLoaderLog.info("Credit: the delivery isn't needed any more", Story.LOG)
				_delivering = false
				return
		var b: String = _blocked()
		if b == "":
			break
		if b != why:
			why = b
			ModLoaderLog.info("Credit: the delivery waits (%s)" % b, Story.LOG)
		await get_tree().create_timer(CreditData.DUE_POLL_S, false).timeout
	if not is_inside_tree():
		return
	await _deliver()
	_delivering = false


func _deliver() -> void:
	var resumed: bool = state() == "delivering"
	if not resumed:
		Data.apply(_CreditData.WAVES_WERE_OFF, _waves_off())
		Data.apply(_CreditData.STATE, "delivering")
	_hold_waves()
	ModLoaderLog.info("Credit: the delivery starts%s" % (" (again, after a load)" if resumed else ""), Story.LOG)
	# The memo, once.
	if not _StoryBeats.has_played(CreditData.MEMO):
		_StoryBeats.fire(CreditData.MEMO)
		while is_inside_tree() and not _StoryBeats.has_played(CreditData.MEMO):
			await get_tree().create_timer(0.1, false).timeout
		if not is_inside_tree():
			return
		await get_tree().create_timer(0.4, false).timeout
	var k = recipient()
	if k == null or not is_instance_valid(k):
		return
	var pid: String = k.playerId
	Data.apply(_CreditData.RECIPIENT, pid)
	var spot: Dictionary = drop_spot()
	_to_clients(_net_scene.bind(pid, spot["ground"], spot["side"]))
	var s = _play_scene(pid, spot["ground"], spot["side"])
	if s == null:
		_grant(pid)
		_charge()
		_resume_waves()
		return
	s.landed.connect(_grant.bind(pid))
	s.paid.connect(_charge)
	await s.finished
	_resume_waves()
	ModLoaderLog.info("Credit: the delivery is over", Story.LOG)


# Where the crate lands: on the surface right of the dome (the ship's side,
# #368, is the left), DROP_GAP clear of the dome's glass at its widest (the
# dome's own border shape, so every dome fits). The surface beside the dome
# is the dome's foot (endgame/ship.gd _dome_geo). {"ground": Vector2, "side": 1}
static func drop_spot() -> Dictionary:
	var dome = Level.getDome("team1")
	if dome == null or not is_instance_valid(dome):
		return {"ground": Vector2(CreditData.DROP_GAP + 80.0, 0.0), "side": 1}
	var half: float = 70.0
	var shape = dome.get_node_or_null("DomeBorder/DomeShape")
	if shape is CollisionPolygon2D:
		for p: Vector2 in shape.polygon:
			half = maxf(half, absf(p.x + shape.position.x))
	var at: Vector2 = dome.global_position
	return {"ground": Vector2(at.x + half + CreditData.DROP_GAP, at.y + 2.0), "side": 1}


func _waves_off() -> bool:
	var mm = Level.monstersByTeamId.get("team1") if Level.monstersByTeamId != null else null
	return mm != null and is_instance_valid(mm) and bool(mm.disabled)


# The wave countdown holds while the drone is here (the memo pauses the game
# as any beat does; the scene runs unpaused).
func _hold_waves() -> void:
	for mm in Level.monstersByTeamId.values():
		if is_instance_valid(mm):
			mm.disabled = true


func _resume_waves() -> void:
	var mode = Level.mode
	if GameWorld.won or GameWorld.lost or (mode != null and mode.has_method("is_ending") and mode.is_ending()):
		return
	var was_off: bool = bool(Data.ofOr(_CreditData.WAVES_WERE_OFF, false))
	for mm in Level.monstersByTeamId.values():
		if is_instance_valid(mm):
			mm.disabled = was_off


# The crate hit the ground: the keeper has the Suit Blaster, the way the shop
# gives it (Storymode._on_upgrade_added grants the gadget for the entry).
func _grant(pid: String) -> void:
	if not multiplayer.is_server() or state() != "delivering":
		return
	var team: String = _KeeperUpgrades.team_of(pid)
	var entry: String = pid + "." + KeeperUpgrades.BLASTER_ENTRY
	if GameWorld.upgrades.has(entry) and not GameWorld.boughtUpgrades.has(entry):
		GameWorld.serverAddUpgrade(entry, team)
	elif not GameWorld.boughtUpgrades.has(pid + ".suitblaster"):
		GameWorld.serverAddUpgrade(pid + ".suitblaster", team)
	Data.apply(_CreditData.STATE, "granted")
	ModLoaderLog.info("Credit: Suit Blaster delivered to " + pid, Story.LOG)


# The drone's beam takes the price and the fee. Host.
func _charge() -> void:
	if not multiplayer.is_server() or state() != "granted":
		return
	Data.changeByInt(MONEY, -CreditData.CHARGE)
	Data.apply(_CreditData.STATE, "done")
	ModLoaderLog.info("Credit: the drone took $%d; the balance is $%d" % [CreditData.CHARGE, int(Data.ofOr(MONEY, 0))], Story.LOG)


# --- the scene, every peer --------------------------------------------------

func _play_scene(pid: String, ground: Vector2, side: int):
	if Level.map == null or not is_instance_valid(Level.map):
		return null
	var s = load(Story.MOD_DIR + "credit/delivery_scene.gd").new()
	s.setup(pid, ground, side)
	Level.map.add_child(s)
	scene = s
	scenes += 1
	s.finished.connect(func(): scene = null)
	return s


@rpc("authority", "call_remote", "reliable")
func _net_scene(pid: String, ground: Vector2, side: int) -> void:
	_play_scene(pid, ground, side)


func _to_clients(call: Callable) -> void:
	if not Network.is_offline_mode() and multiplayer.is_server():
		Network.rpc_if_state(call, Network.ConnectionState.LEVEL_STAGE_SYNC)
