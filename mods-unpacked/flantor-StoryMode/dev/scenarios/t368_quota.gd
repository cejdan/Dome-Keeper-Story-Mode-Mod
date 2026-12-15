extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #368: Leave the Planet's quota (Fill Quota, `storyretirerich`) is impossible.
# Sums what every map size is worth over a few seeds (every mineral on the
# map, the ocean's too, at its pieces x value, and the miners' bones). Since
# #482 the quota can be filled: about half of what a map of its size is worth
# (data/quota.gd PRICE_BY_SIZE; #451's $250,000 was out of reach). It stays
# in the shop's Leave the Planet section (shot of the shop with it focused),
# next to Call for Evacuation.

const MapConfig = preload("res://mods-unpacked/flantor-StoryMode/data/map_config.gd")
static var _MapConfig = MapConfig  # calls go through this: lazy_preload makes const-preload calls slow
const Minerals = preload("res://mods-unpacked/flantor-StoryMode/data/minerals.gd")
static var _Minerals = Minerals  # calls go through this: lazy_preload makes const-preload calls slow
const Bones = preload("res://mods-unpacked/flantor-StoryMode/data/bones.gd")
static var _Bones = Bones  # calls go through this: lazy_preload makes const-preload calls slow
const SEEDS := 6
const TIMEOUT := 600
const SIZES: Array = ["regular-small", "regular-medium", "regular-large", "regular-huge"]
const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	h.disable_waves()
	h.mute_beats()
	var entry: Dictionary = GameWorld.upgrades.get("team1.storyretirerich", {})
	var quota: int = int(entry.get("cost", {}).get("money", 0))
	h.check("Fill Quota's price is this size's (huge)", quota == Quota.price_for("regular-huge"), entry.get("cost", {}))
	# The shop, focused on it.
	h.set_inv("money", 48210)
	Level.stage.startUpgradesInput(h.keeper())
	await h.wait(0.6)
	await h.shot("shop_opening")
	await h.wait(2.0)
	await h.shot("shop_open")
	var focused: String = ""
	var panels: Array = h.get_tree().root.find_children("*", "", true, false).filter(func(n): return n is Control and "techId" in n and str(n.techId).ends_with("storyretirerich"))
	if not panels.is_empty():
		InputSystem.grabFocus(panels[0])
		await h.wait(2.5)
	var tree = _tech_tree(h)
	focused = str(tree.focussedTechPanel.techId) if tree != null and tree.focussedTechPanel != null else ""
	await h.wait(0.6)
	await h.shot("shop_fill_quota")
	h.check("it is in the shop (a panel), focused", not panels.is_empty() and focused.ends_with("storyretirerich"), [panels.size(), focused])
	h.check("with less money the panel can't be bought", not GameWorld.canAfford(entry.get("cost", {}), "team1"), h.inv("money"))
	# What the maps are worth.
	var worth: Dictionary = {}
	var richest: int = 0
	for size: String in SIZES:
		var best: int = 0
		for s in SEEDS:
			var td = h.generate_map(_MapConfig.make_archetype(size), 9100 + s)
			if td == null:
				continue
			var total: int = 0
			for c: Vector2i in td.get_used_biome_cells():
				var r: int = td.get_resourcev(c)
				var m: String = _Minerals.by_tile_id(r) if (r >= 40 or r == Data.TILE_IRON) else ""
				if m == "":
					continue
				total += int(Minerals.TABLE[m].get("drops", 2)) * _Minerals.value_of(m)
			for bone: Array in td.get_meta("story_bones", []):
				total += _Bones.value_for(int(bone[2]))
			best = maxi(best, total)
			td.queue_free()
			await h.frames(1)
		worth[size] = best
		richest = maxi(richest, best)
	h.note("the richest map of each size ($, minerals and bones)", worth)
	for size: String in SIZES:
		var p: int = Quota.price_for(size)
		var share: float = float(p) / maxf(1.0, float(worth.get(size, 0)))
		h.check("%s: the quota $%d is about half the map ($%d)" % [size, p, worth.get(size, 0)], share > 0.3 and share < 0.7, snappedf(share, 0.01))


func _tech_tree(h):
	for n in h.get_tree().get_nodes_in_group("techtree"):
		if n.get("focussedTechPanel") != null or "focussedTechPanel" in n:
			return n
	var found: Array = h.get_tree().root.find_children("*", "", true, false).filter(func(n): return "focussedTechPanel" in n)
	return found[0] if not found.is_empty() else null
