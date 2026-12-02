extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #379: Heat Shielding behind the Suit Blaster. In a fresh run Heat Shielding I
# hangs off the keeper's Suit Blaster entry and can't be bought before it; the
# last node (III) is bought twice in the shop: level III, then level IV at the
# higher price, showing IV's own name for the second buy, then maxed. Saves
# slot 79 -> t379_reload.
#
# -Extra "--give": the dev cheats' way instead (KeeperUpgrades.give_heat_shield):
# +1 twice, then IV; no save.
#
# -Extra "--old": instead turns the keeper's tree into the one from before #379
# (I off the keeper root, I-IV all bought, no Suit Blaster, tier IV its own
# node) and saves slot 78 -> t379_reload -Extra "--slot=78" (the rebuild).

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story
const K = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t297_keeper2.gd")
const LavaData = preload("res://mods-unpacked/flantor-StoryMode/data/lava.gd")
const KU = preload("res://mods-unpacked/flantor-StoryMode/gamemode/keeper_upgrades.gd")
static var _KU = KU

const NEW_SLOT := 79
const OLD_SLOT := 78


func boot() -> Dictionary:
	return {"seed": 12345}


static func times_left(u: Dictionary) -> int:
	return _KU._repeats_left(u)


static func popup_title(shop) -> String:
	var t = shop.find_child("TechTitle", true, false) if shop != null else null
	return t.text if t != null else ""


static func panel(shop, id: String):
	for t in K.tracks(shop):
		if t.techPanels.has(id):
			return t.techPanels[id]
	return null


func run(h) -> void:
	h.disable_waves()
	var k = h.keeper()
	var pid: String = k.playerId
	h.snap_camera()
	await h.wait(1.0)
	await K.close_tutorials(h)
	if _Story.has_user_arg("old"):
		await make_old(h, pid)
		return
	if _Story.has_user_arg("give"):
		await give(h, pid)
		return
	var bl: String = pid + ".storysuitblaster"
	var hs: Array = [1, 2, 3].map(func(n): return "%s.storyheatshield%d" % [pid, n])
	var gw = GameWorld
	h.check("Heat Shielding I hangs off this keeper's Suit Blaster entry", gw.upgrades.has(hs[0]) and gw.upgrades[hs[0]].get("predecessors", []) == [bl], gw.upgrades.get(hs[0], {}).get("predecessors"))
	h.check("no tier IV node; the last node is a 2-times repeatable", not gw.upgrades.has(pid + ".storyheatshield4") and times_left(gw.upgrades[hs[2]]) == 2)
	h.check("Heat Shielding I can't be bought before the Blaster", not gw.isUpgradeAddable(hs[0]))

	h.set_inv("money", 20000)
	var m0: int = int(h.inv("money"))
	var shop = await K.open_shop(h, k)
	h.check("the shop opens", shop != null)
	if shop == null:
		return
	await K.close_tutorials(h)
	var tree = shop.find_child("TechTree")
	var p1 = panel(shop, hs[0])
	h.check("the shop shows Heat Shielding I under the Blaster, unavailable", p1 != null and p1.state == 0, p1.state if p1 else null)
	await K.focus(h, shop, hs[0])
	await h.shot("shield_locked")
	tree.buyCurrentUpgrade()
	await h.wait(0.5)
	h.check("buying Heat Shielding I first does nothing", not gw.boughtUpgrades.has(hs[0]) and int(h.inv("money")) == m0, h.inv("money"))

	# The Blaster, then I, II and III through the shop's own buy.
	var spent: int = 0
	for id: String in [bl, hs[0], hs[1], hs[2]]:
		await K.focus(h, shop, id)
		tree.buyCurrentUpgrade()
		await h.wait(0.8)
		h.check("bought %s in the shop" % K.short(id), gw.boughtUpgrades.has(id))
	spent = 200 + int(LavaData.HEAT_SHIELD_PRICES[0]) + int(LavaData.HEAT_SHIELD_PRICES[1]) + int(LavaData.HEAT_SHIELD_PRICES[2])
	h.check("level III, $%d paid" % spent, KU.shield_of(pid) == 3 and int(h.inv("money")) == m0 - spent, [KU.shield_of(pid), m0 - int(h.inv("money"))])
	var last: Dictionary = gw.upgrades[hs[2]]
	h.check("the last node now costs IV's price, one buy left", int(last["cost"]["money"]) == int(LavaData.HEAT_SHIELD_PRICES[3]) and times_left(last) == 1, [last["cost"], times_left(last)])
	await K.focus(h, shop, hs[1])
	await K.focus(h, shop, hs[2])
	h.check("the shop shows it as Heat Shielding IV", popup_title(shop) == "Heat Shielding IV", popup_title(shop))
	await h.shot("iv_offered")

	tree.buyCurrentUpgrade()
	await h.wait(0.8)
	spent += int(LavaData.HEAT_SHIELD_PRICES[3])
	h.check("level IV, $%d paid in all" % spent, KU.shield_of(pid) == 4 and LavaData.shield_tier(k) == 4 and int(h.inv("money")) == m0 - spent, [KU.shield_of(pid), m0 - int(h.inv("money"))])
	h.check("the last node is maxed, at IV's price", times_left(last) == 0 and int(last["cost"]["money"]) == int(LavaData.HEAT_SHIELD_PRICES[3]), last["cost"])
	var m1: int = int(h.inv("money"))
	tree.buyCurrentUpgrade()
	await h.wait(0.5)
	h.check("a third buy does nothing", int(h.inv("money")) == m1 and KU.shield_of(pid) == 4, [h.inv("money"), KU.shield_of(pid)])
	await h.shot("maxed")
	await h.press("ui_cancel")
	await h.wait(1.0)
	await K.close_tutorials(h)
	await SaveGame.saveGame("singleplayer", NEW_SLOT, true)
	h.note("saved", {"slot": NEW_SLOT})


# The keeper's tree as a save from before #379 held it, saved to OLD_SLOT.
func make_old(h, pid: String) -> void:
	var gw = GameWorld
	for n in range(1, 5):
		gw.upgrades.erase("%s.storyheatshield%d" % [pid, n])
	for n in range(1, 5):
		var u: Dictionary = Data.deepDuplicateUpgrade(Data.upgrades["storyheatshield%d" % n])
		Data.makeInstancedUpgrade(u, pid)
		match n:
			1:
				u["predecessors"] = [pid + ".keeper1"]
			3:
				u.erase("repeatable")
			4:
				u["limit"] = [pid + ".storykeeper"]
				u["cost"] = {"money": int(LavaData.HEAT_SHIELD_PRICES[3])}
		var id: String = "%s.storyheatshield%d" % [pid, n]
		gw.upgrades[id] = u
		gw.boughtUpgrades.append(id)
	Data.apply(pid + ".suit.heatshield", 4)
	gw.updateAvailableUpgrades(pid)
	h.check("old tree made: I-IV bought, no Blaster", gw.upgrades.has(pid + ".storyheatshield4") and not gw.boughtUpgrades.has(pid + ".storysuitblaster") and KU.shield_of(pid) == 4)
	await h.wait(0.5)
	await SaveGame.saveGame("singleplayer", OLD_SLOT, true)
	h.note("saved", {"slot": OLD_SLOT})


# The dev cheats' Heat Shielding (+1, +1, then IV) on the new tree.
func give(h, pid: String) -> void:
	var g1: Array = KU.give_heat_shield(pid, 1)
	var g2: Array = KU.give_heat_shield(pid, 2)
	h.check("+1 twice: level II", KU.shield_of(pid) == 2, [g1, g2])
	var g4: Array = KU.give_heat_shield(pid, KU.TIERS)
	await h.wait(0.5)
	var last: Dictionary = GameWorld.upgrades["%s.storyheatshield3" % pid]
	h.check("IV: the last node twice, maxed at IV's price, shown as IV", KU.shield_of(pid) == 4 and times_left(last) == 0 and int(last["cost"]["money"]) == int(LavaData.HEAT_SHIELD_PRICES[3]) and last.get("overwriteTitleKey", "") == "upgrades.storyheatshield4.title", [g4, times_left(last), last["cost"]])
	h.check("IV again gives nothing", KU.give_heat_shield(pid, KU.TIERS).is_empty())
