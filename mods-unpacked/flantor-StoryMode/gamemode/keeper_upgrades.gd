extends RefCounted

# Story Mode's per-keeper shop entries (#265): Heat Shielding I-IV and the Suit
# Blaster, bought per player the way vanilla v5 sells keeper-tree upgrades.
#
# Vanilla: the keeper root (keeper1) is added per player (LevelKeeperSpawner:
# addUpgrade("keeper1", "player2")), so everything after it is instanced with
# the player's id: player2.drill1, limited by player2.mining, raising
# player2.keeper1.drillStrength. GameWorld.prepareLevelStart makes the
# <playerId>.mining / .carry limits available for each keeper; the shop
# (TechTree.calculateTracks) shows team1.<id> and <playerId>.<id>, so each
# player sees its own keeper track.
#
# Story Mode's entries hang off keeper1 too (data/upgrades.yaml) with the limit
# `storykeeper`, which is per player the same way: <playerId>.storykeeper, made
# available here for Story Mode runs only (mod_main.gd prepareGameMode), so
# vanilla modes never offer them. player2.storyheatshield2 sets
# player2.suit.heatshield = 2 (LavaData.shield_tier reads it per keeper).
#
# Since #379 Heat Shielding hangs off the keeper's own Suit Blaster entry, and
# the last node (storyheatshield3) is bought twice: level III, then level IV
# (data/upgrades.yaml). Saves from before keep their old tree until after_load
# rebuilds it.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const LavaData = preload("res://mods-unpacked/flantor-StoryMode/data/lava.gd")
static var _LavaData = LavaData

const LIMIT := "storykeeper"
const HEAT_SHIELD := "storyheatshield"   # + node, 1..NODES
const TIERS := 4   # levels of shielding
const NODES := 3   # shop nodes; the last one is bought TIERS - NODES + 1 times (#379)
const OLD_NODES := 4   # one node per tier before #379
const BLASTER_ENTRY := "storysuitblaster"
# Before #265 the team held the tier (and the shop entries were team1.*).
const OLD_TEAM := "team1"
const OLD_TEAM_TIER_KEY := "team1.suit.heatshield"


# Makes <playerId>.storykeeper available for each of `player_ids`. True if any
# was missing.
static func add_limits(player_ids: Array) -> bool:
	var added := false
	for pid: String in player_ids:
		var limit: String = pid + "." + LIMIT
		if not GameWorld.isUpgradeLimitAvailable(limit):
			GameWorld.setUpgradeLimitAvailable(limit)
			added = true
	return added


# Every keeper's playerId in this run: the loadout's (a keeper of a player who
# left is still there for a drop-in) and every live keeper's.
static func player_ids() -> Array:
	var out: Array = []
	if Level.loadout != null:
		for lk in Level.loadout.keepers:
			if not out.has(lk.playerId):
				out.append(lk.playerId)
	for k in Keepers.getAll():
		if is_instance_valid(k) and not out.has(k.playerId):
			out.append(k.playerId)
	return out


# The team's teamId for a keeper's playerId.
static func team_of(pid: String) -> String:
	return Keepers.getKeeper(pid).teamId if Keepers.hasKeeper(pid) else OLD_TEAM


# Gives `pid` Heat Shielding up to `tier` for free (dev gear, old saves). Host
# only; vanilla's serverAddUpgrade sends each one to the clients. Each step buys
# the next node, the last one again for level IV (#379).
static func give_heat_shield(pid: String, tier: int = TIERS) -> Array:
	var given: Array = []
	if not GameWorld.multiplayer.is_server():
		return given
	tier = mini(tier, TIERS)
	for _step in TIERS:
		if shield_of(pid) >= tier:
			break
		var id: String = _next_node(pid)
		if id == "":
			ModLoaderLog.warning("No Heat Shielding left in %s's shop to give (level %d)" % [pid, shield_of(pid)], Story.LOG)
			break
		var again: bool = GameWorld.boughtUpgrades.has(id)
		GameWorld.serverAddUpgrade(id, team_of(pid))
		# Vanilla spends a repeat only outside a save's load; an old save's tier is
		# given during the load, so the repeat is spent here then.
		if SaveGame.currentLoadingSavegame:
			_spend_repeat(GameWorld.upgrades[id])
		on_upgrade_added(id)
		given.append(id + (" (again)" if again else ""))
	return given


# A keeper's Heat Shielding level (Data <playerId>.suit.heatshield).
static func shield_of(pid: String) -> int:
	return clampi(int(Data.ofOr(pid + ".suit.heatshield", 0)), 0, TIERS)


# The node `pid` buys next: the first one not bought, else the last one while it
# has a repeat left; "" when it is maxed or missing.
static func _next_node(pid: String) -> String:
	for n in range(1, NODES + 1):
		var id: String = "%s.%s%d" % [pid, HEAT_SHIELD, n]
		if not GameWorld.upgrades.has(id):
			return ""
		if not GameWorld.boughtUpgrades.has(id):
			return id
	var last: String = "%s.%s%d" % [pid, HEAT_SHIELD, NODES]
	return last if _repeats_left(GameWorld.upgrades[last]) > 0 else ""


static func _repeats_left(u: Dictionary) -> int:
	for change in u.get("repeatable", []):
		if change.keyClass == "times":
			return int(change.value)
	return 0


# What vanilla's GameWorld.addUpgrade does to a repeatable after a buy: one
# repeat fewer, the next price, the next level.
static func _spend_repeat(u: Dictionary) -> void:
	for change in u.get("repeatable", []):
		match change.keyClass:
			"times":
				change.value -= 1
			"cost":
				var cost: Dictionary = u.get("cost", {})
				cost[change.keyName] = round(change.getChangedValue(cost.get(change.keyName, 0)))
			"property":
				for p in u.get("propertychanges", []):
					if p.key.ends_with(change.keyName):
						var v = change.getChangedValue(p.value)
						p.value = round(v) if typeof(p.value) == TYPE_INT else v


# Every peer, on every upgrade added (gamemode/Storymode.gd). Once the last
# Heat Shielding node is bought its next buy is level IV, so it shows IV's own
# name and text (#379; vanilla's overwriteTitleKey / overwriteDescKey, read by
# the shop's panel, which is told here if it is open).
static func on_upgrade_added(id: String) -> void:
	if not id.begins_with("player") or not id.ends_with("." + HEAT_SHIELD + str(NODES)):
		return
	var u: Dictionary = GameWorld.upgrades.get(id, {})
	if u.is_empty() or not GameWorld.boughtUpgrades.has(id):
		return
	_show_as_last_tier(u)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for panel in tree.root.find_children("*", "Control", true, false):
		if panel is TechPanel and panel.techId == id:
			panel.title = TranslationServer.translate(u["overwriteTitleKey"])
			panel.explanationBb = TranslationServer.translate(u["overwriteDescKey"])


static func _show_as_last_tier(u: Dictionary) -> void:
	u["overwriteTitleKey"] = "upgrades.%s%d.title" % [HEAT_SHIELD, TIERS]
	u["overwriteDescKey"] = "upgrades.%s%d.desc" % [HEAT_SHIELD, TIERS]
	# Vanilla raises the price after the last buy too; a maxed node keeps IV's.
	if _repeats_left(u) <= 0 and u.has("cost"):
		u["cost"]["money"] = int(_LavaData.HEAT_SHIELD_PRICES[TIERS - 1])


# A keeper that has the Suit Blaster (granted some other way: dev gear, a save
# from before #265) has its own shop entry marked bought, so it isn't sold again.
static func mark_blaster_entries() -> void:
	if not GameWorld.multiplayer.is_server():
		return
	for pid: String in player_ids():
		var entry: String = pid + "." + BLASTER_ENTRY
		if GameWorld.boughtUpgrades.has(pid + ".suitblaster") and GameWorld.upgrades.has(entry) and not GameWorld.boughtUpgrades.has(entry):
			GameWorld.serverAddUpgrade(entry, team_of(pid))


# After a save loads, on the host (gamemode/Storymode.gd). A save from before
# #265 has no <playerId>.storykeeper limits and no per-keeper entries, and holds
# the team's entries and tier instead: every keeper gets the team's tier (the
# team's purchase protected everyone then), the team's entries leave the shop,
# and a keeper with the Suit Blaster has its own entry marked bought.
static func after_load() -> void:
	if not _Story.is_story() or not GameWorld.multiplayer.is_server():
		return
	var pids: Array = player_ids()
	var changed: bool = add_limits(pids)
	# A save from before #379: Heat Shielding off the keeper root, tier IV its
	# own node.
	var rebuilt: Array = []
	for pid: String in pids:
		var was: int = _rebuild_shield_tree(pid)
		if was >= 0:
			rebuilt.append("%s (level %d)" % [pid, was])
	if not rebuilt.is_empty():
		ModLoaderLog.info("Save from before #379: Heat Shielding rebuilt behind the Suit Blaster for %s" % str(rebuilt), Story.LOG)
		changed = true
	# The team's tier: its bought entries (the Data key too, for a save that set it
	# straight, as the boss dev gear did).
	var tier := 0
	for n in range(OLD_NODES, 0, -1):
		if GameWorld.boughtUpgrades.has("%s.%s%d" % [OLD_TEAM, HEAT_SHIELD, n]):
			tier = n
			break
	tier = maxi(tier, clampi(int(Data.ofOr(OLD_TEAM_TIER_KEY, 0)), 0, TIERS))
	var dropped: Array = []
	for raw: String in _team_entries():
		var id: String = OLD_TEAM + "." + raw
		if GameWorld.upgrades.has(id) or GameWorld.boughtUpgrades.has(id):
			GameWorld.upgrades.erase(id)
			GameWorld.boughtUpgrades.erase(id)
			dropped.append(id)
	if changed or not dropped.is_empty():
		for pid: String in pids:
			GameWorld.updateAvailableUpgrades(pid)
		GameWorld.updateAvailableUpgrades(OLD_TEAM)
	var given: Array = []
	if tier > 0:
		for pid: String in pids:
			if int(Data.ofOr(pid + ".suit.heatshield", 0)) < tier:
				given.append_array(give_heat_shield(pid, tier))
		Data.apply(OLD_TEAM_TIER_KEY, 0)
	mark_blaster_entries()
	if changed or not dropped.is_empty() or not given.is_empty():
		ModLoaderLog.info("Save from before #265: per-keeper limits %s, team entries dropped %s, Heat Shielding %d given: %s" % [
			str(changed), str(dropped), tier, str(given)], Story.LOG)
		# Clients already in the level get the new shop as vanilla sends it.
		for c in Network.clients:
			if c.connection_state == Network.ConnectionState.LEVEL_STAGE_SYNC:
				c.set_upgrade_data(GameWorld.getUpgradeData())


static func _team_entries() -> Array:
	var out: Array = [BLASTER_ENTRY]
	for n in range(1, OLD_NODES + 1):
		out.append(HEAT_SHIELD + str(n))
	return out


# A keeper's Heat Shielding entries from before #379 (I off the keeper root,
# IV its own node) become today's: fresh entries instanced the way vanilla's
# updateAvailableUpgrades does, the ones up to the keeper's level marked bought,
# the last node's repeat spent for level IV. The level itself (Data) stays. The
# Suit Blaster isn't given: the keeper paid for shielding, not the Blaster.
# Returns the level, or -1 when the tree is already today's (or absent).
static func _rebuild_shield_tree(pid: String) -> int:
	var first: Dictionary = GameWorld.upgrades.get("%s.%s1" % [pid, HEAT_SHIELD], {})
	var last: Dictionary = GameWorld.upgrades.get("%s.%s%d" % [pid, HEAT_SHIELD, NODES], {})
	var old: bool = GameWorld.upgrades.has("%s.%s%d" % [pid, HEAT_SHIELD, OLD_NODES]) \
		or (not last.is_empty() and not last.has("repeatable")) \
		or (not first.is_empty() and not first.get("predecessors", []).has(pid + "." + BLASTER_ENTRY))
	if not old:
		return -1
	var tier: int = shield_of(pid)
	for n in range(OLD_NODES, 0, -1):
		if GameWorld.boughtUpgrades.has("%s.%s%d" % [pid, HEAT_SHIELD, n]):
			tier = maxi(tier, n)
			break
	for n in range(1, OLD_NODES + 1):
		var id: String = "%s.%s%d" % [pid, HEAT_SHIELD, n]
		GameWorld.upgrades.erase(id)
		GameWorld.boughtUpgrades.erase(id)
	for n in range(1, NODES + 1):
		var raw: String = HEAT_SHIELD + str(n)
		var u: Dictionary = Data.deepDuplicateUpgrade(Data.upgrades[raw])
		Data.makeInstancedUpgrade(u, pid)
		var id: String = pid + "." + raw
		GameWorld.upgrades[id] = u
		if tier >= n:
			GameWorld.boughtUpgrades.append(id)
	var node: Dictionary = GameWorld.upgrades["%s.%s%d" % [pid, HEAT_SHIELD, NODES]]
	for _i in maxi(0, tier - NODES + 1):
		_spend_repeat(node)
	if tier >= NODES:
		_show_as_last_tier(node)
	Data.apply(pid + ".suit.heatshield", tier)
	return tier
