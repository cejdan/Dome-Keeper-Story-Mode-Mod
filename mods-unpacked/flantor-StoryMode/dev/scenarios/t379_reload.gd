extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t379_shield_tree.gd"

# #379, part two: run t379_shield_tree first. Loads slot 79 (level IV bought in
# the shop) or, with -Extra "--slot=78", the pre-#379 tree saved by
# t379_shield_tree --old. Either way the keeper has level IV, today's tree (I
# behind the Blaster, the last node maxed and shown as IV, no tier IV node),
# and the shop shows it; the old save's Blaster entry is still for sale.


func boot() -> Dictionary:
	return {"load": int(_Story.user_arg("slot", str(NEW_SLOT)))}


func run(h) -> void:
	await h.until(func(): return not SaveGame.currentLoadingSavegame, 20.0)
	h.disable_waves()
	await h.wait(1.0)
	await K.close_tutorials(h)
	var old: bool = int(_Story.user_arg("slot", str(NEW_SLOT))) == OLD_SLOT
	var k = h.keeper()
	var pid: String = k.playerId
	var gw = GameWorld
	var bl: String = pid + ".storysuitblaster"
	var hs: Array = [1, 2, 3].map(func(n): return "%s.storyheatshield%d" % [pid, n])
	h.check("level IV after the load", KU.shield_of(pid) == 4 and LavaData.shield_tier(k) == 4, KU.shield_of(pid))
	h.check("I, II, III bought; no tier IV node", hs.all(func(i): return gw.boughtUpgrades.has(i)) and not gw.upgrades.has(pid + ".storyheatshield4") and not gw.boughtUpgrades.has(pid + ".storyheatshield4"))
	h.check("I hangs off the Blaster entry", gw.upgrades[hs[0]].get("predecessors", []) == [bl], gw.upgrades[hs[0]].get("predecessors"))
	var last: Dictionary = gw.upgrades[hs[2]]
	h.check("the last node is maxed and shown as IV", times_left(last) == 0 and int(last["cost"]["money"]) == int(LavaData.HEAT_SHIELD_PRICES[3]) and last.get("overwriteTitleKey", "") == "upgrades.storyheatshield4.title", [times_left(last), last["cost"], last.get("overwriteTitleKey")])
	h.check("the Blaster entry: %s" % ("still for sale (old save)" if old else "bought"), gw.boughtUpgrades.has(bl) != old)
	h.set_inv("money", 20000)
	var shop = await K.open_shop(h, k)
	h.check("the shop opens", shop != null)
	if shop == null:
		return
	await K.close_tutorials(h)
	await K.focus(h, shop, hs[2])
	h.check("the shop shows the last node as Heat Shielding IV", popup_title(shop) == "Heat Shielding IV", popup_title(shop))
	var p3 = panel(shop, hs[2])
	h.check("its panel is bought", p3 != null and p3.state == 2, p3.state if p3 else null)
	await h.shot("after_load_shop")
	var m0: int = int(h.inv("money"))
	shop.find_child("TechTree").buyCurrentUpgrade()
	await h.wait(0.5)
	h.check("no more buys of it", int(h.inv("money")) == m0 and KU.shield_of(pid) == 4)
	if old:
		await K.focus(h, shop, bl)
		shop.find_child("TechTree").buyCurrentUpgrade()
		await h.wait(0.8)
		h.check("the old save's keeper can still buy the Blaster", gw.boughtUpgrades.has(bl) and gw.boughtUpgrades.has(pid + ".suitblaster"))
		await h.shot("old_blaster_bought")
	await h.press("ui_cancel")
	await h.wait(0.5)
