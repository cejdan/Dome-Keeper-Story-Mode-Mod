extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# What Fill Quota's scenes share (#482), on top of the pact's (#478): their
# pictures (art/quota/), the run's minerals as they fly, stars, and a 3 x 5
# pixel font for the ship's panels and signs.

const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")
const Minerals = preload("res://mods-unpacked/flantor-StoryMode/data/minerals.gd")
const QART := "res://mods-unpacked/flantor-StoryMode/art/quota/"
const PALETTE_MAT := "res://systems/style/materials/sprite_palette.tres"
const QSH := "res://mods-unpacked/flantor-StoryMode/quota/shaders/"


func _init() -> void:
	layer_dir = QART


# The pact's layer, its lights in the company's colours (quota/shaders/
# qlights.gdshader).
func layer(pic: String, tile: bool = false, parent: Node = null):
	var l = super(pic, tile, parent)
	if l.lit != null:
		l.lit.shader = load(QSH + "qlights.gdshader")
	return l


# --- the minerals -----------------------------------------------------------------------

# The run's minerals by how many of each were delivered (the drops' own
# palette-coded art, as carried in the mine).
static func run_mix() -> Array:
	var out: Array = []
	for m: String in Minerals.ORDER:
		var n: int = int(Data.ofOr("team1.inventory." + m, 0))
		if n > 0:
			out.append([m, n])
	if out.is_empty():
		out = [["iron", 40], ["bronze", 20], ["gold", 10], ["sapphire", 6], ["ruby", 3], ["diamond", 1]]
	return out


static func drop_tex(m: String) -> Texture2D:
	return load("res://mods-unpacked/flantor-StoryMode/util/assets.gd").tex("res://mods-unpacked/flantor-StoryMode/art/minerals/drop_%s.png" % m)


static func pick(mix: Array, rng: RandomNumberGenerator) -> String:
	var tot: int = 0
	for e: Array in mix:
		tot += int(e[1])
	var r: int = rng.randi_range(0, maxi(0, tot - 1))
	for e: Array in mix:
		r -= int(e[1])
		if r < 0:
			return e[0]
	return mix[0][0]


# Gems in flight: one node draws them all, through the game's palette.
class Gems extends Node2D:
	var gs: Array = []        # {"p", "v", "m", "spin", "a", "life"}
	var tex: Dictionary = {}

	func _init() -> void:
		material = load("res://systems/style/materials/sprite_palette.tres")
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func add(p: Vector2, v: Vector2, m: String, life: float = 99.0) -> Dictionary:
		if not tex.has(m):
			tex[m] = load("res://mods-unpacked/flantor-StoryMode/util/assets.gd").tex("res://mods-unpacked/flantor-StoryMode/art/minerals/drop_%s.png" % m)
		var g := {"p": p, "v": v, "m": m, "ph": randf() * TAU, "a": 1.0, "life": life}
		gs.append(g)
		return g

	func _draw() -> void:
		for g: Dictionary in gs:
			if g["a"] <= 0.02:
				continue
			var t: Texture2D = tex[g["m"]]
			draw_texture(t, ((g["p"] as Vector2) - t.get_size() / 2.0).round(), Color(1, 1, 1, g["a"]))


# A heap of the run's minerals (#486 notes 2): drawn bottom first, a mound `w`
# wide and `h` high whose foot is the node. `fill` 0..1 shows it piling up.
# Inside a Bin, only its top shows over the rim.
class Heap extends Node2D:
	var w: float = 34.0
	var h: float = 11.0
	var fill: float = 1.0:
		set(v):
			if v != fill:
				fill = v
				queue_redraw()
	var pieces: Array = []    # [offset, texture]

	func _init() -> void:
		material = load("res://systems/style/materials/sprite_palette.tres")
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func make(mix: Array, seed_: int, n: int = 30) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = seed_
		var A = load("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
		pieces.clear()
		for i in n:
			var u: float = r.randf_range(-1.0, 1.0)
			var top: float = h * (1.0 - u * u)
			var y: float = -r.randf_range(0.0, maxf(0.0, top - 3.0)) - 3.0
			var m: String = _pick(mix, r)
			pieces.append([Vector2(round(u * w / 2.0), round(y)), A.tex("res://mods-unpacked/flantor-StoryMode/art/minerals/drop_%s.png" % m)])
		pieces.sort_custom(func(a, b): return a[0].y > b[0].y)
		queue_redraw()

	static func _pick(mix: Array, r: RandomNumberGenerator) -> String:
		var tot: int = 0
		for e: Array in mix:
			tot += int(e[1])
		var k: int = r.randi_range(0, maxi(0, tot - 1))
		for e: Array in mix:
			k -= int(e[1])
			if k < 0:
				return e[0]
		return mix[0][0]

	# The heap's top at `x` (from the node).
	func top_at(x: float) -> float:
		var u: float = clampf(x / (w / 2.0), -1.0, 1.0)
		return -h * (1.0 - u * u) * fill

	func _draw() -> void:
		var k: int = int(ceil(pieces.size() * fill))
		for i in k:
			var t: Texture2D = pieces[i][1]
			draw_texture(t, (pieces[i][0] as Vector2) - t.get_size() / 2.0)


# The company's open-topped crate (#486 notes 2, round 2): the minerals packed
# in it and the keepers riding in on top of them. Amber like the hauler's
# containers, ribbed, stencilled HM. Two nodes so the keepers sit inside: the
# back (`front` false: the inside, its back wall) under the heap and the
# keepers, the front face over them. The node is its foot's middle.
class Bin extends Node2D:
	const W := 46.0
	const H := 14.0                  # the front face's height: the rim
	const OUT := Color("05060a")
	var front: bool = false

	func _draw() -> void:
		var r := Rect2(-W / 2.0, -H, W, H)
		if not front:
			# the back wall, darker, a little over the rim; the inside's shadow
			draw_rect(Rect2(r.position + Vector2(1, -3), Vector2(W - 2, 4)).grow(1), OUT)
			draw_rect(Rect2(r.position + Vector2(1, -3), Vector2(W - 2, 4)), Color("6b4512"))
			draw_rect(Rect2(r.position + Vector2(2, -3), Vector2(W - 4, 1)), Color("a8721c"))
			draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(W - 2, H - 1)), Color("1a1208"))
			return
		draw_rect(Rect2(r.position.x - 1, r.position.y - 1, W + 2, H + 1), OUT)
		draw_rect(r, Color("a8721c"))
		draw_rect(Rect2(r.position, Vector2(W, 2)), Color("f2b632"))
		draw_rect(Rect2(r.position + Vector2(0, H - 2), Vector2(W, 2)), Color("6b4512"))
		for x in range(3, int(W) - 2, 4):
			draw_rect(Rect2(r.position + Vector2(x, 3), Vector2(1, H - 5)), Color("6b4512"))
		# corner posts
		for x: float in [r.position.x, r.end.x - 2.0]:
			draw_rect(Rect2(x, r.position.y, 2, H), Color("7a5214"))
		# the stencil
		var at: Vector2 = r.position + Vector2(W / 2.0 - 7.0, 4)
		draw_rect(Rect2(at, Vector2(14, 7)), Color("151a22"))
		var font_px: Array = ["101010", "101101", "111101", "101101", "101101"]
		for yy in font_px.size():
			for xx in 6:
				if font_px[yy][xx] == "1":
					draw_rect(Rect2(at + Vector2(2 + xx + (1 if xx > 2 else 0), 1 + yy), Vector2.ONE), Color("f2b632"))


# --- stars --------------------------------------------------------------------------------

class Stars extends Node2D:
	var size: Vector2 = Vector2(640, 360)
	var seed_: int = 482
	var count: int = 260
	var clock: float = 0.0
	var st: Array = []
	var dim: float = 1.0

	func _ready() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = seed_
		for i in count:
			st.append([Vector2(r.randf() * size.x, r.randf() * size.y).floor(), r.randf() * TAU, [0.25, 0.4, 0.7, 1.0][r.randi() % 4], [Color("ffecd6"), Color("bfd7e7"), Color("ffcf9f")][r.randi() % 3]])

	func _process(d: float) -> void:
		clock += d
		queue_redraw()

	func _draw() -> void:
		for s: Array in st:
			var c: Color = s[3]
			var a: float = s[2] * (0.75 + 0.25 * sin(clock * 1.5 + s[1])) * dim
			draw_rect(Rect2(s[0], Vector2.ONE), Color(c.r, c.g, c.b, a))
			if s[2] >= 1.0:
				for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					draw_rect(Rect2(s[0] + d, Vector2.ONE), Color(c.r, c.g, c.b, a * 0.25))


# --- the ship's lettering ------------------------------------------------------------------

# 3 x 5, row by row.
const FONT: Dictionary = {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
	"I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
	"Q": "010101101110011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111",
	"0": "111101101101111", "1": "010110010010111", "2": "110001010100111", "3": "110001010001110",
	"4": "101101111001001", "5": "111100110001110", "6": "011100111101111", "7": "111001010010010",
	"8": "111101111101111", "9": "111101111001110",
	"$": "011110010011110", ",": "000000000010100", ".": "000000000000010", ":": "000010000010000",
	"!": "010010010000010", "?": "110001010000010", "-": "000000111000000", "/": "001001010100100",
	"%": "101001010100101", "'": "010010000000000", "(": "001010010010001", ")": "100010010010100",
	"_": "000000000000111", "#": "101111101111101", "+": "000010111010000", ">": "100010001010100",
	"<": "001010100010001", " ": "000000000000000",
}


static func text_w(s: String, k: int = 1) -> int:
	return maxi(0, s.length() * 4 - 1) * k


# Draws `s` from `at` (top left), k pixels a dot.
static func pixel_text(ci: CanvasItem, s: String, at: Vector2, col: Color, k: int = 1, shadow: Color = Color(0, 0, 0, 0)) -> void:
	var x: float = round(at.x)
	var y: float = round(at.y)
	s = s.to_upper()
	for ch: String in s:
		var g: String = FONT.get(ch, FONT["?"])
		for i in 15:
			if g[i] == "1":
				var r := Rect2(x + (i % 3) * k, y + (i / 3) * k, k, k)
				if shadow.a > 0.0:
					ci.draw_rect(Rect2(r.position + Vector2(k, k), r.size), shadow)
				ci.draw_rect(r, col)
		x += 4 * k


# A little lit screen with lines of text, centred on `at`.
static func panel(ci: CanvasItem, lines: Array, at: Vector2, col: Color, k: int = 1, frame: Color = Color("1a1420"), glow: float = 1.0) -> Rect2:
	var w: int = 0
	for l: String in lines:
		w = maxi(w, text_w(l, k))
	var h: int = lines.size() * 7 * k - 2 * k
	var r := Rect2(round(at.x - w / 2.0) - 4 * k, round(at.y - h / 2.0) - 4 * k, w + 8 * k, h + 8 * k)
	ci.draw_rect(r.grow(1), Color(0, 0, 0, 0.6 * glow))
	ci.draw_rect(r, frame)
	ci.draw_rect(r.grow(-k), Color(col.r * 0.12, col.g * 0.10, col.b * 0.08, 0.95))
	for i in lines.size():
		var l: String = lines[i]
		pixel_text(ci, l, Vector2(round(at.x - text_w(l, k) / 2.0), r.position.y + 4 * k + i * 7 * k), Color(col.r, col.g, col.b, glow), k)
	return r
