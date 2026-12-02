extends "res://content/keeper/keeper3/Kunai.gd"

# The Infiltrator's kunai hurt Velle (#459). Velle is drawn, not a body, so a
# kunai used to fly straight through the boss. In flight it now asks the boss
# director each frame whether it passed an eye stalk or the great eye, and
# explodes there; every kunai explosion (that one, a wall hit, the end of its
# range) goes to the director like a bomb's. Outside the boss fight both calls
# do nothing and the kunai is vanilla.

const DIRECTOR := "res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd"
static var _Director = null

var _story_from := Vector2.INF


static func _director():
	if _Director == null:
		_Director = load(DIRECTOR)
	return _Director


func _physics_process(delta: float) -> void:
	if not has_hit and not exploded and Level.initialized and not GameWorld.paused:
		if _story_from != Vector2.INF:
			var at: Vector2 = _director().kunai_meets(_story_from, global_position)
			if at != Vector2.INF:
				global_position = at
				explode()
				return
		_story_from = global_position
	super(delta)


func explode(direction := Vector2.ZERO):
	if not exploded:
		# A shuriken's radius is in tiles (its upgrade); 24 px a tile, like the blaster.
		var r: float = radius * 24.0 + 10.0 if charged else 0.0
		_director().explosion_at(global_position, "shuriken" if charged else "kunai", r)
	super(direction)
