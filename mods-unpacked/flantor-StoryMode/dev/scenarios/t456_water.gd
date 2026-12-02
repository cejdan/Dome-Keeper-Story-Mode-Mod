extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #456: water tiles per map, over seeds and every map size, without starting
# runs: the archetype's water rate as it is (MapConfig.ARCHETYPE) against
# vanilla prestige-10k's 5.0. Water is placed by vanilla's generator and
# Story Mode's own placements (the gate, metal, caverns, the ocean) take some
# back, so the count is read off the finished map.

const MapConfig = preload("res://mods-unpacked/flantor-StoryMode/data/map_config.gd")
static var _MapConfig = MapConfig  # calls go through this: lazy_preload makes const-preload calls slow

const TIMEOUT := 900
const SIZES: Array = ["regular-small", "regular-medium", "regular-large", "regular-huge"]
const SEEDS := 5
const OLD_RATE := 5.0


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	h.disable_waves()
	var new_rate: float = float(_MapConfig.make_archetype("regular-huge").water_rate)
	h.note("water rate", {"old": OLD_RATE, "now": new_rate})
	var gain_all: Array = []
	var all_old := 0
	var all_new := 0
	for size: String in SIZES:
		var old_n := 0
		var new_n := 0
		for s in SEEDS:
			for which in 2:
				var a = _MapConfig.make_archetype(size)
				if which == 0:
					a.water_rate = OLD_RATE
				var td = h.generate_map(a, 4560 + s)
				if td == null:
					continue
				var n: int = td.get_resource_cells_by_id(Data.TILE_WATER).size()
				if which == 0:
					old_n += n
				else:
					new_n += n
				await h.frames(1)
		var gain: float = float(new_n) / float(maxi(old_n, 1)) - 1.0
		gain_all.append(snappedf(gain * 100.0, 0.1))
		all_old += old_n
		all_new += new_n
		h.note("water tiles, %s, %d seeds" % [size, SEEDS], {"old total": old_n, "now total": new_n,
			"old per map": snappedf(float(old_n) / SEEDS, 0.1), "now per map": snappedf(float(new_n) / SEEDS, 0.1),
			"gain %": snappedf(gain * 100.0, 0.1)})
	# Per size the counts are small (Small ~15 tiles a map, and vanilla rounds
	# the count), so the size gains are noisy; the check is on the total.
	var tot_gain: float = float(all_new) / float(maxi(all_old, 1)) - 1.0
	h.note("water tiles, all sizes", {"old": all_old, "now": all_new, "gain %": snappedf(tot_gain * 100.0, 0.1), "by size %": gain_all})
	h.check("water up by 5-12% in all", tot_gain >= 0.05 and tot_gain <= 0.12, tot_gain)
