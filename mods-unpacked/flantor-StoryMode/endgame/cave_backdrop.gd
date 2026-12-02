extends Node2D

# The deep-cave backdrop behind the lava ocean (#391, End game 2.0 map #363).
# Values in data/cave_backdrop.gd, the look in endgame/cave_backdrop.gdshader,
# the art from art/tools/make_backdrop_art.py (art/backdrop/far, mid, near).
#
# Over the ocean's air band (the rows between its rock ceiling and the lava)
# the plain cave background gives way to a view into a deep cave far behind
# the play area: a lava-lit haze, columns and stalactites, a far lava sea on
# the horizon with lava falls into it, giant tentacles rising out of it, and
# a near fringe of stalactites and a low shore. The ship the horror holds
# (endgame/ship.gd) is drawn small and hazy in it, between the back and the
# front layer, so it reads as far away and out of reach. Nothing here
# collides or plays: two rects with one shader each, behind the rock.
#
# The ocean's states: chained, the band shows it; the rising lava (#369)
# floods the band and covers it; drained for the maze (#370), it shows over
# the pool behind the maze, dimmed a little, and its shore fades into the
# cave's own background lower down.
#
# Every peer builds its own from the map facts; purely visual.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow
const BD = preload("res://mods-unpacked/flantor-StoryMode/data/cave_backdrop.gd")

const NAME := "StoryCaveBackdrop"
const T := 24.0
const SHADER := "res://mods-unpacked/flantor-StoryMode/endgame/cave_backdrop.gdshader"
const ART := "res://mods-unpacked/flantor-StoryMode/art/backdrop/"
const MAZE_KEY := "team1.story.maze"     # endgame/maze.gd KEY

var seen: bool = false
var band_top: float = 0.0          # world y of the ocean ceiling's bottom
var horizon_y: float = 0.0         # world y of the far sea's horizon
var lava_y: float = 0.0            # world y of the near lava's surface
var anchor_x: float = 0.0          # world x of the far ship (the parallax's zero)
var rect: Rect2                    # where it is drawn (this node's space = the map's)
var proc_us: int = 0

var _back: Node2D = null
var _front: Node2D = null
var _mats: Array = []
var _probe: Array = []
var _seen_acc: float = 0.0
var _alpha: float = 0.0
var _dim: float = 0.0
var _dim_to: float = 0.0
var _state_acc: float = 0.0


static func find():
	if Level.map == null or not is_instance_valid(Level.map):
		return null
	return Level.map.get_node_or_null(NAME)


func setup(map) -> bool:
	var td = map.tileData
	var om: Dictionary = td.get_meta("story_ocean", {})
	if om.is_empty() or not td.has_meta("story_boss_chamber"):
		return false
	name = NAME
	var ch: Rect2i = td.get_meta("story_boss_chamber")
	var top: int = int(om["top"])
	var ceiling: int = int(om["ceiling"])
	lava_y = map.getTilePos(Vector2(0, top)).y - T * 0.5
	band_top = map.getTilePos(Vector2(0, ceiling)).y + T * 0.5
	anchor_x = map.getTilePos(Vector2(ch.position.x, top)).x - T * 0.5 + float(ch.size.x) * T * 0.5
	# The art's rows are drawn for a band of 4 rows (96 px); a band of another
	# height keeps the art's top at the ceiling and its shore at the lava.
	var origin := Vector2(anchor_x - BD.ART_SHIP_X, band_top - BD.ART_BT)
	horizon_y = origin.y + BD.ART_HZ
	var x0: float = map.getTilePos(Vector2(int(om["x0"]), top)).x - T * 0.5 - BD.SIDE_PAD
	var x1: float = map.getTilePos(Vector2(int(om["x1"]), top)).x + T * 0.5 + BD.SIDE_PAD
	var bottom: float = lava_y + BD.BOTTOM_PAD
	rect = Rect2(x0, origin.y, x1 - x0, bottom - origin.y)
	var far: Texture2D = _Assets.tex(ART + "far.png")
	var mid: Texture2D = _Assets.tex(ART + "mid.png")
	var near: Texture2D = _Assets.tex(ART + "near.png")
	if far == null or mid == null or near == null:
		return false
	var shader: Shader = load(SHADER)
	_back = _layer("Back", shader, 0, BD.Z_BACK, origin, far, mid, near)
	_front = _layer("Front", shader, 1, BD.Z_FRONT, origin, far, mid, near)
	# Seen once any of the air band is in sight.
	for y in range(ceiling + 1, top):
		for x in range(int(om["x0"]), int(om["x1"]) + 1, 2):
			_probe.append(Vector2(x, y))
	_set_alpha(0.0)
	ModLoaderLog.info("Cave backdrop: %s, horizon at y %.0f" % [str(rect), horizon_y], _Story.LOG)
	return true


func _layer(n: String, shader: Shader, which: int, z: int, origin: Vector2, far: Texture2D, mid: Texture2D, near: Texture2D) -> Node2D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("far_tex", far)
	mat.set_shader_parameter("mid_tex", mid)
	mat.set_shader_parameter("near_tex", near)
	mat.set_shader_parameter("layer", which)
	mat.set_shader_parameter("origin", origin)
	mat.set_shader_parameter("anchor_x", anchor_x)
	mat.set_shader_parameter("tex_size", Vector2(BD.TEX_W, BD.TEX_H))
	mat.set_shader_parameter("par_far", BD.PARALLAX_FAR)
	mat.set_shader_parameter("par_mid", BD.PARALLAX_MID)
	mat.set_shader_parameter("hz", float(BD.ART_HZ))
	mat.set_shader_parameter("ll", float(BD.ART_LL))
	mat.set_shader_parameter("top_fade", BD.TOP_FADE)
	mat.set_shader_parameter("far_stop", BD.FAR_STOP)
	mat.set_shader_parameter("sway_px", BD.SWAY_PX)
	mat.set_shader_parameter("sway_speed", BD.SWAY_SPEED)
	mat.set_shader_parameter("pulse", BD.PULSE)
	mat.set_shader_parameter("fall_speed", BD.FALL_SPEED)
	mat.set_shader_parameter("clock", BD.CLOCK)
	_mats.append(mat)
	var r := _Rect.new()
	r.name = n
	r.rect = rect
	r.material = mat
	r.z_as_relative = false
	r.z_index = z
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(r)
	return r


# The shader works in global px: the map's own offset, if any, goes in here.
func _ready() -> void:
	var g: Transform2D = get_global_transform()
	for m in _mats:
		m.set_shader_parameter("origin", g * Vector2(anchor_x - BD.ART_SHIP_X, band_top - BD.ART_BT))
		m.set_shader_parameter("anchor_x", (g * Vector2(anchor_x, 0.0)).x)


func _set_alpha(a: float) -> void:
	_alpha = a
	for m in _mats:
		m.set_shader_parameter("alpha", a)
	var show: bool = a > 0.0
	if _back != null and _back.visible != show:
		_back.visible = show
		_front.visible = show


func _set_dim(d: float) -> void:
	_dim = d
	for m in _mats:
		m.set_shader_parameter("dim", d)


func _process(delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	if not seen:
		_seen_acc += delta
		if _seen_acc >= BD.SEEN_EVERY:
			_seen_acc = 0.0
			seen = _band_seen()
	elif _alpha < 1.0:
		_set_alpha(minf(1.0, _alpha + delta / BD.FADE_IN_S))
	_state_acc += delta
	if _state_acc >= 0.5:
		_state_acc = 0.0
		var ms: String = str(Data.ofOr(MAZE_KEY, ""))
		_dim_to = BD.MAZE_DIM if ms == "rise" or ms == "up" else 0.0
	if _dim != _dim_to:
		_set_dim(move_toward(_dim, _dim_to, delta * BD.MAZE_DIM / BD.DIM_S))
	proc_us += Time.get_ticks_usec() - t0


func _band_seen() -> bool:
	var vis: Dictionary = Level.map.visibleTileCoords
	for c in _probe:
		if vis.has(c):
			return true
	return false


# Shows it at once (a scenario, or a view that needs it now).
func show_now() -> void:
	seen = true
	_set_alpha(1.0)


# One rect, drawn by the shader (its canvas rect is the drawn rect, so it is
# culled off every view by itself).
class _Rect extends Node2D:
	var rect: Rect2

	func _draw() -> void:
		draw_rect(rect, Color.WHITE)
