extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# The next digger's landing (#478), in the level itself, on every player's own
# game: the old dome is gone, and a new one crashes down where it stood, over
# the mine this run dug (vanilla's landing, stages/landing/Impact.tscn). The
# cameras stay on it through the end screen, whose Show Mine button then works
# as after any run. Nobody steps out: the new keeper isn't shown.

const NAME := "StoryPactLanding"

var stays: bool = true               # journey.gd: the level stays in view after it
var impact = null
var shot = null
var dome = null
var words: Node2D                    # journey.gd play_world: none are spoken
var _keepers: Array = []
var landed: bool = false


static func find():
	return Level.map.get_node_or_null(NAME) if Level.map != null and is_instance_valid(Level.map) else null


func setup() -> bool:
	dome = Level.getDome("team1")
	if dome == null or not is_instance_valid(dome):
		return false
	name = NAME
	process_mode = Node.PROCESS_MODE_ALWAYS
	return true


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 0.7)
	words = self
	for k in Keepers.getAll():
		if is_instance_valid(k):
			_keepers.append(k)
	shot = load("res://mods-unpacked/flantor-StoryMode/endings/surface_shot.gd").new()
	if shot.setup():
		add_child(shot)
		shot.frame(0.0, 78.0, 640.0, 360.0, 0.05)
	else:
		shot.free()
		shot = null
	# a new dome: no cracks in it
	if dome.get("cracks_overlay") != null:
		dome.cracks_overlay.hide()
	# vanilla's gag under a dome about to land: a loaded save still has it
	for w in Level.worldsByTeamId.values():
		w.domeImpact()
	impact = load("res://stages/landing/Impact.tscn").instantiate()
	impact.dome = dome
	impact.revealed.connect(_revealed)
	Level.viewports.addElement(impact)
	mark("sky")


func _revealed() -> void:
	landed = true
	mark("landed")
	_nobody()


func _nobody() -> void:
	for k in _keepers:
		if is_instance_valid(k):
			k.visible = false


func tick(delta: float) -> void:
	_advance(delta, "")
	_nobody()
	if t >= Pact.LANDED_S and landed:
		over = true


# The end screen may come with someone still showing keepers.
func _process(_d: float) -> void:
	if landed:
		_nobody()
