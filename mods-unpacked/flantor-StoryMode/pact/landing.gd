extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# The next digger's landing (#478), in the level itself, on every player's own
# game: the old dome is gone, and a new one crashes down where it stood, over
# the mine this run dug (vanilla's landing, stages/landing/Impact.tscn). The
# cameras stay on it through the end screen, whose Show Mine button then works
# as after any run. The team is in it when it lands (#486 notes 3): the same
# keepers that finished the run, stood where a run starts them (the clones,
# in Fill Quota's ending; the players come home, in the pact's).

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
	_board()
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


# Every keeper into the new dome, where vanilla stands them at a run's start
# (LevelStage.getRandomKeeperStartPosition without the random): what they
# carry left behind in the mine. The same on every game, so peers agree.
# Impact hides them until the dust settles and shows them again.
func _board() -> void:
	var at: Vector2 = dome.getKeeperPosition()
	var n: int = _keepers.size()
	for i in n:
		var k = _keepers[i]
		for c in k.carriedCarryables.duplicate():
			if is_instance_valid(c):
				k.dropCarry(c)
		var pos: Vector2 = at + Vector2((i - (n - 1) / 2.0) * 9.0, 0.0)
		if k.techId == "keeper3":
			pos.y = -17.0
		k.teleport(pos)
		if "velocity" in k:
			k.velocity = Vector2.ZERO


func tick(delta: float) -> void:
	_advance(delta, "")
	if t >= Pact.LANDED_S and landed:
		over = true
