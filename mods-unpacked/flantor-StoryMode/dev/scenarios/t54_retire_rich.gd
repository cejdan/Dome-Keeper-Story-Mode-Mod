extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 54: Retire Rich, shown as Fill Quota, in the shop's Leave the Planet
# section. Since #482 it costs about half of what a map of the run's size is
# worth (data/quota.gd PRICE_BY_SIZE; huge here) and buying it plays the Fill
# Quota ending (t482_quota). No relic on this run's map; the many-seed check
# is t54_no_relics.

const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	h.disable_waves()
	h.check("this run's map: no relic", Level.map.tileData.get_resource_cells_by_id(Data.TILE_RELIC).is_empty())
	var entry: Dictionary = GameWorld.upgrades.get("team1.storyretirerich", {})
	var price: int = Quota.price_for("regular-huge")
	h.check("Fill Quota is in the shop at the huge map's price", entry.get("cost", {}) == {"money": price}, entry.get("cost", {}))
	h.set_inv("money", price - 1)
	var refused: bool = not (await h.buy("storyretirerich"))
	await h.wait(1.0)
	h.check("a dollar short it can't be bought", refused and not Level.mode.is_ending(), h.inv("money"))
