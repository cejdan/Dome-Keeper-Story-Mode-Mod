extends Node

# Too late after a suit death (endings/ending_director.gd play_too_late, the
# user's script pass 3): every local camera eases up to the dome and stays
# there while the lava breaks through at the surface (endgame/surface_breach.gd,
# its look only: no beat, no boarding window, the run is already lost), through
# the horror's last lines and the end screen. Freed with the level.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow

const NAME := "StorySurfaceShot"
const PAN_S := 1.6              # the ease up to the dome
const SHOT_W := 720.0           # world px the shot shows across at least ...
const SHOT_H := 400.0           # ... and down
const SHOT_UP := 70.0           # the shot's middle this far above the ground

var _cams: Array = []           # {"cam", "from", "z0"}
var _at: Vector2
var _t: float = 0.0


static func find(parent: Node):
	return parent.get_node_or_null(NAME) if parent != null else null


func setup() -> bool:
	var dome = Level.getDome("team1")
	if dome == null or not is_instance_valid(dome) or Level.viewports == null or not is_instance_valid(Level.viewports):
		return false
	name = NAME
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100      # after the cameras' own follow
	_at = dome.global_position + Vector2(0, -SHOT_UP)
	for k in _Story.local_keepers():
		if k == null or not is_instance_valid(k):
			continue
		var cam = Level.viewports.getPlayerCam(k.playerId)
		if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
			continue
		_cams.append({"cam": cam, "from": cam.global_position, "z0": cam.zoom.x})
	return not _cams.is_empty()


func _zoom(cam) -> float:
	var vs: Vector2 = cam.get_viewport_rect().size
	return clampf(minf(vs.x / SHOT_W, vs.y / SHOT_H), 0.5, 4.0)


func _process(delta: float) -> void:
	_t += delta
	var u: float = clampf(_t / PAN_S, 0.0, 1.0)
	var s: float = u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	for c: Dictionary in _cams:
		var cam = c["cam"]
		if not is_instance_valid(cam):
			continue
		cam.global_position = (c["from"] as Vector2).lerp(_at, s)
		var z: float = exp(lerpf(log(float(c["z0"])), log(_zoom(cam)), s))
		cam.zoom = Vector2(z, z)
