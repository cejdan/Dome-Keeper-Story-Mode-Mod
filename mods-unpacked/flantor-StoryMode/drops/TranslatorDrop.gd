extends "res://content/drop/Drop.gd"

# A translator (#93): the monsters' carved horn, carried home like a relic. It
# is delivered as one (drops/delivery.gd): its trigger answers the dome's relic
# socket, which floats it in and shrinks it into team1.inventory.translator;
# Storymode.gd installs it from there.
#
# It wears its chamber's design (#476, data/translator_art.gd). Fresh from the
# chamber, every peer finds that chamber where the drop spawned; after that the
# design travels with the drop: in the save (serialize) and to a peer that
# joins later (get_initial_data), since vanilla's spawn message has no room.

const TranslatorArt = preload("res://mods-unpacked/flantor-StoryMode/data/translator_art.gd")
static var _TranslatorArt = TranslatorArt  # calls go through this: lazy_preload makes const-preload calls slow
const Delivery = preload("res://mods-unpacked/flantor-StoryMode/drops/delivery.gd")
static var _Delivery = Delivery  # calls go through this: lazy_preload makes const-preload calls slow

# How far from a chamber's centre a fresh translator may spawn and still be its.
const FROM_CHAMBER_PX := 48.0

var design: String = ""


func _ready():
	var trigger: Node = get_node_or_null("DropEnterTrigger")
	if trigger != null:
		trigger.set_script(load("res://mods-unpacked/flantor-StoryMode/drops/StoryDropTrigger.gd"))
	super._ready()
	if design == "":
		set_design(_chamber_design())
	else:
		set_design(design)


func set_design(d: String) -> void:
	design = d if _TranslatorArt.valid(d) else str(_TranslatorArt.DESIGNS[0])
	var tex: Texture2D = _TranslatorArt.icon(design)
	if tex != null and has_node("Sprite2D"):
		$Sprite2D.texture = tex


func _chamber_design() -> String:
	if Level.map == null:
		return ""
	var best = null
	var best_d: float = FROM_CHAMBER_PX
	for c in get_tree().get_nodes_in_group("chamber"):
		if c.get("design") == null or str(c.design) == "":
			continue
		var d: float = (c.global_position + Vector2(24, 24)).distance_to(global_position)
		if d <= best_d:
			best = c
			best_d = d
	return str(best.design) if best != null else ""


func serialize() -> Dictionary:
	var d: Dictionary = super()
	d["story.design"] = design
	return d


func deserialize(data: Dictionary):
	super(data)
	set_design(str(data.get("story.design", "")))


func get_initial_data() -> PackedByteArray:
	return design.to_utf8_buffer()


func set_initial_data(buffer: PackedByteArray) -> void:
	set_design(buffer.get_string_from_utf8())


# Vanilla's stuck check misses a drop wedged against a frozen body (#327).
func processIndependantStuckResolver(delta):
	_Delivery.resolve_stuck(self, delta)
