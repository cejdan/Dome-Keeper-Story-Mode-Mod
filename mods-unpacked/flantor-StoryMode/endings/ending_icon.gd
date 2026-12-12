extends VBoxContainer

# One icon of the loadout's Endings Achieved row (#484), and its caption: the
# ending's word ("Flee", "Defeat", "Communicate", "Fulfill Quota"), shown only
# while a keeper stands on the icon or the mouse is over it, and only once the
# ending is reached. A keeper focuses it the way it focuses the loadout's own
# choices (a Usable area); using it does nothing.

const USABLE = preload("res://content/shared/Usable.tscn")

var id: String
var reached: bool = false
var icon: TextureRect
var caption: Label
var _usable: Area2D
var _shape: RectangleShape2D
var _mouse: bool = false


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
	icon.mouse_filter = Control.MOUSE_FILTER_STOP
	icon.mouse_entered.connect(func(): _mouse = true)
	icon.mouse_exited.connect(func(): _mouse = false)
	add_child(icon)
	caption = caption_like.duplicate() if caption_like != null else Label.new()
	caption.name = "Caption"
	caption.text = "loadout.storymode.ending." + id
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Always laid out, so the row doesn't move when a caption shows; hidden by alpha.
	caption.modulate.a = 0.0
	add_child(caption)
	_usable = USABLE.instantiate()
	_shape = RectangleShape2D.new()
	# On this column (the Usable asks its parent canFocusUse and brightens it
	# while focused, as vanilla's choices do), over the icon.
	add_child(_usable)
	_usable.get_node("CollisionShape2D").shape = _shape


func set_reached(on: bool, texture: Texture2D) -> void:
	reached = on
	icon.texture = texture
	set_meta("reached", on)


func shown() -> bool:
	return reached and is_visible_in_tree() and (_mouse or (_usable != null and _usable.focussed))


func _process(delta: float) -> void:
	var centre: Vector2 = icon.position + icon.size * 0.5
	if _usable.position != centre or _shape.size != icon.size:
		_usable.position = centre
		_shape.size = icon.size
	var target: float = 1.0 if shown() else 0.0
	caption.modulate.a = move_toward(caption.modulate.a, target, delta * 6.0)
	icon.modulate = Color(1.25, 1.25, 1.25) if _mouse and reached else Color.WHITE


# --- what the keeper's Usable asks --------------------------------------------

func canFocusUse(_keeper) -> bool:
	return reached and is_visible_in_tree()


func useHit(_keeper) -> bool:
	return false


func useHold(_keeper) -> bool:
	return false
