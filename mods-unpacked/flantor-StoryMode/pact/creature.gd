extends AnimatedSprite2D

# A creature as it is at home (#478): one of the game's own monsters, its
# sprites lit by the city instead of the dome's laser (shaders/creature.gdshader).
# The node sits at its feet (or, for a flyer, at its middle). Every vanilla
# monster sprite faces right; face(-1) turns it.

const Palette := "res://systems/style/palettes/palette_1_1.png"
const SHADER := "res://mods-unpacked/flantor-StoryMode/pact/shaders/creature.gdshader"

static var _used: Dictionary = {}       # kind:anim -> the first frame's drawn rect

var kind: String = ""
var flyer: bool = false
var t0: float = 0.0                     # its own clock, so a crowd doesn't move as one
var mat: ShaderMaterial
var home: Vector2
var speed: float = 0.0
var data: Dictionary = {}               # for whoever moves it


static func make(k: String, anim: String, is_flyer: bool = false):
	var c = load("res://mods-unpacked/flantor-StoryMode/pact/creature.gd").new()
	c.kind = k
	c.flyer = is_flyer
	c.sprite_frames = load("res://content/monster/%s/spriteframes.tres" % k)
	c.mat = ShaderMaterial.new()
	c.mat.shader = load(SHADER)
	c.mat.set_shader_parameter("palette", load(Palette))
	c.material = c.mat
	c.centered = false
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.t0 = randf() * 10.0
	c.act(anim)
	return c


func act(anim: String, rate: float = 1.0) -> void:
	if sprite_frames == null or not sprite_frames.has_animation(anim):
		return
	if animation != anim or not is_playing():
		play(anim)
		frame = randi() % maxi(1, sprite_frames.get_frame_count(anim))
	speed_scale = rate
	var r: Rect2 = _rect(anim)
	var at: Vector2 = -Vector2(r.position.x + r.size.x / 2.0, r.end.y if not flyer else r.position.y + r.size.y / 2.0)
	offset = at.round()


# The stag at rest: breathing, its head up and down (the first frames of its
# ground-slam animation, which starts with a slow rise; never the slam).
func breathe() -> void:
	if animation != "ground":
		act("ground")
	pause()
	frame = int(round(pingpong(Time.get_ticks_msec() * 0.0022 + t0, 6.0)))


func _rect(anim: String) -> Rect2:
	var key: String = kind + ":" + anim
	if not _used.has(key):
		var tex: Texture2D = sprite_frames.get_frame_texture(anim, 0)
		var img: Image = tex.get_image() if tex != null else null
		if img != null and img.is_compressed():
			img.decompress()
		_used[key] = Rect2(img.get_used_rect()) if img != null else Rect2(0, 0, 32, 32)
	return _used[key]


func body() -> Rect2:
	var r: Rect2 = _rect(animation)
	return Rect2(Vector2(-r.size.x / 2.0, -r.size.y if not flyer else -r.size.y / 2.0), r.size)


# dir -1 looks left. The rim light stays on the same side of the world.
func face(dir: float) -> void:
	if dir != 0.0:
		scale.x = absf(scale.x) * (1.0 if dir > 0.0 else -1.0)
		var rd: Vector2 = data.get("rim", Vector2(1, -1))
		mat.set_shader_parameter("rim_dir", Vector2(rd.x * signf(scale.x), rd.y))


func facing() -> float:
	return signf(scale.x)


# How it is lit: a place's colours.
func light(body_c: Color, lift_c: Color, rim_c: Color, from: Vector2 = Vector2(1, -1)) -> void:
	mat.set_shader_parameter("body", body_c)
	mat.set_shader_parameter("lift", lift_c)
	mat.set_shader_parameter("rim", rim_c)
	data["rim"] = from
	face(facing())


func set_fade(a: float) -> void:
	mat.set_shader_parameter("fade", a)


func set_glow(g: float) -> void:
	mat.set_shader_parameter("glow", g)


# A little lantern it carries, hung at `at` from its middle or feet.
func carry(col: Color, at: Vector2) -> void:
	var l := _Lamp.new()
	l.col = col
	l.at = at
	l.material = CanvasItemMaterial.new()
	l.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_child(l)
	data["lamp"] = l


class _Lamp extends Node2D:
	var col: Color
	var at: Vector2
	var clock: float = randf() * 9.0
	var k: float = 1.0

	func _process(delta: float) -> void:
		clock += delta
		queue_redraw()

	func _draw() -> void:
		var p: Vector2 = (at + Vector2(sin(clock * 2.0) * 1.2, 0)).round()
		var f: float = (0.85 + 0.15 * sin(clock * 5.0)) * k
		for r: Array in [[9, 0.05], [6, 0.08], [4, 0.14], [2, 0.3]]:
			var w: int = r[0]
			draw_rect(Rect2(p - Vector2(w, w - 2), Vector2(w * 2 + 1, w * 2 - 3)), Color(col.r, col.g, col.b, r[1] * f))
			draw_rect(Rect2(p - Vector2(w - 2, w), Vector2(w * 2 - 3, w * 2 + 1)), Color(col.r, col.g, col.b, r[1] * f))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color(1.0, 0.95, 0.8, f))
