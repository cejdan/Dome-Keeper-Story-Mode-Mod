extends Node2D

# What the pact's scenes share (#478): the journey they belong to (pact/
# journey.gd), layers, time, the small things that float in the air.

const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const PactLayer = preload("res://mods-unpacked/flantor-StoryMode/pact/layer.gd")
static var _Layer = PactLayer  # calls go through this: lazy_preload makes const-preload calls slow
const Creature = preload("res://mods-unpacked/flantor-StoryMode/pact/creature.gd")
static var _Creature = Creature  # calls go through this: lazy_preload makes const-preload calls slow
const Puppet = preload("res://mods-unpacked/flantor-StoryMode/pact/keeper_puppet.gd")
static var _Puppet = Puppet  # calls go through this: lazy_preload makes const-preload calls slow
const Sfx = preload("res://mods-unpacked/flantor-StoryMode/boss/sfx.gd")
static var _Sfx = Sfx  # calls go through this: lazy_preload makes const-preload calls slow
const SH := "res://mods-unpacked/flantor-StoryMode/pact/shaders/"

var j                                # pact/journey.gd
var V := Vector2(640, 360)           # the view, in this scene's pixels
var t: float = 0.0                   # since the scene began
var clock: float = 0.0
var over: bool = false
var marks: Array = []                # what happened, for playtests
var layers: Array = []
var layer_dir: String = PactLayer.DIR   # where layer() finds its pictures (#482: art/quota/)


func start() -> void:
	pass


func tick(_delta: float) -> void:
	pass


func tap() -> void:
	pass


func mark(what: String) -> void:
	marks.append([what, snappedf(t, 0.01)])


func layer(pic: String, tile: bool = false, parent: Node = null):
	var l = _Layer.make(pic, V.x, tile, layer_dir)
	(parent if parent != null else self).add_child(l)
	layers.append(l)
	return l


# Every player's keeper, the leader (player one) first and in front.
func troupe(parent: Node) -> Array:
	var out: Array = []
	for s: Dictionary in j.cast:
		out.append(_Puppet.of(s))
	for i in range(out.size() - 1, -1, -1):
		parent.add_child(out[i])
	return out


# Time from the music when it plays (so they stay together), from the frames
# when it doesn't.
func _advance(delta: float, cue: String) -> void:
	clock += delta
	t += delta
	if j.music.cue == cue:
		var a: float = j.music.at()
		if a >= 0.0:
			if absf(a - t) > 0.25:
				t = maxf(t - delta, a) if a < t else a
			else:
				t += (a - t) * 0.1
	for l in layers:
		if is_instance_valid(l):
			l.tick(clock)


static func soft(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


# 0 before a, 1 after b, eased.
static func ramp(x: float, a: float, b: float) -> float:
	return soft((x - a) / maxf(0.001, b - a))


# A round dithered light, centred on its position (shaders/glow.gdshader).
static func glow_at(size: Vector2, col: Color, power: float) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(SH + "glow.gdshader")
	m.set_shader_parameter("px", size)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("power", power)
	r.material = m
	return r


func fog_rect(cover: float = 0.0) -> ColorRect:
	var r := ColorRect.new()
	r.size = V
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(SH + "fog.gdshader")
	m.set_shader_parameter("px_w", V.x)
	m.set_shader_parameter("px_h", V.y)
	m.set_shader_parameter("cover", cover)
	r.material = m
	return r


# Motes in the air: petals, sparks, lanterns. One node draws them all.
class Motes extends Node2D:
	var ps: Array = []       # [pos, vel, life, max, size, colour, kind, phase]
	var clock: float = 0.0
	var cap: int = 900

	func add(pos: Vector2, vel: Vector2, life: float, size: float, col: Color, kind: String = "spark") -> void:
		if ps.size() < cap:
			ps.append([pos, vel, life, life, size, col, kind, randf() * TAU])

	func tick(delta: float) -> void:
		clock += delta
		var i: int = ps.size() - 1
		while i >= 0:
			var p: Array = ps[i]
			p[2] -= delta
			if p[2] <= 0.0:
				ps[i] = ps[ps.size() - 1]
				ps.pop_back()
			else:
				var v: Vector2 = p[1]
				match p[6]:
					"petal":
						v += Vector2(sin(clock * 1.7 + p[7]) * 14.0, cos(clock * 2.3 + p[7]) * 5.0)
					"lantern":
						v += Vector2(sin(clock * 0.6 + p[7]) * 5.0, 0)
					"firefly":
						v += Vector2(sin(clock * 1.1 + p[7]) * 12.0, cos(clock * 0.9 + p[7] * 2.0) * 9.0)
				p[0] += v * delta
			i -= 1
		queue_redraw()

	func _draw() -> void:
		for p: Array in ps:
			var a: float = clampf(p[2] / minf(1.2, p[3] * 0.4), 0.0, 1.0) * clampf((p[3] - p[2]) / minf(0.6, p[3] * 0.3), 0.0, 1.0)
			var c: Color = p[5]
			var at: Vector2 = (p[0] as Vector2).round()
			match p[6]:
				"petal":
					c.a *= a
					var flat: bool = sin(clock * 3.0 + p[7]) > 0.0
					draw_rect(Rect2(at, Vector2(p[4], maxf(1.0, p[4] - 1.0)) if flat else Vector2(maxf(1.0, p[4] - 1.0), p[4])), c)
				"lantern":
					var s: float = p[4]
					var fl: float = 0.85 + 0.15 * sin(clock * 4.0 + p[7])
					draw_rect(Rect2(at - Vector2(s * 2, s * 2), Vector2(s * 5, s * 5.5).round()), Color(c.r, c.g * 0.7, c.b * 0.4, 0.07 * a * fl))
					draw_rect(Rect2(at - Vector2(s, s), Vector2(s * 3, s * 3.5).round()), Color(c.r, c.g * 0.75, c.b * 0.45, 0.16 * a * fl))
					draw_rect(Rect2(at, Vector2(s, round(s * 1.4))), Color(c.r, c.g, c.b, a * fl))
					if s >= 3.0:
						draw_rect(Rect2(at + Vector2(0, round(s * 1.4)), Vector2(s, 1)), Color(0.45, 0.2, 0.2, a))
				_:
					c.a *= a * (0.7 + 0.3 * sin(clock * 6.0 + p[7]))
					draw_rect(Rect2(at, Vector2(p[4], p[4])), c)
					if p[4] >= 2.0:
						draw_rect(Rect2(at - Vector2(1, 1), Vector2(p[4] + 2, p[4] + 2)), Color(c.r, c.g, c.b, c.a * 0.22))


func motes(parent: Node = null, cap: int = 900) -> Motes:
	var m := Motes.new()
	m.cap = cap
	(parent if parent != null else self).add_child(m)
	return m


# Creatures too far off to be more than a few pixels: wings and a lamp.
class Specks extends Node2D:
	var fs: Array = []       # {"at", "c" phase, "lamp" colour, "size"}
	var clock: float = 0.0

	func _draw() -> void:
		for f: Dictionary in fs:
			var at: Vector2 = (f["at"] as Vector2).round()
			var s: int = int(f["size"])
			var w: int = int(round(sin(clock * 9.0 + f["c"]) * s * 0.7))
			var col := Color("0a0816")
			draw_rect(Rect2(at - Vector2(s * 0.5, 0), Vector2(s, 2)), col)
			draw_line(at, at + Vector2(-s, -w), col, 1.0)
			draw_line(at + Vector2(1, 0), at + Vector2(s + 1, -w), col, 1.0)
			var l: Color = f["lamp"]
			draw_rect(Rect2(at + Vector2(s * 0.5 - 2, 1) - Vector2(1, 1), Vector2(4, 4)), Color(l.r, l.g, l.b, 0.25))
			draw_rect(Rect2(at + Vector2(s * 0.5 - 1, 2), Vector2(2, 2)), l)
