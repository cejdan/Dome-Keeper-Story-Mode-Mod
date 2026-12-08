extends RefCounted

# The translators' looks (#476), by a community artist ("The Clean dude",
# https://steamcommunity.com/profiles/76561199259680203). Eight designs, each a
# translator icon plus its own chamber sheet (vanilla's 22-frame gadget chamber
# layout with that translator drawn in). Each run deals out a different design
# to each translator chamber (B2, B4, B6): the run's seed shuffles the eight,
# the chamber's biome picks its place in the shuffle. Every peer and every
# reload works out the same deal. The carried translator keeps its chamber's
# design (drops/TranslatorDrop.gd).

const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow

const DIR := "res://mods-unpacked/flantor-StoryMode/art/items/translators/"
const DESIGNS: Array = ["1_1", "1_2", "2_1", "2_2", "2_3", "2_4", "2_5", "2_6"]
# The biomes that hold a translator chamber, in the order they take designs
# from the shuffle (map/story_gen.gd TRANSLATOR_BIOMES).
const BIOMES: Array = [1, 3, 5]
const SALT := 476

static var _deal_seed: int = 0
static var _deal: Array = []


# This run's designs in dealing order.
static func deal() -> Array:
	var s: int = int(Level.levelSeed)
	if _deal.is_empty() or s != _deal_seed:
		var rng: = RandomNumberGenerator.new()
		rng.seed = s * 31 + SALT
		var d: Array = DESIGNS.duplicate()
		for i in range(d.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var t = d[i]
			d[i] = d[j]
			d[j] = t
		_deal = d
		_deal_seed = s
	return _deal


# The design of the translator chamber whose top-left tile is `coord`.
static func design_at(coord: Vector2i) -> String:
	var b: int = -1
	if Level.map != null and Level.map.tileData != null:
		b = Level.map.tileData.get_biomev(coord)
	var i: int = BIOMES.find(b)
	if i < 0:
		i = posmod(b, DESIGNS.size())
	return str(deal()[i % DESIGNS.size()])


static func valid(design: String) -> bool:
	return DESIGNS.has(design)


static func icon(design: String) -> Texture2D:
	return _Assets.tex(DIR + "translator_%s.png" % (design if valid(design) else DESIGNS[0]))


static func sheet(design: String) -> Texture2D:
	return _Assets.tex(DIR + "chamber_%s.png" % (design if valid(design) else DESIGNS[0]))
