extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #489: no new run starts stuck. For every map size over a few seeds, what is
# above the gate (B1-B3: every mineral tile at its pieces x value, the miners'
# bones), counted the stuck check's way (credit/credit.gd count()). The
# poorest map of each size must hold well over STUCK_AT, or a team would get
# the credit before it mined anything.

const MapConfig = preload("res://mods-unpacked/flantor-StoryMode/data/map_config.gd")
static var _MapConfig = MapConfig  # calls go through this: lazy_preload makes const-preload calls slow
const Minerals = preload("res://mods-unpacked/flantor-StoryMode/data/minerals.gd")
const Bones = preload("res://mods-unpacked/flantor-StoryMode/data/bones.gd")
static var _Bones = Bones  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")
const SEEDS := 6
const TIMEOUT := 600
const SIZES: Array = ["regular-small", "regular-medium", "regular-large", "regular-huge"]


func boot() -> Dictionary:
	return {"seed": 12345}


func _above_gate(td) -> int:
	var total: int = 0
	for m: String in Minerals.ORDER:
		var row: Dictionary = Minerals.TABLE[m]
		var pieces: float = float(row["drops"]) if row.has("drops") else (2.0 if m == "iron" else float(row["richness"]))
		for c: Vector2i in td.get_resource_cells_by_id(int(row["tile_id"])):
			if td.get_biomev(c) <= CreditData.TOP_BIOME:
				total += int(round(int(row["value"]) * pieces))
	for c: Vector2i in td.get_resource_cells_by_id(Bones.TILE_ID):
		var b: int = td.get_biomev(c)
		if b <= CreditData.TOP_BIOME:
			total += _Bones.value_for(b)
	return total


func run(h) -> void:
	h.disable_waves()
	h.mute_beats()
	var poorest: Dictionary = {}
	for size: String in SIZES:
		var low: int = 1 << 30
		var all: Array = []
		for s in SEEDS:
			var td = h.generate_map(_MapConfig.make_archetype(size), 9100 + s)
			if td == null:
				continue
			var v: int = _above_gate(td)
			all.append(v)
			low = mini(low, v)
			td.queue_free()
			await h.frames(1)
		poorest[size] = low
		h.note(size, all)
		h.check("%s: the poorest map holds $%d above the gate, over twice $%d" % [size, low, CreditData.STUCK_AT], low > 2 * CreditData.STUCK_AT, all)
	h.note("the poorest map of each size, above the gate ($)", poorest)
