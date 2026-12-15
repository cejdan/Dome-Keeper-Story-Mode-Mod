extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# Over the clouds (#478). The music leads (music/pact_flight.ogg): take-off, the
# cruise past the giants' crowns with a flock gathering, into the cloud at
# Pact.FLIGHT_CLOUD_S, the last of which goes by, on the city, on the hit at FLIGHT_REVEAL_S, its
# lights waking from the great tree outward.

const Vista = preload("res://mods-unpacked/flantor-StoryMode/pact/vista.gd")

var sky
var moon
var far
var trees
var mid
var near
var wisp
var low: Array = []                  # more of the cloud sea, seen only while we are under it
var high: Node2D                     # everything above the clouds
var hero: Node2D
var bolter
var riders: Array = []               # every player's keeper, piled on its back
var flock: Array = []                # {"c", "from", "spot", "at", "ph", "front"}
var fog: ColorRect
var drift: float = 0.0               # how far the cloud has streamed past
var fog_x: float = 0.0               # where it ends (fog.gdshader `tail`)
var air: Motes
var stars: Motes
var sc: float = 0.0                  # how far we have flown
var spd: float = 40.0
var vista = null
var specks: Specks
var vair: Motes
var _line_i: int = 0
var _comet: float = 3.0


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 2.2)
	j.music.play("flight", 0.0, 0.0, 2.0)
	high = Node2D.new()
	add_child(high)
	sky = layer("vista_sky", false, high)
	sky.lights("asleep", 1.0)
	sky.lights("flicker", 0.5)
	stars = motes(high, 60)
	moon = layer("vista_moon", false, high)
	far = layer("fly_far", true, high)
	trees = layer("fly_trees", true, high)
	trees.lights("asleep", 1.0)
	trees.lights("flicker", 0.3)
	var back_flock := Node2D.new()
	high.add_child(back_flock)
	mid = layer("fly_mid", true, high)
	_floor(mid, Color("2d1b4b"))
	hero = Node2D.new()
	high.add_child(hero)
	bolter = _Creature.make("bolter", "fly", true)
	bolter.light(Color("0b0818"), Color("2d1b4b"), Color("e2929d"))
	hero.add_child(bolter)
	bolter.carry(Color("ffb45c"), Vector2(30, 0))
	riders = troupe(hero)
	for r in riders:
		r.hover = 0.0
		r.shine(glow_at(Vector2(40, 40), Color(1.0, 0.74, 0.46), 0.26))
	var front_flock := Node2D.new()
	high.add_child(front_flock)
	air = motes(high, 300)
	near = layer("fly_near", true, high)
	_floor(near, Color("17162d"))
	for i in 3:
		var l = layer("fly_near", true, high)
		_floor(l, Color("17162d"))
		low.append(l)
	wisp = layer("fly_wisp", true, high)
	wisp.modulate.a = 0.55
	for f: Array in [
		["stingray", "fly", 0, Vector2(-92, -46), 13.0], ["stingray", "fly", 0, Vector2(-140, 8), 14.5], ["stingray", "fly", 1, Vector2(104, 44), 16.0],
		["butterfly", "fly", 0, Vector2(150, -70), 20.0], ["butterfly", "fly", 0, Vector2(-190, -78), 21.5],
		["diver", "fly", 1, Vector2(-168, 52), 26.7], ["diver", "fly", 1, Vector2(176, 4), 27.5], ["hornet", "fly", 0, Vector2(58, -92), 29.0],
		["butterfly", "fly", 1, Vector2(-60, 66), 30.5], ["stingray", "fly", 0, Vector2(214, -30), 31.5],
	]:
		var c = _Creature.make(f[0], f[1], true)
		if f[2] == 0:
			c.light(Color("17102b"), Color("3b2061"), Color("a8506f"))
			back_flock.add_child(c)
		else:
			c.light(Color("0b0818"), Color("2d1b4b"), Color("e2929d"))
			front_flock.add_child(c)
		c.visible = false
		c.carry([Color("ffb45c"), Color("ff8aa0"), Color("ffb45c"), Color("7fdcf0")].pick_random(), Vector2(0, c.body().end.y + 1))
		flock.append({"c": c, "spot": f[3], "in": f[4], "ph": randf() * TAU, "at": Vector2(-520 if f[3].x < 60 else 560, f[3].y + randf_range(-60, 90))})
	fog = fog_rect()
	add_child(fog)


# Solid cloud under a layer's picture, for when it stands high in the view.
func _floor(l, col: Color) -> void:
	var r := ColorRect.new()
	r.color = col
	r.position = Vector2(0, l.size.y)
	r.size = Vector2(V.x, 400)
	l.add_child(r)


func tick(delta: float) -> void:
	_advance(delta, "flight")
	_say()
	if t < Pact.FLIGHT_REVEAL_S:
		_cruise(delta)
	else:
		if vista == null:
			_arrive()
		_city(delta)
	if t >= Pact.FLIGHT_END_S - 2.6:
		j.fade(1.0, 2.4, Color.BLACK)
	if t >= Pact.FLIGHT_END_S:
		over = true


func _say() -> void:
	while _line_i < Pact.FLIGHT_LINES.size() and t >= float(Pact.FLIGHT_LINES[_line_i][0]):
		var l: Array = Pact.FLIGHT_LINES[_line_i]
		j.say([[l[1], l[2]]], func(_w): return Vector2(V.x * 0.5, V.y * 0.90))
		_line_i += 1


# Along its back (an arch, highest near the front); from four on they stand on
# each other's shoulders.
const ROWS: Dictionary = {1: [1], 2: [2], 3: [3], 4: [3, 1], 5: [3, 2], 6: [3, 2, 1], 7: [4, 2, 1], 8: [4, 3, 1]}


func _seat(i: int, n: int) -> Vector2:
	var row: int = 0
	for c: int in ROWS[clampi(n, 1, 8)]:
		if i < c:
			var x: float = (c - 1) * 5.5 - i * 11.0 + (4.0 if n < 3 else -1.0)
			return Vector2(x, -25.0 + 13.0 * pow((x - 16.0) / 38.0, 2.0) - row * 13.0)
		i -= c
		row += 1
	return Vector2.ZERO


func _cruise(delta: float) -> void:
	spd = lerpf(34.0, 150.0, ramp(t, 2.0, 16.0)) + 90.0 * ramp(t, 36.0, 46.0)
	sc += spd * delta
	# out of the trees below the cloud sea, up over it; a long dip at the middle
	var up: float = 1.0 - ramp(t, 0.0, 12.5)
	var dip: float = sin(ramp(t, 30.0, 38.0) * PI) * 26.0 - 34.0 * ramp(t, 38.5, 46.0)
	var cy: float = up * 210.0 + dip
	sky.position = Vector2(round((V.x - 960.0) / 2.0 - sc * 0.004), round(-30 - cy * 0.12 + up * 26.0))
	moon.position = Vector2(round(V.x * 0.60 - sc * 0.010), round(6 + cy * -0.25 + up * 120.0))
	far.position.y = round(V.y * 0.53 - cy * 0.55 + up * 40.0)
	trees.position.y = round(6.0 - cy * 0.75)
	mid.position.y = round(V.y * 0.63 - cy * 0.95)
	near.position.y = round(V.y * 0.69 - cy * 1.25)
	for i in low.size():
		low[i].position.y = near.position.y + 78.0 * (i + 1) + round(cy * 0.1 * i)
		low[i].visible = low[i].position.y < V.y
		low[i].scroll_to(sc * (1.35 + 0.25 * i) + 190.0 + 310.0 * i)
	wisp.position.y = round(V.y * 0.36 - cy * 1.5)
	far.scroll_to(sc * 0.14)
	trees.scroll_to(sc * 0.34)
	mid.scroll_to(sc * 0.55)
	near.scroll_to(sc * 1.15)
	wisp.scroll_to(sc * 2.0)
	var hx: float = lerpf(-90.0, V.x * 0.44, ramp(t, 0.8, 8.0)) + V.x * 0.12 * ramp(t, 37.0, 46.0)
	var hy: float = V.y * 0.47 + sin(clock * 0.9) * 9.0 + up * 40.0
	var old: Vector2 = hero.position
	hero.position = Vector2(hx, hy).round()
	hero.rotation = clampf((hy - old.y) * 0.02 - up * 0.10, -0.2, 0.2)
	bolter.act("fly", 0.9 + 0.5 * up)
	for i in riders.size():
		var at: Vector2 = _seat(i, riders.size())
		# the pile sways, the top most
		at += Vector2(sin(clock * 1.7) * maxf(0.0, -at.y - 24.0) * 0.06, round(sin(clock * 5.2 - at.y * 0.03) * 1.2))
		riders[i].position = at.round()
		riders[i].tick(delta)
	for f: Dictionary in flock:
		var c = f["c"]
		if t < f["in"]:
			continue
		c.visible = true
		var goal: Vector2 = f["spot"] + Vector2(sin(clock * 0.5 + f["ph"]) * 16.0, sin(clock * 0.8 + f["ph"] * 2.0) * 10.0)
		# divers drop through the cloud and come up again
		if c.kind == "diver":
			var dv: float = fposmod(clock + f["ph"], 7.0)
			if dv < 2.2:
				goal.y += sin(dv / 2.2 * PI) * 92.0
		f["at"] = (f["at"] as Vector2).lerp(goal, 1.0 - exp(-delta * 1.1))
		c.position = (Vector2(V.x * 0.44, V.y * 0.47) + f["at"]).round()
	# lights off the wings
	if randf() < delta * 26.0 * ramp(t, 8.0, 20.0):
		var src: Vector2 = hero.position if randf() < 0.5 else (flock.pick_random()["c"].position)
		air.add(src + Vector2(randf_range(-20, 10), randf_range(-12, 12)), Vector2(-spd * randf_range(0.35, 0.7), randf_range(-8, 10)), randf_range(1.0, 2.4), [1.0, 1.0, 2.0].pick_random(), [Color("ffcf87"), Color("ff9db0"), Color("8fe0f0")].pick_random())
	air.tick(delta)
	_comet -= delta
	if _comet <= 0.0 and t > 9.0:
		_comet = randf_range(2.0, 5.0)
		var p := Vector2(randf_range(V.x * 0.2, V.x), randf_range(0, 60))
		for i in 12:
			stars.add(p + Vector2(i * 3.0, -i * 1.2), Vector2(-170, 66), 0.30 + i * 0.03, 1.0, Color("ffecd6"))
	stars.tick(delta)
	# into the cloud
	var k: float = ramp(t, Pact.FLIGHT_CLOUD_S - 1.0, Pact.FLIGHT_REVEAL_S - 2.2)
	fog.material.set_shader_parameter("cover", k * 1.05)
	drift += delta
	fog.material.set_shader_parameter("drift", drift)


const FOG_PX := 380.0                # the cloud moves this far per unit of drift (fog.gdshader)
const FOG_LAST := 0.85               # and a little slower at its end


func _arrive() -> void:
	mark("reveal")
	j.set_view(540.0)
	V = j.view()
	high.queue_free()
	layers.clear()
	vista = Vista.new()
	add_child(vista)
	move_child(vista, 0)
	vista.build(V)
	vista.lights("wave", 0.0)
	vista.lights("asleep", 0.10)
	specks = Specks.new()
	vista.behind.add_child(specks)
	for i in 17:
		specks.fs.append({"at": Vector2(-60 - i * 13 - randf() * 30, 470 + randf_range(-30, 22)), "c": randf() * TAU, "size": 7 if i == 0 else randi_range(3, 5), "lamp": Color("bfe8ff") if i == 0 else [Color("ffcf87"), Color("ff9db0"), Color("ffcf87")].pick_random(), "lag": i * 0.23 + randf() * 0.3, "off": Vector2(randf_range(-20, 20), randf_range(-16, 16)) if i > 0 else Vector2.ZERO})
	vair = motes(vista.behind, 500)
	fog.size = V
	fog_x = V.x * 360.0 / V.y + 200.0
	fog.material.set_shader_parameter("px_w", V.x)
	fog.material.set_shader_parameter("px_h", V.y)


# The flock's way in: low over the lake, round the great tree, up to its crown.
var _curve: Curve2D = null


func _path(u: float) -> Vector2:
	if _curve == null:
		_make_path()
	return _curve.sample_baked(_curve.get_baked_length() * clampf(u, 0.0, 1.0), true)


func _make_path() -> void:
	var c := Curve2D.new()
	c.add_point(Vector2(-80, 470), Vector2.ZERO, Vector2(160, 40))
	c.add_point(Vector2(330, 468), Vector2(-120, 10), Vector2(120, -10))
	c.add_point(Vector2(720, 380), Vector2(-90, 70), Vector2(60, -70))
	c.add_point(Vector2(610, 215), Vector2(110, 20), Vector2(-110, -20))
	c.add_point(Vector2(372, 262), Vector2(40, -70), Vector2(-30, 60))
	c.add_point(Vector2(470, 372), Vector2(-60, -10), Vector2.ZERO)
	_curve = c


func _city(delta: float) -> void:
	var u: float = t - Pact.FLIGHT_REVEAL_S
	# the cloud streams on, the same way, and this is the end of it
	drift += delta * FOG_LAST
	fog.material.set_shader_parameter("drift", drift)
	fog_x -= delta * FOG_LAST * FOG_PX
	fog.material.set_shader_parameter("tail", fog_x)
	fog.visible = fog_x > -360.0
	var bottom: float = Vista.SIZE.y - V.y
	vista.look(Vector2((Vista.SIZE.x - V.x) * (0.5 + 0.18 * sin(u * 0.12)), lerpf(bottom, 0.0, ramp(u, 4.0, 21.0))))
	# the lights wake: each bar of the tune takes the wave further
	var wave: float = 1.15 * ramp(u, 0.2, 17.0)
	vista.lights("wave", wave)
	var beat: float = fposmod(u, 60.0 / 72.0 * 2.0) / (60.0 / 72.0 * 2.0)
	vista.lights("pulse", exp(-beat * 5.0) * 0.55 * (1.0 - ramp(u, 18.0, 28.0)))
	vista.lights("asleep", lerpf(0.10, 0.5, ramp(u, 10.0, 20.0)))
	vista.tick(clock)
	for f: Dictionary in specks.fs:
		f["at"] = _path((u - 1.0 - f["lag"]) / 22.0) + f["off"] + Vector2(sin(clock + f["c"]) * 4.0, cos(clock * 1.3 + f["c"]) * 3.0)
		if randf() < delta * 5.0 and u > 1.0:
			vair.add(f["at"], Vector2(randf_range(-4, 4), randf_range(2, 9)), randf_range(0.8, 2.0), 1.0, f["lamp"])
	specks.clock = clock
	specks.queue_redraw()
	if randf() < delta * 10.0 * ramp(u, 4.0, 12.0):
		vair.add(Vector2(randf_range(120, 900), randf_range(300, 500)), Vector2(randf_range(-4, 4), randf_range(-12, -5)), randf_range(4, 9), [1.0, 2.0].pick_random(), [Color("ffcf87"), Color("ff9db0"), Color("8fe0f0")].pick_random(), "firefly")
	vair.tick(delta)


func tap() -> void:
	pass
