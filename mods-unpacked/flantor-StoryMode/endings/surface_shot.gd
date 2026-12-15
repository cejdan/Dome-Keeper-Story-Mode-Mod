extends Node

# The endings' surface shot (endings/ending_director.gd): every local camera
# eases up to the dome and stays there, for the flee ending (#433: the ship
# lifts off, the lava breaks through, the horror rises) and the too-late
# ending (#424, #434: the lava breaks through and takes the ship, the horror
# rises), through the horror's last lines and the end screen. `frame()` moves
# the shot (the pull back as the horror rises). Freed with the level.
# The end screen's Show Mine view moves the camera itself (vanilla's
# CameraMineViewInputProcessor): from the moment it opens, the shot lets go of
# the cameras for good (#446: it held them, so the arrow keys did nothing).

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow

const NAME := "StorySurfaceShot"
const PAN_S := 1.6              # the ease up to the dome
const SHOT_W := 720.0           # world px the shot shows across at least ...
const SHOT_H := 400.0           # ... and down
const SHOT_UP := 70.0           # the shot's middle this far above the ground

var _cams: Array = []           # {"cam", "from", "z0"}
var _dome: Vector2
var _at: Vector2
var _w: float = SHOT_W
var _h: float = SHOT_H
var _pan_s: float = PAN_S
var _t: float = 0.0
var max_zoom: float = 4.0
var released: bool = false      # the mine view took the cameras (#446)


static func find(parent: Node):
	return parent.get_node_or_null(NAME) if parent != null else null


func setup() -> bool:
	var dome = Level.getDome("team1")
	if dome == null or not is_instance_valid(dome) or Level.viewports == null or not is_instance_valid(Level.viewports):
		return false
	name = NAME
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100      # after the cameras' own follow
	_dome = dome.global_position
	_at = _dome + Vector2(0, -SHOT_UP)
	for k in _Story.local_keepers():
		if k == null or not is_instance_valid(k):
			continue
		var cam = Level.viewports.getPlayerCam(k.playerId)
		if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
			continue
		_cams.append({"cam": cam, "from": cam.global_position, "z0": cam.zoom.x})
	return not _cams.is_empty()


# Eases every camera from where it is now to a shot `dx` right of the dome's
# middle and `up` over it, at least `w` x `h` world px, over `secs`.
func frame(dx: float, up: float, w: float, h: float, secs: float) -> void:
	for c: Dictionary in _cams:
		var cam = c["cam"]
		if is_instance_valid(cam):
			c["from"] = cam.global_position
			c["z0"] = cam.zoom.x
	_at = _dome + Vector2(dx, -up)
	_w = w
	_h = h
	_pan_s = maxf(0.05, secs)
	_t = 0.0


# Shows all of the shot; a narrow view (a split one) shows at most a fifth
# more of it top to bottom and crops the sides instead (the surface's
# backdrop ends not far over the shot).
func _zoom(cam) -> float:
	var vs: Vector2 = cam.get_viewport_rect().size
	var z: float = minf(vs.x / _w, vs.y / _h)
	z = maxf(z, vs.y / (_h * 1.2))
	return clampf(z, 0.5, max_zoom)


# The end screen is up but hidden: vanilla's mine view is open.
static func mine_view_open() -> bool:
	var stage = Level.stage
	if stage == null or not is_instance_valid(stage) or not ("endingPanel" in stage):
		return false
	var panel = stage.endingPanel
	return panel != null and is_instance_valid(panel) and not panel.visible


func _process(delta: float) -> void:
	if released:
		return
	if mine_view_open():
		released = true
		ModLoaderLog.info("Surface shot: the mine view has the cameras", Story.LOG)
		return
	_t += delta
	var u: float = clampf(_t / _pan_s, 0.0, 1.0)
	var s: float = u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	for c: Dictionary in _cams:
		var cam = c["cam"]
		if not is_instance_valid(cam):
			continue
		cam.global_position = (c["from"] as Vector2).lerp(_at, s)
		var z: float = exp(lerpf(log(float(c["z0"])), log(_zoom(cam)), s))
		cam.zoom = Vector2(z, z)
