extends Node2D

# One painted layer of a pact scene (#478): the picture and its lights
# (art/pact/<name>.png and <name>_l.png, shaders/lights.gdshader). A seamless
# one (`tile` true) fills the view and scrolls with scroll_to(x).

const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow
const DIR := "res://mods-unpacked/flantor-StoryMode/art/pact/"
const SH := "res://mods-unpacked/flantor-StoryMode/pact/shaders/"

var spr: Sprite2D
var lamp: Sprite2D = null
var lit: ShaderMaterial = null
var tiled: bool = false
var size: Vector2


# `dir`: another ending's pictures (#482: art/quota/).
static func make(pic: String, view_w: float = 0.0, tile: bool = false, dir: String = DIR):
	var l = load("res://mods-unpacked/flantor-StoryMode/pact/layer.gd").new()
	l._build(pic, view_w, tile, dir)
	return l


func _build(pic: String, view_w: float, tile: bool, dir: String = DIR) -> void:
	name = pic
	tiled = tile
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex: Texture2D = _Assets.tex(dir + pic + ".png")
	size = tex.get_size()
	spr = _sprite(tex, view_w)
	add_child(spr)
	if FileAccess.file_exists(dir + pic + "_l.png"):
		lamp = _sprite(_Assets.tex(dir + pic + "_l.png"), view_w)
		lit = ShaderMaterial.new()
		lit.shader = load(SH + "lights.gdshader")
		lamp.material = lit
		add_child(lamp)


func _sprite(tex: Texture2D, view_w: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	if tiled:
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s.region_enabled = true
		s.region_rect = Rect2(0, 0, view_w, size.y)
	return s


func scroll_to(x: float) -> void:
	x = fposmod(round(x), size.x)
	for s in [spr, lamp]:
		if s != null:
			s.region_rect.position.x = x


func lights(param: String, v) -> void:
	if lit != null:
		lit.set_shader_parameter(param, v)


func sway(amp: float, foot: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = load(SH + "sway.gdshader")
	m.set_shader_parameter("amp", amp)
	m.set_shader_parameter("foot", foot)
	spr.material = m


func tick(clock: float) -> void:
	if lit != null:
		lit.set_shader_parameter("clock", clock)
	if spr.material is ShaderMaterial:
		spr.material.set_shader_parameter("clock", clock)
