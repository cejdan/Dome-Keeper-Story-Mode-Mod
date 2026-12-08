extends "res://content/map/chamber/gadget/GadgetChamber.gd"

# A translator chamber (#93): vanilla's gadget chamber holding a translator
# instead of a gadget. Placed by map/story_gen.gd (place_translators) as a 2x2
# of the gadget tile id in B2, B4 and B6; the Map extension hands this scene
# out for that id in Story Mode. Using it gives the keeper the translator,
# already carried.

#
# Art by a community artist (#476): the chamber's own sheet, vanilla's 22-frame
# layout with the translator drawn in from the opening on, and the translator
# that sits in the open chamber (it lines up with the sheet's last frame).
# Variants and how to swap them: art/tools/apply_contrib_art.py.

const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow

const SHEET := "res://mods-unpacked/flantor-StoryMode/art/items/translator_chamber_sheet.png"

# Vanilla's frames with every region read from our sheet; built once.
static var _frames: SpriteFrames = null


func _ready():
	super._ready()
	var frames: SpriteFrames = _translator_frames($Sprite2D.sprite_frames)
	if frames != null:
		$Sprite2D.sprite_frames = frames
	var tex: Texture2D = _Assets.tex("res://mods-unpacked/flantor-StoryMode/art/items/translator.png")
	if tex != null:
		$SocketedGizmo.texture = tex


static func _translator_frames(vanilla: SpriteFrames) -> SpriteFrames:
	if _frames != null:
		return _frames
	var sheet: Texture2D = _Assets.tex(SHEET)
	if sheet == null or vanilla == null:
		return null
	var out: = SpriteFrames.new()
	for anim: StringName in vanilla.get_animation_names():
		if not out.has_animation(anim):
			out.add_animation(anim)
		out.set_animation_loop(anim, vanilla.get_animation_loop(anim))
		out.set_animation_speed(anim, vanilla.get_animation_speed(anim))
		for i in vanilla.get_frame_count(anim):
			var src: = vanilla.get_frame_texture(anim, i) as AtlasTexture
			if src == null:
				return null
			var at: = AtlasTexture.new()
			at.atlas = sheet
			at.region = src.region
			out.add_frame(anim, at, vanilla.get_frame_duration(anim, i))
	_frames = out
	return _frames
