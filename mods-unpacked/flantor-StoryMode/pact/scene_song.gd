extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# The Long Song (#478), timed by music/pact_song.ogg in bars of
# Pact.SONG_BAR_S: the keeper's whistle alone over the dark lake (bar 0), the
# city joins and wakes (4), everything at once, lanterns by the thousand (8),
# then down with the roots, through the rock, past the chains (16), to the
# great eye, which listens, and shuts (20).

const Vista = preload("res://mods-unpacked/flantor-StoryMode/pact/vista.gd")

const DEEP_H := 1500.0
const EYE_AT := Vector2(190, 1254)

var vista
var lan: Motes                       # lanterns over the city
var spark: Motes
var specks: Specks
var group: Node2D                    # the first half, freed for the second
var deep = null
var eye: Sprite2D
var deep_air: Motes
var pulse_rect: ColorRect          # the song itself, a light going down
var head: float = 0.0                # how deep the song has come, 0..1
var shake: float = 0.0
var _bar: int = -1
var dark: ColorRect


func start() -> void:
	j.set_view(540.0)
	V = j.view()
	j.fade(0.0, 2.4)
	j.music.play("song", 1.0, 0.0, 1.2)
	group = Node2D.new()
	add_child(group)
	vista = Vista.new()
	group.add_child(vista)
	vista.build(V)
	vista.lights("asleep", 0.16)
	vista.lights("wave", 0.0)
	specks = Specks.new()
	vista.behind.add_child(specks)
	for i in 26:
		specks.fs.append({"at": Vector2.ZERO, "c": randf() * TAU, "size": randi_range(3, 5), "lamp": [Color("ffcf87"), Color("ff9db0"), Color("ffcf87"), Color("8fe0f0")].pick_random(), "r": randf_range(90, 330), "w": randf_range(0.10, 0.22) * [1, -1].pick_random(), "y": randf_range(120, 420)})
	lan = motes(vista.behind, 900)
	spark = motes(vista.behind, 400)


func bar() -> float:
	return t / Pact.SONG_BAR_S


func tick(delta: float) -> void:
	_advance(delta, "song")
	var b: float = bar()
	if int(b) != _bar:
		_bar = int(b)
		if _bar in [0, Pact.SONG_CITY_BAR, Pact.SONG_FULL_BAR, 12, Pact.SONG_DEEP_BAR, Pact.SONG_SLEEP_BAR]:
			mark("bar%d" % _bar)
	if b < float(Pact.SONG_DEEP_BAR) + 0.35:
		_above(delta, b)
	else:
		if deep == null:
			_dive()
		_below(delta, b)
	if b >= Pact.SONG_END_BAR:
		over = true


func _above(delta: float, b: float) -> void:
	var beat_s: float = Pact.SONG_BAR_S / 4.0
	var bt: float = fposmod(t, beat_s) / beat_s
	var full: float = ramp(b, 7.6, 8.1)
	# up from the water to the crown, then back to take it all in
	var bottom: float = Vista.SIZE.y - V.y
	var y: float = lerpf(bottom, 0.0, ramp(b, 2.0, 7.8))
	y = lerpf(y, bottom, ramp(b, 11.5, 15.9))
	vista.look(Vector2((Vista.SIZE.x - V.x) * (0.5 + 0.25 * sin(t * 0.05)), y))
	# four bars asleep but for the keeper's window; each bar from the fourth
	# wakes a ring of the city, and at the eighth all of it
	var wave: float = 0.05 * ramp(b, 0.0, 1.0) + 0.55 * ramp(b, 4.0, 7.6) + 1.4 * full
	vista.lights("wave", wave)
	vista.lights("asleep", lerpf(0.16, 0.9, full))
	vista.lights("gold", lerpf(0.0, 0.75, ramp(b, 8.0, 13.0)))
	vista.lights("pulse", exp(-bt * 3.4) * lerpf(0.15, 0.95, full))
	vista.lights("gain", 1.0 + 0.35 * full)
	vista.lights("ring", fposmod(b, 1.0) * 1.4 if b >= 4.0 else -1.0)
	vista.wet("glow", lerpf(0.0, 1.0, full) * (0.6 + 0.4 * exp(-bt * 3.0)))
	vista.wet("ring_r", fposmod(b, 1.0) * V.x * 0.75)
	vista.wet("ring_x", Vista.TREE.x - vista.cam.x)
	vista.tick(clock)
	# lanterns: one from the keeper, a few from the city, then all of them
	var rate: float = 0.0
	if b > 0.6:
		rate = 0.7
	if b > 4.0:
		rate = lerpf(5.0, 22.0, ramp(b, 4.0, 8.0))
	if b > 8.0:
		rate = 72.0
	if b > 14.8:
		rate = 10.0
	var n: float = rate * delta
	while n > 0.0 and (n >= 1.0 or randf() < n):
		n -= 1.0
		var big: float = [1.0, 2.0, 2.0, 2.0, 3.0, 4.0].pick_random() if b > 4.0 else 2.0
		var at := Vector2(randf_range(90, 900), randf_range(430, 505)) if b > 4.0 else Vector2(500 + randf_range(-8, 8), 470)
		var c: Color = [Color("ffce80"), Color("ffce80"), Color("ffe3a0"), Color("ff9fb0"), Color("9fe8f4")].pick_random()
		lan.add(at, Vector2(randf_range(-5, 5), -(10.0 + big * randf_range(4, 9))), randf_range(16, 30), big, c, "lantern")
	lan.tick(delta)
	if b > 7.97 and randf() < delta * 60.0:
		spark.add(Vector2(500 + randfn(0, 130), randf_range(90, 420)), Vector2(randf_range(-6, 6), randf_range(-16, 4)), randf_range(0.6, 1.8), [1.0, 1.0, 2.0].pick_random(), Color("fff0c0"))
	spark.tick(delta)
	var fly: float = ramp(b, 5.0, 8.5)
	for f: Dictionary in specks.fs:
		var a: float = f["c"] + clock * f["w"] * (1.0 + full)
		f["at"] = Vector2(500 + cos(a) * f["r"] * (1.0 + (1.0 - fly) * 1.6), f["y"] + sin(a * 2.0) * 18.0 + (1.0 - fly) * 60.0)
	specks.clock = clock
	specks.queue_redraw()
	specks.modulate.a = fly
	# under the water
	if b > Pact.SONG_DEEP_BAR - 0.55:
		j.fade(1.0, Pact.SONG_BAR_S * 0.45, Color("050412"))


func _dive() -> void:
	group.queue_free()
	layers.clear()
	j.set_view(360.0)
	V = j.view()
	j.fade(0.0, 1.0)
	deep = Node2D.new()
	add_child(deep)
	var bg := ColorRect.new()
	bg.color = Color("07060f")
	bg.size = V
	add_child(bg)
	move_child(bg, 0)
	var pic = layer("deep", false, deep)
	pic.lights("wave", 0.0)
	pic.lights("asleep", 0.0)
	pic.lights("flicker", 0.35)
	# rock beyond the picture's sides, on wide views: the same picture again
	for side in [-1, 1]:
		var more = layer("deep", false, deep)
		more.position.x = side * 640.0
		more.scale.x = -1.0
		if side == -1:
			more.position.x = 0.0
		else:
			more.position.x = 1280.0
		more.lights("wave", 0.0)
		more.lights("asleep", 0.0)
	var held := _Chains.new()
	held.broken = j.chains
	deep.add_child(held)
	eye = Sprite2D.new()
	eye.texture = load("res://mods-unpacked/flantor-StoryMode/util/assets.gd").tex("res://mods-unpacked/flantor-StoryMode/art/pact/deep_eye.png")
	eye.vframes = 6
	eye.centered = false
	eye.position = EYE_AT
	deep.add_child(eye)
	pulse_rect = glow_at(Vector2(440, 400), Color("ffb45c"), 0.5)
	deep.add_child(pulse_rect)
	deep_air = motes(deep, 400)
	dark = ColorRect.new()
	dark.color = Color(0.01, 0.005, 0.03, 0.0)
	dark.size = V
	add_child(dark)
	mark("deep")


func _below(delta: float, b: float) -> void:
	var u: float = ramp(b, Pact.SONG_DEEP_BAR + 0.2, Pact.SONG_SLEEP_BAR - 0.1)
	head = lerpf(0.02, 0.90, u)
	var top: float = clampf(head * DEEP_H - V.y * 0.52, 0.0, DEEP_H - V.y)
	var s: float = b - float(Pact.SONG_SLEEP_BAR)
	# it wakes as the song arrives: the cavern shakes, once
	shake = exp(-maxf(0.0, s + 0.55) * 2.4) * smoothstep(-0.75, -0.5, s) * 5.0
	deep.position = Vector2(round((V.x - 640.0) / 2.0 + randf_range(-shake, shake)), -round(top + randf_range(-shake, shake)))
	for l in layers:
		l.lights("wave", head + 0.02)
		l.lights("ring", head - 0.03)
		l.lights("gain", lerpf(1.35, 0.55, ramp(s, 0.0, 3.6)))
		l.lights("gold", 0.6)
	# the song falls as sparks
	if u < 1.0:
		for i in 3:
			if randf() < delta * 40.0:
				deep_air.add(Vector2(320 + randfn(0, 46), head * DEEP_H + randf_range(-70, 10)), Vector2(randf_range(-8, 8), randf_range(20, 70)), randf_range(0.6, 1.6), [1.0, 1.0, 2.0].pick_random(), [Color("ffe3a0"), Color("ffcf87")].pick_random())
	elif s < 3.2 and randf() < delta * 22.0:
		# and settles on it like snow
		deep_air.add(Vector2(320 + randf_range(-190, 190), 1130), Vector2(randf_range(-4, 4), randf_range(16, 30)), randf_range(4, 7), [1.0, 1.0, 2.0].pick_random(), [Color("ffe3a0"), Color("ffcf87"), Color("9fe8f4")].pick_random(), "petal")
	deep_air.tick(delta)
	# the eye: shut until the song is near, flies open, looks, grows heavy
	var f: int = 5
	if s > -0.62 and s < 0.0:
		f = [4, 2, 0][clampi(int((s + 0.62) / 0.06), 0, 2)]
	elif s >= 0.0:
		var keys: Array = [[0.0, 0], [0.75, 1], [0.95, 0], [1.35, 1], [1.7, 2], [1.95, 1], [2.25, 2], [2.6, 3], [2.95, 4], [3.3, 5]]
		for k: Array in keys:
			if s >= k[0]:
				f = k[1]
	if f == 0 and eye.frame == 5 or (f == 4 and eye.frame == 5 and s < 0.0):
		_Sfx.play("roar", -15.0, 0.45)
		mark("eye_open")
	if f == 5 and eye.frame != 5:
		mark("eye_shut")
	eye.frame = f
	pulse_rect.position = Vector2(100, round(head * DEEP_H - 200.0 - 60.0 * u * ramp(s, -0.4, 0.2)))
	pulse_rect.material.set_shader_parameter("power", (0.46 + 0.05 * sin(clock * 3.0)) * (1.0 - 0.75 * ramp(s, 0.2, 3.0)))
	dark.color.a = ramp(s, 2.6, 4.2) * 0.80
	if s > 4.0:
		j.fade(1.0, 1.4, Color.BLACK)


# The ten chains from the cavern's roof to the great eye; those broken this run
# hang from the rock, a stub of each still on the eye.
class _Chains extends Node2D:
	const ORDER: Array = [6, 2, 8, 4, 0, 7, 3, 9, 1, 5]
	var broken: int = 0

	func _draw() -> void:
		for i in 10:
			var a: float = PI * (1.04 + 0.92 * i / 9.0)
			var p0 := Vector2(320 + cos(a) * 285.0, 1290 + sin(a) * 176.0)
			var p1 := Vector2(320 + cos(a) * 128.0, 1332 + sin(a) * 78.0)
			var n: int = int(p0.distance_to(p1) / 7.0)
			var off: bool = ORDER.find(i) < broken
			for k in n:
				var u: float = k * 7.0 / p0.distance_to(p1)
				var q: Vector2 = p0.lerp(p1, u) + Vector2(0, 10.0 * sin(u * PI))
				if off:
					if k >= n - 3:
						pass
					elif k < 4 + (i * 3) % 4:
						q = p0 + Vector2(sin(i * 2.0) * k * 0.6, k * 7.0)
					else:
						continue
				var s: Vector2 = Vector2(6, 3) if k % 2 == 1 else Vector2(3, 6)
				var at: Vector2 = (q - s / 2.0).round()
				draw_rect(Rect2(at, s), Color("8c5a72"))
				draw_rect(Rect2(at + Vector2.ONE, (s - Vector2(2, 2)).max(Vector2.ONE)), Color("271d45"))
				if k % 2 == 1:
					draw_rect(Rect2(at, Vector2.ONE), Color("e2929d"))
