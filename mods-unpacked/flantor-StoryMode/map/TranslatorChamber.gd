extends "res://content/map/chamber/gadget/GadgetChamber.gd"

# A translator chamber (#93): vanilla's gadget chamber holding a translator
# instead of a gadget. Placed by map/story_gen.gd (place_translators) as a 2x2
# of the gadget tile id in B2, B4 and B6; the Map extension hands this scene
# out for that id in Story Mode. Using it gives the keeper the translator,
# already carried.
#
# Art by a community artist (#476): each chamber wears one of eight designs
# (data/translator_art.gd deals them out, a different one per chamber), its own
# sheet in vanilla's 22-frame layout with the translator drawn in, and that
# translator sitting in the open chamber (it lines up with the sheet's last
# frame).

const TranslatorArt = preload("res://mods-unpacked/flantor-StoryMode/data/translator_art.gd")
static var _TranslatorArt = TranslatorArt  # calls go through this: lazy_preload makes const-preload calls slow

# Vanilla's frames with every region read from a design's sheet, per design.
static var _frames: Dictionary = {}

var design: String = ""


func _ready():
	super._ready()
	# `coord` is set by place() (or a load) once the chamber is in the map.
	_apply_design.call_deferred()


func _apply_design() -> void:
	if not is_inside_tree():
		return
	design = _TranslatorArt.design_at(Vector2i(coord))
	var spr: AnimatedSprite2D = $Sprite2D
	var frames: SpriteFrames = _design_frames(design, spr.sprite_frames)
	if frames != null and frames != spr.sprite_frames:
		var anim: StringName = spr.animation
		var frame: int = spr.frame
		var playing: bool = spr.is_playing()
		spr.sprite_frames = frames
		spr.animation = anim
		spr.frame = frame
		if playing:
			spr.play(anim)
	var gizmo: Sprite2D = get_node_or_null("SocketedGizmo")
	var tex: Texture2D = _TranslatorArt.icon(design)
	if gizmo != null and tex != null:
		gizmo.texture = tex


static func _design_frames(d: String, vanilla: SpriteFrames) -> SpriteFrames:
	if _frames.has(d):
		return _frames[d]
	var sheet: Texture2D = _TranslatorArt.sheet(d)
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
	_frames[d] = out
	return out
