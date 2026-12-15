extends VBoxContainer

# One icon of the loadout's Endings Achieved row (#484), and its caption: the
# ending's word ("Flee", "Defeat", "Communicate", "Fulfill Quota"), shown under
# it once the ending is reached (the user, 2026-12-12); a dark icon has none.

var id: String
var reached: bool = false
var icon: TextureRect
var caption: Label


func setup(ending_id: String, px: float, caption_like: Label) -> void:
	id = ending_id
	name = ending_id
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)
	icon = TextureRect.new()
	icon.name = "Icon"
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * px
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	caption = caption_like.duplicate() if caption_like != null else Label.new()
	caption.name = "Caption"
	caption.text = "loadout.storymode.ending." + id
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Always laid out, so the row doesn't move as endings are reached; hidden by alpha.
	caption.modulate.a = 0.0
	add_child(caption)


func set_reached(on: bool, texture: Texture2D) -> void:
	reached = on
	icon.texture = texture
	caption.modulate.a = 1.0 if on else 0.0
	set_meta("reached", on)
