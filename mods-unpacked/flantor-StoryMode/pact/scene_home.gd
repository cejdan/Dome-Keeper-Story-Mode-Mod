extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# The village, several months later (#478): the keepers live there now, in a
# house made of the old dome's glass; the tick from the nest has grown. The pod
# that left the company's relay (pact/scene_orbit.gd) comes down as a light in
# the sky and everyone looks up: the next digger. They talk over what to do. It
# is still falling when the picture goes dark.

const W := 900.0
const GY := 284.0
const APART := 15.0                  # the keepers stand this close

var sky
var far
var near
var grass
var world: Node2D
var light: Node2D
var team: Array = []                 # every player's keeper
var stag
var big
var folk: Array = []
var air: Motes
var flock: Specks
var cam: float = 70.0
var kx: float = 379.0
var step: String = "calm"            # calm, light, after
var st: float = 0.0
var fall: float = 0.0                # 0..1 of the light's way down
var petal: float = 0.0


func start() -> void:
	j.veil.color = Color("fff4e0")
	j.fade(0.0, 3.4)
	j.music.play("home", 1.0, 0.0, 2.0)
	sky = layer("home_sky")
	sky.lights("flicker", 0.6)
	light = _Light.new()
	light.s = self
	add_child(light)
	far = layer("home_far")
	flock = Specks.new()
	add_child(flock)
	for i in 7:
		flock.fs.append({"at": Vector2(500 + i * 16 + randf() * 8, 92 + absf(i - 3) * 7), "c": randf() * TAU, "size": 4, "lamp": Color("ffcf87")})
	world = Node2D.new()
	add_child(world)
	near = layer("home_near", false, world)
	near.lights("flicker", 0.25)
	stag = _Creature.make("stag", "ground")
	_dawn(stag)
	stag.position = Vector2(338, GY)
	stag.face(1.0)
	world.add_child(stag)
	big = _Creature.make("bigtick", "walk")
	_dawn(big)
	big.position = Vector2(kx + 53.0 + (j.cast.size() - 1) * APART, GY)
	world.add_child(big)
	team = troupe(world)
	for i in team.size():
		team[i].position = Vector2(round(kx + i * APART), GY)
		team[i].hover = 0.7
	for a: Array in [["walker", "walk", 250], ["tick", "walk", 500], ["tick", "jump", 540], ["mucker", "walk", 655], ["walker", "walk", 745]]:
		var c = _Creature.make(a[0], a[1])
		_dawn(c)
		c.position = Vector2(a[2], GY)
		c.home = c.position
		c.speed = 12.0
		world.add_child(c)
		folk.append(c)
	air = motes(null, 260)
	grass = layer("home_grass")
	grass.sway(2.2, 1.0)
	_view(0.0)


func _dawn(c) -> void:
	c.light(Color("1a1030"), Color("48305c"), Color("ffc08a"), Vector2(1, -1))


func _to(s: String) -> void:
	step = s
	st = 0.0
	mark(s)


func tick(delta: float) -> void:
	_advance(delta, "home")
	st += delta
	match step:
		"calm":
			if t >= Pact.HOME_LIGHT_S:
				_to("light")
				_Sfx.play("ship_liftoff", -22.0, 1.5)
				j.say(Pact.HOME_A, _mouth)
		"light":
			if st > 2.0 and not j.speaking():
				_to("after")
		"after":
			if st > 1.6:
				j.fade(1.0, 1.8, Color.BLACK)
			if st > 3.6:
				over = true
	if step != "calm":
		fall = minf(1.0, fall + delta / Pact.HOME_FALL_S)
	# everyone has stopped what they were doing
	var up: bool = step != "calm" and st > 0.4 or step == "after"
	var gaze: float = signf(light_at().x - (kx - cam)) if up else 0.0
	for p in team:
		p.tick(delta)
	big.act("walk", 0.0)
	big.face(gaze if up else -1.0)
	stag.breathe()
	for c in folk:
		if up:
			c.speed_scale = 0.0
			c.face(light_at().x - (c.position.x - cam))
		else:
			var r: float = c.home.x + sin(clock * 0.25 + c.t0) * 22.0
			c.face(r - c.position.x)
			c.position.x = r
	for f: Dictionary in flock.fs:
		f["at"].x += delta * 7.0
	flock.clock = clock
	flock.queue_redraw()
	petal -= delta
	if petal <= 0.0:
		petal = randf_range(0.12, 0.35)
		air.add(Vector2(randf_range(0, V.x + 160), -5), Vector2(randf_range(-28, -10), randf_range(12, 24)), randf_range(12, 18), [1.0, 2.0, 2.0].pick_random(), [Color("ffdda6"), Color("f0a0b8"), Color("f7dce2"), Color("b4cc74")].pick_random(), "petal")
		if randf() < 0.5:
			air.add(Vector2(randf() * V.x, GY - randf_range(4, 70)), Vector2.ZERO, randf_range(3, 6), 1.0, Color("fff4c8"), "firefly")
	air.tick(delta)
	light.queue_redraw()
	_view(delta)


# The falling light on the view: in at the top right, down past the willow in
# open sky, where it can be seen all the way.
func light_at() -> Vector2:
	return Vector2(lerpf(V.x * 0.97, V.x * 0.80, fall), lerpf(-14.0, 112.0, fall))


func _mouth(who: String) -> Vector2:
	if who == "creature":
		return Vector2(stag.position.x - cam + 20.0, GY - 98.0)
	return Vector2(kx - cam, GY - 46.0)


func _view(delta: float) -> void:
	# drifts toward the light once it is there
	var goal: float = clampf(kx - V.x * (0.50 if step == "calm" else 0.40), 0.0, W - V.x)
	cam = goal if delta <= 0.0 else lerpf(cam, goal, 1.0 - exp(-delta * 0.35))
	var span: float = W - V.x
	sky.position = Vector2(clampf(-round(span * 0.5 + (cam - span * 0.5) * 0.1), V.x - W, 0.0), 0)
	# the far hills slide; their picture is as wide as the ground's
	far.position = Vector2(clampf(-round(span * 0.5 + (cam - span * 0.5) * 0.4), V.x - W, 0.0), 0)
	flock.position = sky.position
	world.position = Vector2(-round(cam), 0)
	grass.position = Vector2(clampf(-round(span * 0.5 + (cam - span * 0.5) * 1.35), V.x - W, 0.0), 0)


# White hot, with a long tail of fire back up toward orbit.
class _Light extends Node2D:
	var s

	func _draw() -> void:
		if s.step == "calm":
			return
		var p: Vector2 = s.light_at().round()
		var back: Vector2 = Vector2(0.60, -0.80)
		var a: float = clampf(s.fall * 14.0, 0.0, 1.0)
		for i in 74:
			var u: float = i / 74.0
			var wob: float = sin(s.clock * 13.0 + i * 0.9) * u * 1.6
			var q: Vector2 = (p + back * i * 1.7 + Vector2(back.y, -back.x) * wob).round()
			var w: float = 3.0 if u < 0.14 else 2.0 if u < 0.5 else 1.0
			var c: Color = Color("fff4d8").lerp(Color("ffb070"), clampf(u * 3.0, 0.0, 1.0)).lerp(Color("cf5c78"), clampf(u * 1.6 - 0.5, 0.0, 1.0))
			# dithered out toward the end
			if u > 0.45 and (i + int(s.clock * 14.0)) % (2 if u < 0.75 else 3) == 0:
				continue
			draw_rect(Rect2(q, Vector2(w, w)), Color(c.r, c.g, c.b, a * (1.0 - u)))
		var f: float = 0.85 + 0.15 * sin(s.clock * 17.0)
		for r: Array in [[13, 0.05], [9, 0.09], [6, 0.16], [4, 0.28]]:
			var h: int = r[0]
			for y in range(-h, h + 1):
				var hw: int = int(sqrt(float(h * h - y * y)) + 0.5)
				draw_rect(Rect2(p.x + 1 - hw, p.y + 1 + y, hw * 2 + 1, 1), Color(1.0, 0.80, 0.52, r[1] * a * f))
		draw_rect(Rect2(p - Vector2.ONE, Vector2(5, 5)), Color(1.0, 0.93, 0.74, a))
		draw_rect(Rect2(p, Vector2(3, 3)), Color(1.0, 1.0, 0.96, a))
