extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# From above (#478), after "Several Months Later" on black: the song goes round
# the world, city by city; then the company's relay drifts past (the music turns
# with it), writes the keeper off and, once it has said so, sends another, which
# burns its way in over land (LAND). It is still falling when the village sees it (pact/scene_home.gd).
# music/pact_orbit.ogg, the relay in at Pact.ORBIT_COMPANY_S - 3.

const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow
const ART := "res://mods-unpacked/flantor-StoryMode/art/pact/"

const GLOBE := 420.0
# Where the pod comes down, in the globe's square: in the middle of the continent as
# the planet stands at that moment (t478_pact checks it against the picture).
const LAND := Vector2(0.76, 0.41)

var globe: ColorRect
var gm: ShaderMaterial
var sky
var dots: Motes
var sat
var pod
var lines_on: bool = false
var blink: float = 0.0
var trail: Motes
var fire: Node2D
var wait: float = 0.0                # the words on black
var was: Vector2                     # the pod, last frame
var down: bool = false
var told: float = 0.0                # since the company's last line stands there
var pod_t: float = -1.0              # when the pod set off


func start() -> void:
	j.veil.color = Color.BLACK
	j.music.play("", 0.0, 0.0, 2.0)
	var bg := ColorRect.new()
	bg.color = Color("04040c")
	bg.size = V
	add_child(bg)
	sky = _Stars.new()
	sky.V = V
	add_child(sky)
	globe = ColorRect.new()
	globe.size = Vector2(GLOBE, GLOBE)
	gm = ShaderMaterial.new()
	gm.shader = load(SH + "globe.gdshader")
	gm.set_shader_parameter("land", _Assets.tex(ART + "globe.png"))
	gm.set_shader_parameter("lamps", _Assets.tex(ART + "globe_l.png"))
	gm.set_shader_parameter("size", GLOBE)
	globe.material = gm
	add_child(globe)
	trail = motes(null, 300)
	fire = _Fire.new()
	add_child(fire)
	pod = layer("pod")
	pod.visible = false
	pod.scale = Vector2(0.5, 0.5)
	sat = layer("halcyon")
	sat.scale = Vector2(2, 2)
	sat.visible = false


func tick(delta: float) -> void:
	if wait < Pact.LATER_S:
		wait += delta
		if wait < Pact.LATER_S:
			return
		mark("planet")
		j.fade(0.0, 3.0)
		j.music.play("orbit", 1.0)
	_advance(delta, "orbit")
	var u: float = t / Pact.ORBIT_S
	globe.position = Vector2(round(V.x * lerpf(0.5, 0.60, ramp(t, 14.0, 26.0)) - GLOBE * 0.5), round(lerpf(V.y * 0.60, V.y * 0.38, ramp(t, 0.0, 16.0)) - GLOBE * 0.5 + 60.0))
	gm.set_shader_parameter("turn", 0.985 + u * 0.10)
	gm.set_shader_parameter("clock", clock)
	gm.set_shader_parameter("wave", 1.2 * ramp(t, 2.0, 19.0))
	gm.set_shader_parameter("gold", 0.45 * (1.0 - ramp(t, 16.0, 26.0)))
	sky.clock = clock
	sky.queue_redraw()
	# the relay
	var c: float = t - Pact.ORBIT_COMPANY_S + 3.0
	if c > 0.0:
		sat.visible = true
		var k: float = ramp(c, 0.0, 6.0)
		sat.position = Vector2(round(lerpf(-210.0, V.x * 0.09, k) + c * 1.2), round(lerpf(40.0, 78.0, k) + sin(clock * 0.4) * 3.0))
		blink += delta
		var on: bool = fposmod(blink, 1.2) < 0.16
		sat.lights("gain", 1.4 if on else 0.12)
		if on and fposmod(blink - delta, 1.2) >= 0.16 or (fposmod(blink, 1.2) < delta):
			_Sfx.play("pact_beep", -24.0, 1.8)
	if c > 3.0 and not lines_on:
		lines_on = true
		mark("company")
		var ls: Array = []
		for l: String in Pact.COMPANY_LINES:
			ls.append(["company", l])
		j.say(ls, func(_w): return Vector2(V.x * 0.5, V.y * 0.93), -0.35)
	# and what it sends
	if lines_on and pod_t < 0.0 and j.read_out():
		told += delta
		if told > 0.9:
			pod_t = t
			was = _pod_from()
			pod.visible = true
			_Sfx.play("pact_beep", -15.0, 0.6)
			mark("sent")
	var p: float = t - pod_t if pod_t >= 0.0 else 0.0
	if p > 0.0:
		var from: Vector2 = _pod_from()
		var to: Vector2 = globe.position + LAND * GLOBE
		var q: float = clampf(p / Pact.ORBIT_POD_S, 0.0, 1.0)
		var at: Vector2 = from.lerp(to, q * q * 0.6 + q * 0.4) + Vector2(0, -sin(q * PI) * 26.0)
		var sc: float = lerpf(0.75, 0.10, q)
		pod.scale = Vector2(sc, sc)
		pod.position = at.round() - Vector2(20, 20) * sc
		pod.spr.rotation = 0.0
		fire.at = at.round()
		if at != was:
			fire.back = fire.back.lerp((was - at).normalized(), 0.2).normalized()
		was = at
		pod.visible = q < 0.9
		fire.hot = ramp(q, 0.60, 0.85)
		if randf() < delta * 40.0:
			trail.add(at, (from - to).normalized() * randf_range(2, 14), randf_range(0.5, 1.4), 1.0, Color("ffb070") if q > 0.7 else Color("bfe8ff"))
		if q >= 0.9 and not down:
			down = true
			mark("pod")
	fire.queue_redraw()
	trail.tick(delta)
	if p > Pact.ORBIT_POD_S - 0.8:
		j.fade(1.0, 1.3, Color("fff4e0"))
	if p > Pact.ORBIT_POD_S + 0.7:
		over = true


# Out of the relay's belly.
func _pod_from() -> Vector2:
	return sat.position + Vector2(94, 92)


# The pod burning its way in: dark under the light, or it would be lost on the
# sunlit ground.
class _Fire extends Node2D:
	var at: Vector2
	var back: Vector2 = Vector2.LEFT
	var hot: float = 0.0

	func _disc(p: Vector2, r: int, c: Color) -> void:
		for y in range(-r, r + 1):
			var hw: int = int(sqrt(float(r * r - y * y)) + 0.35)
			draw_rect(Rect2(p.x - hw, p.y + y, hw * 2 + 1, 1), c)

	func _draw() -> void:
		if hot <= 0.0:
			return
		for i in range(30, 0, -1):
			var u: float = i / 30.0
			var q: Vector2 = (at + back * i * 1.4).round()
			var w: float = 3.0 if u < 0.2 else 2.0 if u < 0.55 else 1.0
			draw_rect(Rect2(q - Vector2.ONE, Vector2(w + 2.0, w + 2.0)), Color(0.16, 0.05, 0.20, 0.30 * hot * (1.0 - u)))
			draw_rect(Rect2(q, Vector2(w, w)), Color(Color("fff0c8").lerp(Color("ff5a3c"), u), hot * (1.0 - u)))
		_disc(at, 5, Color(0.16, 0.05, 0.20, 0.40 * hot))
		_disc(at, 3, Color(1.0, 0.62, 0.30, 0.65 * hot))
		_disc(at, 1, Color(1.0, 0.97, 0.86, hot))


class _Stars extends Node2D:
	var V: Vector2
	var clock: float = 0.0
	var st: Array = []

	func _ready() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 478
		for i in 260:
			st.append([Vector2(r.randf() * V.x, r.randf() * V.y).floor(), r.randf() * TAU, [0.25, 0.4, 0.7, 1.0][r.randi() % 4], [Color("ffecd6"), Color("bfd7e7"), Color("ffcf9f")][r.randi() % 3]])

	func _draw() -> void:
		for s: Array in st:
			var c: Color = s[3]
			var a: float = s[2] * (0.75 + 0.25 * sin(clock * 1.5 + s[1]))
			draw_rect(Rect2(s[0], Vector2.ONE), Color(c.r, c.g, c.b, a))
			if s[2] >= 1.0:
				for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					draw_rect(Rect2(s[0] + d, Vector2.ONE), Color(c.r, c.g, c.b, a * 0.25))
