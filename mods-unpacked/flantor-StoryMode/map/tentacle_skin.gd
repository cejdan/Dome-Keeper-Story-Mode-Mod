extends Node2D

# The look of one tentacle (#371): a tube along a line of joints, drawn by
# map/tentacle_skin.gdshader. Every tentacle of the end game wears it: the
# climbable rigs (map/tentacle_rig.gd: the ocean's two, #364, and the maze's,
# #370), the giant coil round the ship and its free tip (endgame/ship.gd,
# #368) and the arm that sets the ship down (endgame/last_chain.gd, #367).
#
#   set_profile(half_widths, arc_lengths)   the shape along the joints (once,
#                                           or when the joint count changes)
#   set_points(points)                      where the joints are now (this
#                                           node's space); the only per-frame
#                                           call a moving tentacle needs
#   set_path(points, half_widths)           both, arc lengths measured along
#
# The mesh is a straight strip built once per joint count and bent on the GPU,
# so a moving tentacle costs one uniform upload a frame and no redraw. Its
# canvas rect is a custom one (`set_cull`): the strip's own vertices are in
# joint units and say nothing about where it is drawn.
#
# Animated only from the shader's own clock (a slow swell, suckers, glints),
# so every peer and both split views show the same tentacle doing the same.

const SHADER := "res://mods-unpacked/flantor-StoryMode/map/tentacle_skin.gdshader"
const MAXJ := 128
const ROW_PX := 8.0              # the strip gets a row about every this many px

static var _shader: Shader = null

var mat: ShaderMaterial
var joints: int = 0              # joints the profile has
var _built: Vector3i = Vector3i(-1, 0, 0)   # joints, first and last skipped, the drawn mesh is for
var _sub: int = 1
# Ghost joints: a first or last joint that only steers the tube's end (a
# neighbouring run's joint), so runs drawn apart meet without a seam.
var skip_first: bool = false
var skip_last: bool = false
var _cull: Rect2 = Rect2(-8192, -8192, 16384, 16384)


static func shader() -> Shader:
	if _shader == null:
		_shader = load(SHADER)
	return _shader


func _init() -> void:
	mat = ShaderMaterial.new()
	mat.shader = shader()
	material = mat


func _ready() -> void:
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, _cull)


# The rect (this node's space) the tentacle can be anywhere in: off every view,
# it isn't drawn.
func set_cull(r: Rect2) -> void:
	_cull = r
	if is_inside_tree():
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, _cull)


func set_profile(hws: PackedFloat32Array, ss: PackedFloat32Array) -> void:
	var n: int = mini(hws.size(), MAXJ)
	var jw := PackedVector2Array()
	jw.resize(n)
	var max_ds: float = 1.0
	for i in n:
		jw[i] = Vector2(hws[i], ss[i])
		if i > 0:
			max_ds = maxf(max_ds, ss[i] - ss[i - 1])
	joints = n
	mat.set_shader_parameter("jw", jw)
	mat.set_shader_parameter("jn", n)
	var sub: int = clampi(int(ceil(max_ds / ROW_PX)), 1, 8)
	if Vector3i(n, int(skip_first), int(skip_last)) != _built or sub != _sub:
		_sub = sub
		queue_redraw()


func set_points(pts: PackedVector2Array) -> void:
	mat.set_shader_parameter("jp", pts)


# Points and half widths; arc lengths measured along the points from `s0`
# (a tentacle drawn in pieces passes each piece's start, so its creases and
# swells run on across the joins). `ghosts` (x first, y last): that end's
# point is a neighbouring run's joint, not drawn, only steering the end.
func set_path(pts: PackedVector2Array, hws: PackedFloat32Array, s0: float = 0.0, ghosts: Vector2i = Vector2i.ZERO) -> void:
	skip_first = ghosts.x != 0 and pts.size() > 2
	skip_last = ghosts.y != 0 and pts.size() > 2 + int(skip_first)
	var n: int = mini(pts.size(), MAXJ)
	if n < 2:
		visible = false
		return
	visible = true
	var ss := PackedFloat32Array()
	ss.resize(n)
	var acc: float = s0
	for i in n:
		if i > 0:
			acc += pts[i].distance_to(pts[i - 1])
		ss[i] = acc
	if n < pts.size():
		pts = pts.slice(0, n)
	set_profile(hws, ss)
	set_points(pts)


func set_param(key: String, value) -> void:
	mat.set_shader_parameter(key, value)


# `pts` and `hws` with a rounded end: a dome as wide as the last joint, on
# past it along the last step (`first`: before the first joint instead).
# [points, half widths, px added before the first joint]
static func capped(pts: PackedVector2Array, hws: PackedFloat32Array, first: bool = false) -> Array:
	var p := PackedVector2Array(pts)
	var w := PackedFloat32Array(hws)
	var n: int = p.size()
	if n < 2:
		return [p, w, 0.0]
	var end: int = 0 if first else n - 1
	var d: Vector2 = (p[0] - p[1]).normalized() if first else (p[n - 1] - p[n - 2]).normalized()
	var r: float = w[end]
	for deg in [30.0, 55.0, 72.0, 84.0, 90.0]:
		var th: float = deg_to_rad(deg)
		var q: Vector2 = pts[end] + d * r * sin(th)
		var hw: float = r * cos(th) if deg < 90.0 else 0.0
		if first:
			p.insert(0, q)
			w.insert(0, hw)
		else:
			p.append(q)
			w.append(hw)
	return [p, w, r if first else 0.0]


# The strip: rows along the joints (u), three columns across (c = -1, 0, 1).
func _draw() -> void:
	_built = Vector3i(joints, int(skip_first), int(skip_last))
	var u0: int = 1 if skip_first else 0
	var u1: int = joints - 2 if skip_last else joints - 1
	if u1 - u0 < 1:
		return
	var rows: int = (u1 - u0) * _sub + 1
	var pts := PackedVector2Array()
	pts.resize(rows * 3)
	for r in rows:
		var u: float = float(u0) + float(r) / float(_sub)
		pts[r * 3] = Vector2(u, -1.0)
		pts[r * 3 + 1] = Vector2(u, 0.0)
		pts[r * 3 + 2] = Vector2(u, 1.0)
	var idx := PackedInt32Array()
	idx.resize((rows - 1) * 12)
	var k: int = 0
	for r in rows - 1:
		var a: int = r * 3
		var b: int = a + 3
		for c in 2:
			idx[k] = a + c
			idx[k + 1] = b + c
			idx[k + 2] = a + c + 1
			idx[k + 3] = a + c + 1
			idx[k + 4] = b + c
			idx[k + 5] = b + c + 1
			k += 6
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(Color.WHITE)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)
