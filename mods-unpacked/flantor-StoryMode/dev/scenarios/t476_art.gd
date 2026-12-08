extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 476: the community artist's textures in the running game. A translator
# chamber found, opening (a frame burst) and open, the translator taken; the
# B1 miner bones in the rock and drilled out. Checks that the chamber plays the
# new sheet with vanilla's animations and that the bones' tile, drop and carry
# art are the new files. Shots carry the screen spot of each piece (notes
# "spot <label>") for close crops. `-Extra "--palette=palette_2_1"` for another
# world's palette.

const Bones = preload("res://mods-unpacked/flantor-StoryMode/data/bones.gd")
static var _Bones = Bones  # calls go through this: lazy_preload makes const-preload calls slow
const CarryArt = preload("res://mods-unpacked/flantor-StoryMode/util/carry_art.gd")
static var _CarryArt = CarryArt  # calls go through this: lazy_preload makes const-preload calls slow
const TranslatorChamber = preload("res://mods-unpacked/flantor-StoryMode/map/TranslatorChamber.gd")

const ITEMS := "res://mods-unpacked/flantor-StoryMode/art/items/"


func boot() -> Dictionary:
	return {"seed": 12345}


func _spot(h, label: String, world: Vector2) -> void:
	var vp: Viewport = Level.map.get_viewport()
	var p: Vector2 = vp.get_canvas_transform() * world
	h.note("spot " + label, {"x": p.x, "y": p.y, "zoom": vp.get_canvas_transform().get_scale().x})


func _chamber():
	var best = null
	for c in Level.map.find_children("*", "", true, false):
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("TranslatorChamber.gd"):
			if best == null or c.global_position.y < best.global_position.y:
				best = c
	return best


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.wait(1.0)
	h.disable_waves()
	h.set_inv("money", 10000000)
	for n in range(1, 5):
		await h.buy("storyheatshield%d" % n)
	h.set_inv("money", 0)

	# The translator chamber.
	var ch = _chamber()
	h.check("a translator chamber is on the map", ch != null)
	if ch == null:
		return
	var at: Vector2i = Level.map.getTileCoord(ch.global_position + Vector2(12, 12))
	await h.dig_room(at + Vector2i(-3, -3), at + Vector2i(4, -1))
	await h.reveal([at, at + Vector2i(1, 0), at + Vector2i(0, 1), at + Vector2i(1, 1)])
	await h.teleport_tile(at + Vector2i(-2, -1))
	await h.wait(1.0)
	var spr: AnimatedSprite2D = ch.get_node("Sprite2D")
	var sheet: Texture2D = load("res://mods-unpacked/flantor-StoryMode/util/assets.gd").tex(ITEMS + "translator_chamber_sheet.png")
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
	h.check("the chamber plays the new sheet, frame for frame in vanilla's layout", bad.is_empty() and sheet != null, bad)
	h.check("vanilla's own gadget chamber frames are untouched", (vanilla.get_frame_texture("default", 0) as AtlasTexture).atlas.resource_path.ends_with("gadget_chamber_sheet.png"))
	_spot(h, "chamber_closed", ch.global_position + Vector2(24, 24))
	await h.shot("chamber_closed")
	for c: Vector2i in [at, at + Vector2i(1, 0), at + Vector2i(0, 1), at + Vector2i(1, 1)]:
		var t = Level.map.getTile(Vector2(c))
		if t != null:
			Level.map.destroyTile("team1", "", t)
	_spot(h, "chamber_opening", ch.global_position + Vector2(24, 24))
	await h.burst("chamber_opening", 24, 3)
	await h.until(func(): return ch.currentState == ch.State.OPEN, 8.0)
	await h.wait(0.5)
	h.check("the chamber opens", ch.currentState == ch.State.OPEN, ch.currentState)
	h.check("the open chamber holds the new translator", ch.get_node("SocketedGizmo").visible and ch.get_node("SocketedGizmo").texture.get_size() == Vector2(18, 18))
	_spot(h, "chamber_open", ch.global_position + Vector2(24, 24))
	await h.shot("chamber_open")
	ch.registerHit("player1")
	await h.wait(1.0)
	var carried: Array = h.keeper().carriedCarryables.filter(func(c): return is_instance_valid(c) and c.type == "translator")
	h.check("the keeper carries the translator", carried.size() == 1, carried.size())
	_spot(h, "translator_carried", h.keeper().global_position)
	_spot(h, "chamber_empty", ch.global_position + Vector2(24, 24))
	await h.shot("translator_carried")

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
	var drop = null
	for d in Level.drops.find_children("*", "", true, false):
		if d.get("type") == Bones.TYPE and not d.absorbed:
			drop = d
	h.check("the bones drop wears the new 10x10 art", drop != null and drop.get_node("Sprite2D").texture.get_size() == Vector2(10, 10))
	if drop != null:
		_spot(h, "bones_drop", drop.global_position)
	await h.shot("bones_drop")
	var carry: Texture2D = _CarryArt.of(Bones.TYPE)
	h.check("a carrier holds the new 8x8 mini bones", carry != null and carry.get_size() == Vector2(8, 8))
	h.note("palette", Level.loadout.palette)
