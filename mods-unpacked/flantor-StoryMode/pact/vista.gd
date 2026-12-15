extends Node2D

# The city by the lake (#478): the picture the flight comes out to and the Long
# Song lights. art/tools/pact/vista.py paints it, 960 x 620.

const PactLayer = preload("res://mods-unpacked/flantor-StoryMode/pact/layer.gd")
static var _Layer = PactLayer  # calls go through this: lazy_preload makes const-preload calls slow
const SH := "res://mods-unpacked/flantor-StoryMode/pact/shaders/"

const SIZE := Vector2(960, 620)
const WATER := 507.0
const TREE := Vector2(500, 300)
const MOON := Vector2(562, 58)        # the moon picture's corner (108 px round it)

var V: Vector2
var L: Dictionary = {}
var water: ColorRect
var behind: Node2D                    # for what flies or floats behind the frame
var cam: Vector2 = Vector2.ZERO       # the view's top left in the picture


func build(view: Vector2) -> void:
	V = view
	for n: String in ["sky", "moon", "far", "back", "tree", "city", "front"]:
		L[n] = _Layer.make("vista_" + n)
		add_child(L[n])
	behind = Node2D.new()
	add_child(behind)
	L["front"].sway(2.6, 0.0)
	L["back"].sway(2.0, 0.0)
	water = ColorRect.new()
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(SH + "water.gdshader")
	m.set_shader_parameter("px_w", V.x)
	m.set_shader_parameter("px_h", V.y)
	water.material = m
	# the lake mirrors what is drawn already: copy the screen first
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	add_child(water)
	L["frame"] = _Layer.make("vista_frame")
	add_child(L["frame"])
	L["sky"].lights("asleep", 1.0)
	L["sky"].lights("flicker", 0.5)
	L["frame"].lights("asleep", 0.6)
	look(Vector2.ZERO)


# Points the view; far things move less.
func look(at: Vector2) -> void:
	cam = at
	var k := {"sky": 0.15, "moon": 0.25, "far": 0.6, "back": 0.96, "tree": 1.0, "city": 1.0, "front": 1.04, "frame": 1.25}
	for n: String in k:
		var p: Vector2 = Vector2(SIZE.x - V.x, SIZE.y - V.y) / 2.0
		var off: Vector2 = -(p + (at - p) * float(k[n]))
		if n == "moon":
			off += MOON
		if n in ["sky", "frame"]:
			off.x = clampf(off.x, V.x - SIZE.x, 0.0)
			off.y = clampf(off.y, V.y - SIZE.y, 0.0)
		L[n].position = off.round()
	behind.position = -at.round()
	var y: float = WATER - at.y
	water.position = Vector2(0, y)
	water.size = Vector2(V.x, maxf(0.0, V.y - y))
	water.visible = y < V.y
	water.material.set_shader_parameter("shore", clampf(y / V.y, 0.0, 1.0))


func wet(param: String, v) -> void:
	water.material.set_shader_parameter(param, v)


# The city's lights: wave 0..1.15 as they wake.
func lights(param: String, v) -> void:
	for n: String in ["far", "back", "tree", "city", "front"]:
		L[n].lights(param, v)


func tick(clock: float) -> void:
	for n: String in L:
		L[n].tick(clock)
	wet("clock", clock)
