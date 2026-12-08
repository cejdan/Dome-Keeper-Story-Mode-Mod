extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 476: the community artist's textures in the running game. Every
# translator chamber (B2, B4, B6) wears a different design, dealt by the seed:
# found, opening (a frame burst), open; the translator taken wears its chamber's
# design. A 20-seed deal check: three different designs per run. The B1 miner
# bones in the rock and drilled out. Ends with the translators set down (one
# moved far from its chamber) and saves slot 176 for t476_reload. Shots carry
# the screen spot of each piece (notes "spot <label>") for close crops.
# `-Extra "--palette=palette_3_1"` for another world's palette.

const Bones = preload("res://mods-unpacked/flantor-StoryMode/data/bones.gd")
static var _Bones = Bones  # calls go through this: lazy_preload makes const-preload calls slow
const CarryArt = preload("res://mods-unpacked/flantor-StoryMode/util/carry_art.gd")
static var _CarryArt = CarryArt  # calls go through this: lazy_preload makes const-preload calls slow
const TranslatorArt = preload("res://mods-unpacked/flantor-StoryMode/data/translator_art.gd")
static var _TranslatorArt = TranslatorArt  # calls go through this: lazy_preload makes const-preload calls slow

const SLOT := 176


func boot() -> Dictionary:
	return {"seed": 12345}


func _spot(h, label: String, world: Vector2) -> void:
	var vp: Viewport = Level.map.get_viewport()
	var p: Vector2 = vp.get_canvas_transform() * world
	h.note("spot " + label, {"x": p.x, "y": p.y})


static func chambers() -> Array:
	var out: Array = []
	for c in Level.map.find_children("*", "", true, false):
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("TranslatorChamber.gd"):
			out.append(c)
	out.sort_custom(func(a, b): return a.global_position.y < b.global_position.y)
	return out


static func translators() -> Array:
	var out: Array = []
	for d in Level.drops.find_children("*", "", true, false):
		if d.get("type") == "translator" and not d.absorbed:
			out.append(d)
	return out


# The chamber plays design `d`'s sheet, frame for frame in vanilla's layout.
static func frames_ok(ch, d: String) -> Array:
	var spr: AnimatedSprite2D = ch.get_node("Sprite2D")
	var sheet: Texture2D = _TranslatorArt.sheet(d)
	var vanilla: SpriteFrames = load("res://content/map/chamber/gadget/GadgetChamber_spriteframes.tres")
	var bad: Array = []
	for anim in vanilla.get_animation_names():
		if spr.sprite_frames.get_frame_count(anim) != vanilla.get_frame_count(anim):
			bad.append([anim, "count"])
			continue
		for i in vanilla.get_frame_count(anim):
			var a: AtlasTexture = spr.sprite_frames.get_frame_texture(anim, i)
			var v: AtlasTexture = vanilla.get_frame_texture(anim, i)
			if a.atlas != sheet or a.region != v.region:
				bad.append([anim, i])
	return bad


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.wait(1.0)
	h.disable_waves()
	h.set_inv("money", 10000000)
	for n in range(1, 5):
		await h.buy("storyheatshield%d" % n)
	h.set_inv("money", 0)

	# The deal over 20 seeds: three different designs each run, and the runs differ.
	var deals: Dictionary = {}
	var bad_deal: Array = []
	var seed0: int = Level.levelSeed
	for s in 20:
		Level.levelSeed = 9000 + s
		var d: Array = _TranslatorArt.deal().slice(0, 3)
		var uniq: Dictionary = {}
		for x in d:
			uniq[x] = true
		if uniq.size() != 3:
			bad_deal.append([9000 + s, d])
		deals[str(d)] = true
	Level.levelSeed = seed0
	h.check("20 seeds: three different designs per run", bad_deal.is_empty(), bad_deal)
	h.check("20 seeds: the runs get different deals", deals.size() >= 15, deals.size())

	var chs: Array = chambers()
	h.check("3 translator chambers", chs.size() == 3, chs.size())
	var designs: Array = chs.map(func(c): return c.design)
	h.note("designs", designs)
	h.check("each chamber has a different design", designs.size() == 3 and designs[0] != designs[1] and designs[1] != designs[2] and designs[0] != designs[2], designs)
	h.check("the designs are this seed's deal, B2/B4/B6 in order", designs == _TranslatorArt.deal().slice(0, 3), [designs, _TranslatorArt.deal()])
	var taken: Array = []
	for i in chs.size():
		var ch = chs[i]
		var at: Vector2i = Vector2i(ch.coord)
		await h.dig_room(at + Vector2i(-3, -3), at + Vector2i(4, -1))
		await h.reveal([at, at + Vector2i(1, 0), at + Vector2i(0, 1), at + Vector2i(1, 1)])
		await h.teleport_tile(at + Vector2i(-2, -1))
		await h.wait(1.0)
		h.check("chamber %d plays design %s's sheet" % [i + 1, ch.design], frames_ok(ch, ch.design).is_empty(), frames_ok(ch, ch.design))
		for c: Vector2i in [at, at + Vector2i(1, 0), at + Vector2i(0, 1), at + Vector2i(1, 1)]:
			var t = Level.map.getTile(Vector2(c))
			if t != null:
				Level.map.destroyTile("team1", "", t)
		if i == 0:
			_spot(h, "chamber_opening", ch.global_position + Vector2(24, 24))
			await h.burst("chamber_opening", 24, 3)
		await h.until(func(): return ch.currentState == ch.State.OPEN, 8.0)
		await h.wait(0.5)
		h.check("chamber %d opens holding its translator" % (i + 1), ch.currentState == ch.State.OPEN and ch.get_node("SocketedGizmo").texture == _TranslatorArt.icon(ch.design))
		_spot(h, "chamber%d_open" % (i + 1), ch.global_position + Vector2(24, 24))
		await h.shot("chamber%d_open" % (i + 1))
		var before: Array = translators()
		ch.registerHit("player1")
		await h.wait(1.0)
		var fresh: Array = translators().filter(func(d): return not before.has(d))
		var drop = fresh[0] if fresh.size() == 1 else null
		h.check("translator %d wears its chamber's design %s" % [i + 1, ch.design], drop != null and drop.design == ch.design and drop.get_node("Sprite2D").texture == _TranslatorArt.icon(ch.design), drop.design if drop else null)
		if drop != null:
			_spot(h, "translator%d" % (i + 1), drop.global_position)
		await h.shot("translator%d_carried" % (i + 1))
		if drop != null:
			taken.append(drop)
			Level.drops.network_drop(drop, "player1")
			await h.wait(0.5)

	# The B1 miner bones.
	var placed: Array = Level.map.tileData.get_meta("story_bones", [])
	placed.sort_custom(func(a, b): return int(a[2]) < int(b[2]))
	var bat: Vector2i = Vector2i(int(placed[0][0]), int(placed[0][1]))
	await h.dig_room(bat + Vector2i(-2, -3), bat + Vector2i(2, -1))
	await h.teleport_tile(bat + Vector2i(-1, -1))
	await h.reveal([bat])
	await h.wait(1.2)
	var tile = Level.map.getTile(Vector2(bat))
	h.check("the bones tile draws from the new sheet", tile != null and tile.res_sprite.texture == _Bones.sheet())
	_spot(h, "bones_tile", Level.map.getTilePos(bat))
	await h.shot("bones_tile")
	Level.map.destroyTile("team1", "", tile)
	await h.wait(0.6)
	var bones = null
	for d in Level.drops.find_children("*", "", true, false):
		if d.get("type") == Bones.TYPE and not d.absorbed:
			bones = d
	h.check("the bones drop wears the new 10x10 art", bones != null and bones.get_node("Sprite2D").texture.get_size() == Vector2(10, 10))
	if bones != null:
		_spot(h, "bones_drop", bones.global_position)
	await h.shot("bones_drop")
	var carry: Texture2D = _CarryArt.of(Bones.TYPE)
	h.check("a carrier holds the new 8x8 mini bones", carry != null and carry.get_size() == Vector2(8, 8))

	# For t476_reload: the last translator far from every chamber, by the bones.
	if taken.size() == 3:
		var far = taken[2]
		far.global_position = Level.map.getTilePos(bat + Vector2i(1, -1))
		far.linear_velocity = Vector2.ZERO
		await h.wait(1.0)
	var saved: Array = []
	for d in translators():
		saved.append({"design": d.design, "x": d.global_position.x, "y": d.global_position.y})
	h.note("saved translators", saved)
	h.note("saved designs", {"chambers": designs})
	await SaveGame.saveGame("singleplayer", SLOT, true)
	await h.wait(1.0)
	h.note("palette", Level.loadout.palette)
