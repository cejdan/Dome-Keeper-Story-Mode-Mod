extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# The parley at the dome (#478), in the level itself, on every player's own
# game. Night comes down, the run's three translators rise over the dome and
# sing the keeper's words out in blue; eyes open in the dark; one of the
# creatures walks in, lamps waking in its antlers, flowers where it treads;
# they talk; the keeper lays down the drill, for good; a bolter comes for them.
# The journey (pact/journey.gd) gives it time, keys, words and fades.

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const TranslatorArt = preload("res://mods-unpacked/flantor-StoryMode/data/translator_art.gd")
static var _TranslatorArt = TranslatorArt  # calls go through this: lazy_preload makes const-preload calls slow
const SurfaceShot = preload("res://mods-unpacked/flantor-StoryMode/endings/surface_shot.gd")
const SPRITE_MAT := "res://systems/style/materials/sprite_palette.tres"

const NAME := "StoryPactParley"
# Absolute z: over the dome's glass (32).
const Z_WASH := 40
const Z_EYES := 42
const Z_FOLK := 44
const Z_AIR := 46
const Z_WORDS := 60
const KEEPER_DX := 96.0              # where the keeper stands, right of the dome's middle
const GUEST_DX := 168.0              # and who comes to talk
const FROM_DX := 520.0               # out of the dark
const GUEST_SPEED := 46.0
const HOLD_S := 1.5                  # holding a key this long lays the drill down
const AUTO_S := 14.0                 # nobody does: the keeper does on their own
const ANTLERS: Array = [Vector2(-12, -67), Vector2(-5, -72), Vector2(3, -64), Vector2(9, -72), Vector2(15, -66), Vector2(12, -57), Vector2(-9, -58)]

var buyer = null                     # the keeper who built it
var chains: int = 0                  # broken this run
var dome: Vector2
var words: Node2D
var step: String = "night"
var st: float = 0.0                  # seconds into the step
var night: float = 0.0
var pups: Array = []                 # {"p", "k", "from", "to"}
var guest = null
var ride = null
var gx: float = 0.0
var lamps: float = 0.0               # antler lamps awake
var wash: ColorRect
var eyes: Node2D
var pairs: Array = []
var bow: float = 0.0                 # all the eyes close at once
var devices: Array = []              # {"s", "at", "goal", "t"}
var rings: Array = []                # {"p", "t", "col", "k"}
var sprouts: Array = []              # {"x", "t", "kind"}
var fx: Node2D
var air: Motes
var held_s: float = 0.0
var drop: Dictionary = {}            # the drill on the ground
var tremor: float = 0.0
var shot = null
var _ring_t: float = 0.0
var _step_t: float = 0.0
var _said: int = 0
var _hidden: Array = []


static func find():
	return Level.map.get_node_or_null(NAME) if Level.map != null and is_instance_valid(Level.map) else null


func setup() -> bool:
	var d = Level.getDome("team1")
	if d == null or not is_instance_valid(d):
		return false
	name = NAME
	top_level = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dome = d.global_position + Vector2(0, 2)
	return true


func _sub(z: int, n: Node2D = null) -> Node2D:
	var c: Node2D = n if n != null else Node2D.new()
	c.z_as_relative = false
	c.z_index = z
	add_child(c)
	return c


func start() -> void:
	var w := _sub(Z_WASH)
	wash = ColorRect.new()
	wash.size = Vector2(2400, 1500)
	wash.position = dome - Vector2(1200, 900)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(SH + "wash.gdshader")
	m.set_shader_parameter("px", wash.size)
	m.set_shader_parameter("pool", Vector2(1200.0 + 40.0, 900.0 - 34.0) / wash.size)
	m.set_shader_parameter("pool_r", 150.0)
	wash.material = m
	w.add_child(wash)
	eyes = _Eyes.new()
	eyes.s = self
	_sub(Z_EYES, eyes)
	var folk := _sub(Z_FOLK)
	_keepers(folk)
	air = motes(folk, 300)
	fx = _Fx.new()
	fx.s = self
	_sub(Z_AIR, fx)
	var mat: Material = load(SPRITE_MAT)
	var deal: Array = _TranslatorArt.deal()
	for i in 3:
		var s := Sprite2D.new()
		s.texture = _TranslatorArt.icon(str(deal[i]))
		s.material = mat
		s.visible = false
		folk.add_child(s)
		devices.append({"s": s, "goal": Vector2([-40, 0, 40][i], [-104, -122, -104][i]), "t": -1.0})
	words = _sub(Z_WORDS)
	_open_eyes_plan()
	for k in Keepers.getAll():
		if is_instance_valid(k):
			_hidden.append(k)
	shot = load("res://mods-unpacked/flantor-StoryMode/endings/surface_shot.gd").new()
	if shot.setup():
		add_child(shot)
		shot.frame(50.0, 78.0, 560.0, 300.0, 3.2)
	else:
		shot.free()
		shot = null
	# a storm over the dome blows itself out
	for sky in get_tree().get_nodes_in_group("team1.weather"):
		if is_instance_valid(sky) and sky.has_method("stop"):
			sky.stop()
	j.music.play("call", -2.0, 2.5, 1.0)


# The run's keepers climb out of the dome: the buyer in front.
func _keepers(folk: Node2D) -> void:
	var all: Array = []
	if buyer != null and is_instance_valid(buyer):
		all.append(buyer)
	for k in Keepers.getAll():
		if is_instance_valid(k) and not all.has(k):
			all.append(k)
	if all.is_empty():
		all.append(null)
	for i in all.size():
		var p = _Puppet.of(all[i])
		var from: Vector2 = dome + Vector2(10, -20)
		if all[i] != null and all[i].global_position.distance_to(dome) < 150.0:
			from = all[i].global_position + Vector2(0, 12)
		p.position = from
		folk.add_child(p)
		pups.append({"p": p, "k": all[i], "from": from, "to": dome + Vector2(KEEPER_DX - i * 20.0, 0)})


func _open_eyes_plan() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Level.levelSeed, "pact_eyes"])
	for i in 64:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var d: float = rng.randf_range(0.0, 1.0)
		var air_: bool = rng.randf() < 0.36
		var x: float = side * lerpf(168.0, 430.0, d)
		var y: float = -rng.randf_range(7.0, 26.0) if not air_ else -rng.randf_range(60.0, 205.0)
		pairs.append({"p": Vector2(x, y), "at": 0.4 + absf(absf(x) - 168.0) / 262.0 * 2.2 + rng.randf() * 2.0, "w": rng.randi_range(3, 7), "big": rng.randf() < 0.25,
			"ph": rng.randf() * 7.0, "col": [Color("ffb45c"), Color("ffcf87"), Color("ff8a5c"), Color("ffcf87")][rng.randi() % 4], "air": air_})


func _cam():
	var cam = shot._cams[0]["cam"] if shot != null and not shot._cams.is_empty() else null
	return cam if cam != null and is_instance_valid(cam) else null


# Words keep the same size on screen whatever the camera shows.
func word_scale() -> float:
	var cam = _cam()
	return 0.94 / cam.zoom.x if cam != null else 0.36


# How wide a line may run: inside the view (a split one is narrow), the
# keeper's clear of the stag's antlers.
func word_width(who: String) -> float:
	var cam = _cam()
	var w: float = cam.get_viewport_rect().size.x * 0.90 if cam != null else INF
	return minf(w, 104.0 / word_scale()) if who == "keeper" and guest != null else w


# Where a line `w` wide (world px) stands so that the view shows all of it.
func keep_in(x: float, w: float) -> float:
	var cam = _cam()
	if cam == null:
		return x
	var room: float = maxf(0.0, (cam.get_viewport_rect().size.x / cam.zoom.x * 0.96 - w) / 2.0)
	var mid: float = cam.get_screen_center_position().x
	return clampf(x, mid - room, mid + room)


# Over the level again as it was, but for who has gone (the journey covers it).
func leave() -> void:
	if shot != null and is_instance_valid(shot):
		shot.set_process(false)
	visible = false
	set_process(false)


func _to(s: String) -> void:
	step = s
	st = 0.0
	mark(s)


func keeper_at() -> Vector2:
	return pups[0]["p"].position


func _mouth(who: String) -> Vector2:
	if who == "creature":
		return Vector2(lerpf(gx, dome.x + 108.0, 0.5), dome.y - 90.0)
	if step in ["night", "call"]:
		return Vector2(dome.x, dome.y - 146.0)      # over the dome, through the machines
	return Vector2(keeper_at().x, dome.y - 40.0)


func wants_tap() -> bool:
	return step == "ask"


# Holding a key lays the drill down here: it doesn't count toward a skip.
func wants_hold() -> bool:
	return step == "ask"


func tick(delta: float) -> void:
	_advance(delta, "")
	st += delta
	for k in _hidden:
		if is_instance_valid(k):
			k.visible = false
	match step:
		"night":
			for i in 3:
				if devices[i]["t"] < 0.0 and st > 2.2 + i * 0.8:
					devices[i]["t"] = 0.0
					devices[i]["s"].visible = true
					j.music.note("chime", [0.0, 4.0, 7.0][i], -3.0)
			if st > 5.4:
				_to("call")
				j.say(Pact.CALL, _mouth)
		"call":
			_sing_out(delta)
			if not j.speaking():
				_to("wait")
		"wait":
			if st > 1.4 and guest == null:
				_come()
			if st > 1.6:
				_to("come")
		"come":
			if gx <= dome.x + GUEST_DX:
				if st > 1.0 and lamps >= ANTLERS.size():
					_to("talk")
					# in close on the two of them; the machines rise out of the way
					if shot != null:
						shot.max_zoom = 8.0
						shot.frame(112.0, 66.0, 384.0, 212.0, 6.0)
					for i in 3:
						devices[i]["goal"] = Vector2([-44, 0, 44][i], [-136, -152, -136][i])
					var mid_: Array = Pact.PARLEY_NO_CHAINS if chains <= 0 else Pact.PARLEY_ONE_CHAIN if chains == 1 else Pact.PARLEY_CHAINS
					var all: Array = Pact.PARLEY_A.duplicate()
					for l: Array in mid_:
						all.append([l[0], str(l[1]).replace("{n}", str(chains))])
					_said = j.shown.size() + Pact.PARLEY_A.size()
					all.append_array(Pact.PARLEY_B)
					j.say(all, _mouth)
		"talk":
			# the sleeper turns over as they speak of it
			if _said >= 0 and j.shown.size() > _said:
				_said = -1
				tremor = 1.0
				InputSystem.shake(5.0, 1.6, 10.0)
				_Sfx.play("roar", -19.0, 0.42)
			if not j.speaking():
				_to("ask")
				j.hint = Pact.LAY_DOWN
		"ask":
			# holding it here is the promise, not a skip
			var h: bool = j.input != null and is_instance_valid(j.input) and j.input.held
			held_s = clampf(held_s + (delta if h else -delta * 1.5), 0.0, HOLD_S)
			if held_s >= HOLD_S or st > AUTO_S:
				j.hint = ""
				_lay_down()
		"down":
			if st > 4.6:
				_to("promise")
				j.say(Pact.PARLEY_C, _mouth)
		"promise":
			if not j.speaking():
				_to("ride")
				ride = _Creature.make("bolter", "fly", true)
				ride.light(Color("120c22"), Color("3b2a58"), Color("ffb071"), Vector2(1, 1))
				ride.carry(Color("ffb45c"), Vector2(0, ride.body().end.y + 2))
				ride.position = dome + Vector2(-380, -230)
				fx.get_parent().move_child(fx, -1)
				pups[0]["p"].get_parent().add_child(ride)
		"ride":
			_ride(delta)
	night = move_toward(night, 1.0, delta / 4.0)
	wash.material.set_shader_parameter("night", soft(night))
	tremor = maxf(0.0, tremor - delta * 0.4)
	_people(delta)
	_devices(delta)
	for p: Dictionary in pairs:
		if step != "night" and (step != "call" or j.shown.size() >= 2):
			p["at"] -= delta
	bow = move_toward(bow, 1.0 if step == "down" and st > 2.2 and st < 3.7 else 0.0, delta * 3.5)
	if randf() < delta * 3.0:
		air.add(dome + Vector2(randf_range(-300, 300), -randf_range(4, 120)), Vector2.ZERO, randf_range(3, 6), 1.0, Color("ffcf87"), "firefly")
	air.tick(delta)
	var i: int = rings.size() - 1
	while i >= 0:
		rings[i]["t"] += delta
		if rings[i]["t"] > 1.8:
			rings.remove_at(i)
		i -= 1
	for s: Dictionary in sprouts:
		s["t"] += delta
	if not drop.is_empty():
		drop["t"] += delta
	eyes.queue_redraw()
	fx.queue_redraw()


func tap() -> void:
	pass


# The machines sing the keeper's words out over the planet.
func _sing_out(delta: float) -> void:
	_ring_t -= delta
	if _ring_t <= 0.0:
		_ring_t = 0.62
		var d: Dictionary = devices[int(clock / 0.62) % 3]
		rings.append({"p": d["s"].position, "t": 0.0, "col": Pact.BLUE, "k": 1.0})


func _come() -> void:
	guest = _Creature.make("stag", "ground")
	guest.light(Color("120c22"), Color("3b2a58"), Color("e8914d"), Vector2(-1, -1))
	gx = dome.x + FROM_DX
	guest.position = Vector2(gx, dome.y)
	guest.face(-1.0)
	pups[0]["p"].get_parent().add_child(guest)


func _people(delta: float) -> void:
	for d: Dictionary in pups:
		var p = d["p"]
		if step != "ride":
			# up through the dome's roof hatch and down beside it
			var u: float = ramp(t, 0.5, 3.0)
			var a: Vector2 = d["from"]
			var b: Vector2 = d["to"]
			var at: Vector2 = a.lerp(b, u) + Vector2(0, -sin(u * PI) * 84.0)
			p.vel = (at - p.position) / maxf(delta, 0.001) if u > 0.0 and u < 1.0 else Vector2.ZERO
			p.position = at
			p.look(1.0)
		p.tick(delta)
	if guest != null:
		var goal: float = dome.x + GUEST_DX
		if gx > goal:
			var slow: float = clampf((gx - goal) / 26.0, 0.35, 1.0)
			gx = maxf(goal, gx - GUEST_SPEED * slow * delta)
			guest.act("walk", 0.95 * slow)
			_step_t += delta * slow
			if _step_t > 0.62:
				_step_t = 0.0
				sprouts.append({"x": gx + randf_range(-9, 9), "t": 0.0, "kind": randi() % 4})
				sprouts.append({"x": gx + randf_range(-16, 16), "t": -0.2, "kind": randi() % 4})
				InputSystem.shake(1.5, 0.15, 14.0)
				_Sfx.play("pact_drill", -27.0, 0.4)
		else:
			guest.breathe()
		guest.position = Vector2(round(gx), dome.y)
		# lamps wake in the antlers as it comes into the light
		if gx < dome.x + FROM_DX - 90.0 and lamps < ANTLERS.size():
			var was: int = int(lamps)
			lamps = minf(ANTLERS.size(), lamps + delta * 1.5)
			if int(lamps) != was:
				j.music.note("chime", [0.0, 2.0, 4.0, 7.0, 9.0, 12.0, 14.0][was], -9.0)
				var at: Vector2 = guest.position + Vector2(-ANTLERS[was].x, ANTLERS[was].y)
				for i in 5:
					air.add(at, Vector2.from_angle(randf() * TAU) * randf_range(6, 22), randf_range(0.4, 0.9), 1.0, Pact.GOLD)


func _devices(delta: float) -> void:
	for i in 3:
		var d: Dictionary = devices[i]
		if d["t"] < 0.0:
			continue
		var was: float = d["t"]
		d["t"] += delta
		var u: float = soft(d["t"] / 1.9)
		d["at"] = (d.get("at", d["goal"]) as Vector2).lerp(d["goal"], 1.0 - exp(-delta * 0.9))
		var at: Vector2 = dome + Vector2(0, -30).lerp(d["at"], u) + Vector2(0, round(sin(clock * 1.6 + i * 2.1) * 2.0))
		d["s"].position = at.round()
		d["s"].modulate.a = clampf(d["t"] * 2.0, 0.0, 1.0)
		if was < 1.9 and d["t"] >= 1.9:
			rings.append({"p": at, "t": 0.0, "col": Pact.GOLD, "k": 0.6})


# It falls out of the keeper's hands for good, and something grows on it.
func _lay_down() -> void:
	_to("down")
	drop = {"from": keeper_at() + Vector2(8, -14), "to": Vector2(keeper_at().x + 30.0, dome.y - 3.0), "t": 0.0, "hit": false}
	for d: Dictionary in pups:
		d["p"].drill = false


func _ride(delta: float) -> void:
	var p = pups[0]["p"]
	var seat := Vector2(-2, ride.body().position.y + 4)
	if st < 2.8:
		var u: float = soft(st / 2.6)
		var land: Vector2 = keeper_at() + Vector2(-2, -26)
		var from: Vector2 = dome + Vector2(-380, -230)
		ride.position = (from.lerp(land, u) + Vector2(0, sin(u * PI) * 26.0)).round()
		ride.face(1.0)
	else:
		var u: float = maxf(0.0, st - 3.5)
		var lift := Vector2(u * u * 46.0, -u * u * 40.0 - u * 6.0)
		var base: Vector2 = pups[0]["to"] + Vector2(-2, -26)
		ride.position = (base + lift + Vector2(0, sin(st * 5.0) * 1.5)).round()
		p.hover = 0.0
		var hop: float = ramp(st, 2.8, 3.4)
		p.position = (pups[0]["to"] as Vector2).lerp(ride.position + seat, hop)
		if guest != null:
			guest.face(1.0)
	p.vel = Vector2.ZERO
	if st > 4.6:
		j.fade(1.0, 1.3, Color.BLACK)
	if st > 6.1:
		over = true


# --- drawing ---------------------------------------------------------------------------

static func _disc(n: Node2D, at: Vector2, r: int, col: Color) -> void:
	for y in range(-r, r + 1):
		var w: int = int(sqrt(float(r * r - y * y)) + 0.5)
		n.draw_rect(Rect2(at.x - w, at.y + y, w * 2 + 1, 1), col)


class _Eyes extends Node2D:
	var s

	func _draw() -> void:
		for p: Dictionary in s.pairs:
			if p["at"] > 0.0:
				continue
			var age: float = -p["at"]
			var open: float = clampf(age * 5.0, 0.0, 1.0)
			# they blink, and once they all bow
			if fposmod(s.clock + p["ph"], 5.3) < 0.14 or s.bow > 0.5:
				open = 0.0
			var pt: Vector2 = s.dome + p["p"]
			if p["air"]:
				pt += Vector2(sin(s.clock * 0.6 + p["ph"]) * 5.0, cos(s.clock * 0.9 + p["ph"]) * 3.0)
			else:
				pt.y += s.bow * 5.0
			pt = pt.round()
			var c: Color = p["col"]
			var h: int = 2 if p["big"] else 1
			for q in [0, 1]:
				var e := Vector2(pt.x + (p["w"] if q == 1 else 0), pt.y)
				if open > 0.4:
					draw_rect(Rect2(e - Vector2(1, 0), Vector2(2 + h, h)), Color(c.r, c.g, c.b, 0.16))
					draw_rect(Rect2(e - Vector2(0, 1), Vector2(h, 2 + h)), Color(c.r, c.g, c.b, 0.16))
					draw_rect(Rect2(e, Vector2(h, h)), c)
				else:
					draw_rect(Rect2(e + Vector2(0, h - 1), Vector2(h, 1)), Color(c.r, c.g, c.b, 0.35))


class _Fx extends Node2D:
	var s

	func _draw() -> void:
		for r: Dictionary in s.rings:
			var u: float = r["t"] / 1.8
			var c: Color = r["col"]
			var rad: float = 8.0 + u * 150.0 * r["k"]
			var n: int = int(rad * 1.6)
			for i in n:
				if (i + int(rad)) % 3 == 0:
					continue
				var a: float = TAU * i / n
				draw_rect(Rect2((r["p"] + Vector2(cos(a), sin(a) * 0.72) * rad).round(), Vector2.ONE), Color(c.r, c.g, c.b, (1.0 - u) * 0.8))
		for d: Dictionary in s.devices:
			if d["t"] >= 0.0:
				var at: Vector2 = d["s"].position
				var a: float = clampf(d["t"], 0.0, 1.0) * (0.8 + 0.2 * sin(s.clock * 4.0 + at.x))
				var c: Color = s.Pact.BLUE
				for r: int in [15, 11, 7]:
					s._disc(self, at, r, Color(c.r, c.g, c.b, 0.06 * a))
		if s.guest != null:
			for i in int(s.lamps):
				var o: Vector2 = s.ANTLERS[i]
				var at: Vector2 = (s.guest.position + Vector2(o.x * s.guest.facing(), o.y)).round()
				var f: float = 0.8 + 0.2 * sin(s.clock * 4.0 + i * 1.7)
				for r: int in [7, 5, 3]:
					s._disc(self, at, r, Color(1.0, 0.68, 0.34, 0.09 * f))
				draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), Color("ffd48e"))
				draw_rect(Rect2(at, Vector2.ONE), Color("fffbe8"))
		for f: Dictionary in s.sprouts:
			if f["t"] > 0.0:
				_flower(Vector2(round(f["x"]), s.dome.y), clampf(f["t"] / 0.9, 0.0, 1.0), f["kind"], 5 + int(f["x"]) % 4)
		if s.tremor > 0.0:
			# violet light through the ground, far down
			for i in 40:
				var x: float = round(s.dome.x - 190 + i * 13)
				var k: float = absf(sin(i * 12.9898) * 43758.5453)
				k -= floorf(k)
				draw_rect(Rect2(x, s.dome.y + 3 + int(k * 14), 2 + int(k * 7), 1), Color(0.73, 0.31, 0.63, s.tremor * (0.4 + 0.6 * k)))
		if not s.drop.is_empty():
			_drill()
		if s.step == "ask" and s.held_s > 0.0:
			var w: float = 34.0
			var p: Vector2 = (s.keeper_at() + Vector2(-w / 2.0, 7)).round()
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2, 5)), Color(0.03, 0.02, 0.06, 0.8))
			draw_rect(Rect2(p, Vector2(round(w * s.held_s / s.HOLD_S), 3)), Color("ffe3a0"))
		if s.step in ["talk", "ask"] and s.pups[0]["p"].drill:
			_tool(s.keeper_at() + Vector2(9, -11), 0.0)

	# the drill: grip, body, a steel bit
	func _tool(at: Vector2, tip: float) -> void:
		draw_set_transform(at.round(), tip)
		draw_rect(Rect2(-5, -2, 6, 4), Color("a24e53"))
		draw_rect(Rect2(-5, -2, 6, 1), Color("f08959"))
		draw_rect(Rect2(-4, 2, 2, 2), Color("3e4357"))
		draw_rect(Rect2(1, -2, 2, 4), Color("779fc5"))
		draw_rect(Rect2(3, -1, 2, 2), Color("b6d8e8"))
		draw_rect(Rect2(5, 0, 2, 1), Color("f1f1ef"))
		draw_set_transform(Vector2.ZERO)

	func _drill() -> void:
		var d: Dictionary = s.drop
		var u: float = clampf(d["t"] / 0.55, 0.0, 1.0)
		var at: Vector2 = (d["from"] as Vector2).lerp(d["to"], u) + Vector2(0, -sin(u * PI) * 10.0)
		if u >= 1.0 and not d["hit"]:
			d["hit"] = true
			s._Sfx.play("pact_drill", -8.0, 0.8)
			InputSystem.shake(3.0, 0.2, 14.0)
			for i in 8:
				s.air.add(at, Vector2(randf_range(-26, 26), randf_range(-24, -4)), randf_range(0.3, 0.7), 1.0, Color("6a5a78"))
		_tool(at, u * 0.5)
		# moss over it, then a flower through it
		var g: float = clampf((d["t"] - 1.2) / 1.6, 0.0, 1.0)
		if g > 0.0:
			for i in int(g * 12.0):
				draw_rect(Rect2((at + Vector2(-6 + (i * 7) % 12, -3 + (i * 5) % 5)).round(), Vector2(2, 1)), [Color("4f8254"), Color("7fb069"), Color("35634a")][i % 3])
			_flower(at + Vector2(0, 1), g, 4, 17)
			if g >= 1.0 and not d.has("bloom"):
				d["bloom"] = true
				s.j.music.note("chime", 12.0, -2.0)
				s.rings.append({"p": at + Vector2(0, -16), "t": 0.0, "col": Color("ffe3a0"), "k": 1.3})
				for i in 26:
					s.air.add(at + Vector2(0, -16), Vector2.from_angle(randf() * TAU) * randf_range(8, 40), randf_range(1.0, 2.6), [1.0, 2.0].pick_random(), [Color("f7dce2"), Color("ffe3a0"), Color("f0a0b8")].pick_random(), "petal")

	func _flower(at: Vector2, g: float, kind: int, tall: int) -> void:
		var h: int = int(ceilf(tall * minf(1.0, g * 1.5)))
		for i in h:
			draw_rect(Rect2(round(at.x + sin(i * 0.4 + at.x + s.clock * 0.8) * i * 0.05), round(at.y - 1 - i), 1, 1), Color("5c9a60"))
		if tall > 6 and g > 0.4:
			draw_rect(Rect2(at.x + 1, at.y - tall / 2.0, 2, 1), Color("7fb069"))
		if g < 0.6:
			return
		var p := Vector2(round(at.x + sin(h * 0.4 + at.x + s.clock * 0.8) * h * 0.05), round(at.y - h - 1))
		var c: Color = [Color("8fe0f0"), Color("f0a0b8"), Color("ffcf87"), Color("b9a0ff"), Color("ffe9b0")][kind]
		var r: int = 2 if kind == 4 and g > 0.85 else 1
		s._disc(self, p, r + 3, Color(c.r, c.g, c.b, 0.10))
		draw_rect(Rect2(p.x - r, p.y, r * 2 + 1, 1), c)
		draw_rect(Rect2(p.x, p.y - r, 1, r * 2 + 1), c)
		if r > 1:
			draw_rect(Rect2(p.x - 1, p.y - 1, 3, 3), c)
		draw_rect(Rect2(p, Vector2.ONE), Color("fffbe8"))
