extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t379_shield_tree.gd"

# #379: the F1 panel's shop list ("give for free", dev/dev_cheats.gd buy_free)
# buys Heat Shielding up to IV the way the user clicked it: I, II, the Blaster,
# then the last node again and again. Level IV after its second give; the list
# no longer offers it once maxed; more gives do nothing.


func run(h) -> void:
	h.disable_waves()
	var k = h.keeper()
	var pid: String = k.playerId
	await h.wait(1.0)
	await K.close_tutorials(h)
	var cheats = h.get_tree().root.find_child("DevCheats", true, false)
	h.check("the dev cheats are there", cheats != null)
	if cheats == null:
		return
	var m0: int = int(h.inv("money"))
	var hs3: String = pid + ".storyheatshield3"
	for raw in ["storyheatshield1", "storyheatshield2", "storysuitblaster", "storyheatshield3"]:
		cheats.buy_free(pid + "." + raw)
		await h.wait(0.3)
	h.check("level III after I, II, Blaster, III", KU.shield_of(pid) == 3, KU.shield_of(pid))
	var ok: bool = cheats.buy_free(hs3)
	await h.wait(0.3)
	h.note("second give", {"ok": ok, "level": KU.shield_of(pid), "times": times_left(GameWorld.upgrades[hs3]), "cost": GameWorld.upgrades[hs3]["cost"]})
	h.check("the second give of the last node: level IV", KU.shield_of(pid) == 4, KU.shield_of(pid))
	h.check("the last node is maxed", times_left(GameWorld.upgrades[hs3]) == 0)
	var listed: bool = _offered(cheats, hs3)
	h.check("the shop list no longer offers the maxed node", not listed)
	h.check("a third give does nothing", not cheats.buy_free(hs3) and KU.shield_of(pid) == 4)
	h.check("money put back", int(h.inv("money")) == m0, [m0, h.inv("money")])


static func _offered(cheats, id: String) -> bool:
	cheats.refresh_list()
	var l = cheats.get("_list")
	if l == null or not is_instance_valid(l):
		return cheats._offerable(id) if cheats.has_method("_offerable") else true
	for i in l.item_count:
		if l.get_item_metadata(i) == id:
			return true
	return false
