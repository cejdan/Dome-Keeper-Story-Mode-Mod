extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# Many years later (#478): the old dome grown over, the keeper grown old, the
# tick grown up. Another light falls. The keeper goes to meet the new digger
# and says the first thing the creatures ever said to them, in blue runes the
# newcomer can't read. The last picture stays up behind the end screen.

const W := 900.0
const GY := 284.0
const POD_X := 806.0

var sky
var far
var near
var grass
var world: Node2D
var old
var stag
var big
var pod
var rookie = null
var air: Motes
var dust: Motes
var flock: Specks
var cam: float = 70.0
var kx: float = 396.0
var kv: float = 0.0
var step: String = "calm"            # calm, fall, talk, go, speak, rest
var st: float = 0.0
var shake: float = 0.0
var petal: float = 0.0
var title_a: float = 0.0
var laser: Node2D
var _quiet: bool = false


func start() -> void:
	j.veil.color = Color("fff4e0")
	j.fade(0.0, 3.4)
	j.music.play("home", 1.0, 0.0, 2.0)
	sky = layer("home_sky")
	sky.lights("flicker", 0.6)
	far = layer("home_far")
	flock = Specks.new()
	add_child(flock)
	for i in 7:
		flock.fs.append({"at": Vector2(500 + i * 16 + randf() * 8, 92 + absf(i - 3) * 7), "c": randf() * TAU, "size": 4, "lamp": Color("ffcf87")})
	world = Node2D.new()
	add_child(world)
	near = layer("home_near", false, world)
	near.lights("flicker", 0.25)
	pod = layer("pod", false, world)
	pod.visible = false
	dust = motes(world, 260)
	laser = _Laser.new()
	laser.s = self
	world.add_child(laser)
	stag = _Creature.make("stag", "ground")
	_dawn(stag)
	stag.position = Vector2(340, GY)
	stag.face(1.0)
	world.add_child(stag)
	big = _Creature.make("bigtick", "walk")
	_dawn(big)
	big.position = Vector2(424, GY)
	world.add_child(big)
	old = _Puppet.of(j.keeper)
	old.older = true
	old.hover = 0.7
	world.add_child(old)
	for a: Array in [["walker", "walk", 250], ["tick", "walk", 470], ["tick", "jump", 520]]:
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


var folk: Array = []


func _dawn(c) -> void:
	c.light(Color("1a1030"), Color("48305c"), Color("ffc08a"), Vector2(1, -1))


func _to(s: String) -> void:
	step = s
	st = 0.0
	mark(s)


func tick(delta: float) -> void:
	_advance(delta, "home")
	st += delta
	var lines_over: bool = not j.speaking()
	match step:
		"calm":
			if t >= Pact.HOME_LINES_S:
				_to("fall")
				_Sfx.play("ship_liftoff", -20.0, 1.5)
		"fall":
			_fall_pod(delta)
			if st > 1.2 and not _quiet:
				_quiet = true
				j.say(Pact.HOME_A, _mouth)
			if st > 6.0 and lines_over:
				_to("go")
		"go":
			kv = move_toward(kv, 46.0, 60.0 * delta)
			if kx > POD_X - 104.0:
				kv = move_toward(kv, 0.0, 150.0 * delta)
				if st > 1.0 and kv <= 1.0:
					_to("meet")
		"meet":
			kv = 0.0
			if rookie == null:
				rookie = _Puppet.of(j.keeper)
				rookie.position = Vector2(POD_X, GY)
				rookie.modulate.a = 0.0
				world.add_child(rookie)
				_Sfx.play("ship_door_open", -16.0, 1.3)
			if st > 2.2:
				_to("speak")
				j.say([["runes", Pact.LAST_LINE]], func(_w): return Vector2(kx - cam, GY - 46.0), 3.0)
		"speak":
			if st > 2.0 and lines_over:
				_to("rest")
		"rest":
			if st > 3.0 and t >= 20.0:
				over = true
	kx += kv * delta
	old.vel = Vector2(kv, 0)
	old.position = Vector2(round(kx), GY)
	if step in ["fall", "go", "meet", "speak", "rest"]:
		old.look(1.0)
	old.tick(delta)
	# the tick that followed the keeper home still does
	var want: float = kx + 26.0 if step in ["calm", "fall"] else kx - 34.0
	var dx: float = want - big.position.x
	if absf(dx) > 5.0:
		big.position.x += clampf(dx * 1.6, -54.0, 54.0) * delta
		big.act("walk", 1.0)
		big.face(dx)
	else:
		big.act("walk", 0.0)
		big.face(1.0 if step != "calm" else -1.0)
	stag.breathe()
	for c in folk:
		var r: float = c.home.x + sin(clock * 0.25 + c.t0) * 26.0
		c.face(r - c.position.x)
		c.position.x = r
	if rookie != null:
		rookie.modulate.a = minf(1.0, rookie.modulate.a + delta * 2.0)
		rookie.position.x = maxf(POD_X - 34.0, rookie.position.x - delta * (26.0 if step != "meet" or st > 0.6 else 0.0))
		rookie.look(-1.0)
		rookie.vel = Vector2.ZERO
		rookie.tick(delta)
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
	dust.tick(delta)
	laser.queue_redraw()
	_view(delta)


func _mouth(who: String) -> Vector2:
	if who == "creature":
		return Vector2(stag.position.x - cam, GY - 98.0)
	return Vector2(kx - cam, GY - 46.0)


# The pod comes down out of the morning, beyond the willow.
func _fall_pod(delta: float) -> void:
	var u: float = st / 4.6
	var to := Vector2(POD_X - 20.0, GY - 33.0)
	if u < 1.0:
		pod.visible = true
		var from := Vector2(360, -60)
		pod.position = from.lerp(to, u * u).round()
		if randf() < delta * 90.0:
			dust.add(pod.position + Vector2(18 + randf_range(-4, 4), 4), Vector2(randf_range(-10, 4), randf_range(-26, -8)), randf_range(0.5, 1.5), [1.0, 2.0, 3.0].pick_random(), [Color("ffce99"), Color("e8914d"), Color("cf7c98")].pick_random())
	elif not marks.any(func(m): return m[0] == "landed"):
		mark("landed")
		pod.position = to
		shake = 5.0
		_Sfx.play("ship_land", -17.0, 1.35)
		for i in 60:
			dust.add(Vector2(POD_X + randf_range(-22, 22), GY - 2), Vector2(randf_range(-70, 70), randf_range(-52, -4)), randf_range(0.6, 1.9), [2.0, 2.0, 3.0].pick_random(), [Color("8a5a78"), Color("b96e64"), Color("6a4585")].pick_random())


func _view(delta: float) -> void:
	var goal: float = clampf(kx - V.x * (0.50 if step in ["calm", "fall"] else 0.46), 0.0, W - V.x)
	if step in ["meet", "speak", "rest"]:
		goal = W - V.x
	cam = goal if delta <= 0.0 else lerpf(cam, goal, 1.0 - exp(-delta * 1.1))
	shake = maxf(0.0, shake - delta * 6.0)
	var s := Vector2(randf_range(-shake, shake), randf_range(-shake, shake)).round()
	var span: float = W - V.x
	sky.position = Vector2(-round(span * 0.5 + (cam - span * 0.5) * 0.1), 0)
	far.position = Vector2(-round(span * 0.5 + (cam - span * 0.5) * 0.4), 0)
	flock.position = sky.position
	world.position = Vector2(-round(cam), 0) + s
	grass.position = Vector2(clampf(-round(span * 0.5 + (cam - span * 0.5) * 1.35), V.x - W, 0.0), 0)
	# the far hills slide; their picture is as wide as the ground's
	sky.position.x = clampf(sky.position.x, V.x - W, 0.0)
	far.position.x = clampf(far.position.x, V.x - W, 0.0)


# To the last words at once (held keys); those play out.
func skip_to_end() -> void:
	if step in ["speak", "rest"] or over:
		return
	j.clear_lines()
	mark("skipped")
	pod.visible = true
	pod.position = Vector2(POD_X - 20.0, GY - 33.0)
	kx = POD_X - 100.0
	kv = 0.0
	t = maxf(t, 20.0)
	if rookie == null:
		rookie = _Puppet.of(j.keeper)
		rookie.position = Vector2(POD_X - 34.0, GY)
		world.add_child(rookie)
	_to("speak")
	j.say([["runes", Pact.LAST_LINE]], func(_w): return Vector2(kx - cam, GY - 46.0), 1.0)


# The new dome's laser finds its first target: a thin red line on the old
# keeper, hanging there while the words do. It doesn't fire.
class _Laser extends Node2D:
	var s

	func _draw() -> void:
		if s.step not in ["meet", "speak", "rest"] or (s.step == "meet" and s.st < 1.0):
			return
		var from := Vector2(POD_X, GY - 34)
		var to := Vector2(s.kx + 8, GY - 16)
		var a: float = 0.5 + 0.2 * sin(s.clock * 9.0)
		if s.step == "rest":
			a *= clampf(1.0 - s.st / 2.0, 0.0, 1.0)     # and it goes out
		if a > 0.01:
			var n: int = int(from.distance_to(to) / 3.0)
			for i in n:
				if i % 3 != 2:
					draw_rect(Rect2(from.lerp(to, float(i) / n).round(), Vector2(2, 1)), Color(1.0, 0.30, 0.28, a))
