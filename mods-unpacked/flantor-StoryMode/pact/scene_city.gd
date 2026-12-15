extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# The walk through the city (#478) and the song's first lines at the well. The
# leading player walks (left, right), every other player's keeper behind them;
# the stag keeps beside them and talks at each
# place (Pact.PLACES). Lamps brighten where the keeper is; each bell sounds as
# the stag's antlers pass it, the big ones deep, the small ones high (music/
# pact_bell<n>.ogg); the creatures of the waves live here. At the nest a tick
# hatches and follows; they speak of it once it has for a bit. At the well the leader sings: a key press is the next
# note, the city and every keeper answer each line (music/pact_answer<n>.ogg).
# Online the other games take the walk and the notes from the leader's.

const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow
const Runes = preload("res://mods-unpacked/flantor-StoryMode/pleas/runes.gd")
static var _Runes = Runes  # calls go through this: lazy_preload makes const-preload calls slow

const GY := 292.0
const W := 3300.0
const WELL := 2850.0
const NEST := 2172.0                 # the egg
const FOLLOWS_S := 1.7               # the little one trots behind this long before they speak of it
const SPEED := 84.0
const BELLS := 720.0
const BELL_X: Array = [-150, -100, -52, 0, 50, 100, 148]
const ANTLER_X := -8.0               # the antlers' lamp, from the stag's feet (as stag.carry)
const BELLS_DB := -8.0               # the walk's music steps back for them
const IDLE_WALK_S := 16.0            # nobody at the keys: the keeper wanders on

var far
var mid
var main
var front
var world: Node2D
var back_folk: Node2D
var folk: Node2D
var team: Array = []                 # every player's keeper, the leader first
var tx: Array = []                   # where each of them is
var apart: float = 17.0
var stag
var tick_ = null
var kx: float = 34.0
var kv: float = 0.0
var sx: float = 96.0
var cam: float = 0.0
var place: int = 0                   # the next place on the road
var said: Dictionary = {}
var idle: float = 0.0
var walked: float = 0.0
var bells: Array = []                # {"x", "swing", "vel", "last"}
var bell_node: Node2D
var _hush: bool = false
var _bell_x: float = -1.0            # the stag's antlers, last frame (-1: not yet)
var crowd: Array = []
var air: Motes
var fx: Node2D
var beam: ColorRect
var glyphs: Array = []               # runes rising from a sung note
var mode: String = "walk"            # walk, sing, done
var phrase: int = 0
var note_i: int = 0
var since_note: float = 0.0
var answer_t: float = -1.0
var _answer_at: float = -1.0         # into the city's answer, and its next note
var _answer_i: int = 0
var sung: Array = []                 # [who, rune] for every note (playtests)
var ring: float = -1.0
var lift: float = 0.0                # how bright the song has made the place
var petal_t: float = 0.0
var flower: float = -1.0
var hatch: float = -1.0
var follows: float = 0.0
var until: Dictionary = {}           # place -> how far they go before its words are done


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 1.6)
	j.music.play("city", -1.0, 1.0, 2.5)
	var sky = layer("vista_sky")
	sky.position = Vector2(round((V.x - 960.0) / 2.0), -40)
	sky.lights("asleep", 1.0)
	far = layer("walk_far", true)
	mid = layer("walk_mid", true)
	for l in [far, mid]:
		l.lights("wave", 2.0)
	back_folk = Node2D.new()
	add_child(back_folk)
	world = Node2D.new()
	add_child(world)
	main = layer("walk_main", false, world)
	main.lights("wave", 2.0)
	main.lights("near_gain", 0.55)
	bell_node = _Bells.new()
	bell_node.s = self
	bell_node.tex = _Assets.tex("res://mods-unpacked/flantor-StoryMode/art/pact/walk_bells.png")
	world.add_child(bell_node)
	for i in BELL_X.size():
		bells.append({"x": BELLS + float(BELL_X[i]), "swing": 0.0, "vel": 0.0, "last": -9.0})
	# the light standing in the well while they sing
	beam = glow_at(Vector2(124, 300), Color(1.0, 0.66, 0.30), 0.0)
	beam.material.set_shader_parameter("column", true)
	beam.material.set_shader_parameter("steps", 14.0)
	beam.position = Vector2(round(WELL) - 62.0, GY - 300.0)
	world.add_child(beam)
	folk = Node2D.new()
	world.add_child(folk)
	_people()
	stag = _Creature.make("stag", "ground")
	stag.light(Color("0a0816"), Color("2d1b4b"), Color("e8914d"), Vector2(1, -1))
	stag.carry(Color("ffb45c"), Vector2(ANTLER_X, -74))
	folk.add_child(stag)
	team = troupe(folk)
	apart = 17.0 if team.size() <= 4 else 14.0
	for i in team.size():
		tx.append(kx - i * apart)
		team[i].shine(glow_at(Vector2(48, 48), Color(1.0, 0.74, 0.46), 0.34))
	air = motes(world, 420)
	fx = _Fx.new()
	fx.s = self
	world.add_child(fx)
	front = layer("walk_front", true)
	front.lights("wave", 2.0)
	_place(0.0)


# Who lives here: the creatures of the waves, at home.
func _people() -> void:
	var rows: Array = [
		# kind, anim, x, range, speed, flyer, y
		["walker", "walk", 180, 60, 14, false, 0], ["mucker", "walk", 560, 70, 9, false, 0],
		["tick", "walk", 610, 90, 26, false, 0], ["tick", "jump", 900, 60, 20, false, 0],
		["walker", "walk", 1010, 80, 13, false, 0], ["scarab", "idle", 1072, 0, 0, false, 0],
		["rockman", "walk", 1330, 50, 11, false, 0], ["tick", "walk", 1400, 60, 24, false, 0],
		["walker", "walk", 1960, 60, 12, false, 0], ["bigtick", "walk", 2090, 40, 12, false, 0],
		["tick", "jump", 2300, 70, 24, false, 0], ["tick", "walk", 2360, 60, 22, false, 0],
		["mucker", "walk", 2520, 40, 8, false, 0],
		["butterfly", "fly", 430, 160, 22, true, 92], ["stingray", "fly", 840, 200, 30, true, 60], ["hornet", "fly", 1290, 130, 26, true, 78],
		["stingray", "idle", 1560, 60, 9, true, 70], ["butterfly", "fly", 2010, 170, 20, true, 74], ["diver", "fly", 2430, 150, 26, true, 84],
		["shifter", "idle", 2640, 14, 5, true, 220], ["phaser", "idle", 1480, 10, 4, true, 226],
	]
	for r: Array in rows:
		if not ResourceLoader.exists("res://content/monster/%s/spriteframes.tres" % r[0]):
			continue
		var c = _Creature.make(r[0], r[1], r[5])
		c.home = Vector2(r[2], GY if not r[5] else float(r[6]))
		c.speed = r[4]
		c.data["range"] = float(r[3])
		c.data["anim"] = r[1]
		c.light(Color("1b1434"), Color("3b2a58"), Color("b4685c"), Vector2([1, -1].pick_random(), -1))
		c.position = c.home
		c.face([-1.0, 1.0].pick_random())
		if randf() < 0.6 or r[5]:
			c.carry([Color("ffb45c"), Color("ff8aa0"), Color("7fdcf0")].pick_random(), Vector2(0, -c.body().size.y - 3 if not r[5] else c.body().end.y + 1))
		folk.add_child(c)
		crowd.append(c)
	# the well's congregation: they come when it is time to sing
	for i in 9:
		var k: String = ["walker", "mucker", "tick", "rockman", "walker", "bigtick", "tick", "walker", "mucker"][i]
		var c = _Creature.make(k, "walk")
		var side: float = 1.0 if i % 3 != 0 else -1.0
		c.home = Vector2(WELL + (96 + i * 27 if side > 0.0 else -150 - i * 18), GY)
		c.data["choir"] = true
		c.data["from"] = c.home.x + 210.0 * side
		c.position = Vector2(c.data["from"], GY)
		c.light(Color("0c0a1a"), Color("30204f"), Color("b4685c"), Vector2(-side, -1))
		c.speed = 30.0
		folk.add_child(c)
		crowd.append(c)
	for i in 5:
		var c = _Creature.make(["stingray", "butterfly", "diver", "stingray", "butterfly"][i], "fly", true)
		c.home = Vector2(WELL - 130 + i * 92, 60 + (i % 3) * 34)
		c.data["choir"] = true
		c.data["from"] = c.home.x + 420.0
		c.position = Vector2(c.data["from"], c.home.y - 60)
		c.light(Color("0c0a1a"), Color("30204f"), Color("b4685c"), Vector2(1, 1))
		c.speed = 60.0
		folk.add_child(c)
		crowd.append(c)


func walking() -> bool:
	return mode == "walk" and t > 1.0


func wants_tap() -> bool:
	return mode == "sing"


func tick(delta: float) -> void:
	_advance(delta, "")
	match mode:
		"walk":
			_walk(delta)
		"sing":
			_sing(delta)
		"done":
			kv = move_toward(kv, 0.0, 200.0 * delta)
			since_note += delta
			if since_note > 2.5:
				over = true
	_place(delta)
	_folk(delta)
	_bells(delta)
	_air(delta)
	_glyphs(delta)


func _limit() -> float:
	# Not past a place before its words are done.
	var lim: float = WELL - 74.0
	for p: Dictionary in Pact.PLACES:
		if said.has(p["id"]) and not said[p["id"]]:
			lim = minf(lim, until[p["id"]])
	return lim


func _walk(delta: float) -> void:
	var d: float = j.walk_dir() if t > 0.6 else 0.0
	if d != 0.0:
		idle = 0.0
	else:
		idle += delta
		if idle > IDLE_WALK_S or t < 1.8:
			d = 1.0
	if walked < 60.0 and t > 2.2:
		j.hint = Pact.WALK_HINT
	else:
		j.hint = ""
	var x0: float = kx
	if j.leader:
		kv = move_toward(kv, d * SPEED, 260.0 * delta)
		kx = clampf(kx + kv * delta, 24.0, _limit())
	elif j.led_x >= 0.0:
		kx = lerpf(kx, j.led_x, 1.0 - exp(-delta * 9.0))
		if absf(j.led_x - kx) < 0.3:
			kx = j.led_x
		kv = lerpf(kv, clampf((kx - x0) / maxf(delta, 0.001), -SPEED, SPEED), 1.0 - exp(-delta * 10.0))
	var near: bool = kx > BELLS + BELL_X[0] - 40.0 and kx < BELLS + BELL_X[-1] + 60.0
	if near != _hush:
		_hush = near
		j.music.volume(BELLS_DB if near else -1.0, 0.7 if near else 2.5)
	walked += absf(kx - x0)
	if kx == x0:
		kv = 0.0
	# a place's words, as the keeper comes to it
	while place < Pact.PLACES.size() and kx > float(Pact.PLACES[place]["x"]) - 58.0:
		var p: Dictionary = Pact.PLACES[place]
		if p["id"] == "nest" and follows < FOLLOWS_S:
			break
		said[p["id"]] = false
		until[p["id"]] = maxf(float(p["x"]), kx) + 96.0
		mark(p["id"])
		j.say(p["lines"], _mouth)
		place += 1
	if not j.speaking():
		for id: String in said:
			if not said[id]:
				said[id] = true
				mark(id + "_done")
				if id == "wall":
					flower = 0.0
	if j.leader and said.get("well", false) and kx > WELL - 120.0:
		j.lead("sing")
		_begin_song()


# Where a line stands: over who says it.
func _mouth(who: String) -> Vector2:
	if who == "creature":
		return Vector2(stag.position.x - cam + 6.0, GY - 96.0)
	return Vector2(kx - cam, GY - 40.0)


func _begin_song() -> void:
	mode = "sing"
	mark("sing")
	j.music.play("well", 0.0, 1.5, 2.5)
	j.hint = Pact.SING_HINT
	since_note = 0.0


func _sing(delta: float) -> void:
	since_note += delta
	kx = move_toward(kx, WELL - 74.0, 40.0 * delta)
	kv = 0.0
	if _answer_at >= 0.0:
		_answer_at += delta
		if _answer_at >= _answer_i * Pact.ANSWER_BEAT_S:
			_together(Pact.TUNE[phrase], _answer_i)
			_answer_i += 1
			if _answer_i >= Pact.TUNE[phrase].size():
				_answer_at = -1.0
	if answer_t >= 0.0:
		answer_t += delta
		if answer_t > 2.6:
			answer_t = -1.0
			phrase += 1
			note_i = 0
			since_note = 0.0
			if phrase >= Pact.TUNE.size():
				mode = "done"
				j.hint = ""
				mark("sung")
				j.fade(1.0, 2.3, Color("ffe9b0"))
				return
			j.hint = Pact.SING_HINT
	elif j.leader and since_note > Pact.NOTE_IDLE_S + (1.4 if note_i == 0 else 0.0):
		_note()


func tap() -> void:
	if mode == "sing" and answer_t < 0.0 and since_note >= Pact.NOTE_GAP_S:
		_note()


# The leader's moves, on another player's game.
func follow(what: String, data: Array) -> void:
	if what == "sing" and mode == "walk":
		j.clear_lines()
		_begin_song()
	elif what == "note":
		if mode == "walk":
			_begin_song()
		phrase = data[0]
		note_i = data[1]
		answer_t = -1.0
		_note()


func _note() -> void:
	j.lead("note", [phrase, note_i])
	var line: Array = Pact.TUNE[phrase]
	j.music.note("note", float(line[note_i]), 1.0)
	mark("note")
	glyphs.append({"p": Vector2(kx + 6, GY - 30), "t": 0.0, "c": Pact.NOTE_RUNE[int(line[note_i])], "v": Vector2(randf_range(8, 16), -34 - float(line[note_i]) * 1.6), "col": Pact.BLUE})
	for i in 7:
		air.add(Vector2(kx + 4, GY - 24), Vector2(randf_range(-26, 34), randf_range(-60, -20)), randf_range(0.6, 1.4), 1.0, Pact.BLUE)
	lift = minf(1.0, lift + 0.05)
	ring = kx / W
	note_i += 1
	sung.append(["keeper", Pact.NOTE_RUNE[int(line[note_i - 1])]])
	since_note = 0.0
	if note_i >= line.size():
		j.hint = ""
		answer_t = 0.0
		get_tree().create_timer(0.5, true).timeout.connect(_answer)


func _answer() -> void:
	if not is_inside_tree():
		return
	j.music.play_over("answer%d" % (phrase + 1), 0.0)
	mark("answer%d" % (phrase + 1))
	_answer_i = 0
	_answer_at = 0.0
	lift = minf(1.0, lift + 0.12)
	for i in 22 + phrase * 14:
		air.add(Vector2(WELL + randf_range(-60, 60), GY - randf_range(0, 14)), Vector2(randf_range(-9, 9), randf_range(-70, -28)), randf_range(1.4, 3.4), [1.0, 2.0].pick_random(), [Color("ffe3a0"), Color("ffcf87"), Color("9fe8f4")].pick_random())


# One note of the city's answer: everyone there sings it, the keeper too, and
# the same rune rises from each of them.
func _together(line: Array, i: int) -> void:
	var rune: String = Pact.NOTE_RUNE[int(line[i])]
	var col: Color = Pact.RED.lerp(Pact.GOLD, 0.35 + 0.2 * phrase)
	for c in crowd + [stag]:
		if absf(c.position.x - WELL) > 420.0:
			continue
		c.data["glow"] = 1.0
		var top_: float = c.body().size.y if not c.flyer else 0.0
		glyphs.append({"p": c.position + Vector2(-5, -top_ - 4.0), "t": 0.0, "c": rune, "v": Vector2(0, -44), "col": col})
		sung.append(["creature", rune])
	for p in team:
		glyphs.append({"p": p.position + Vector2(-5, -p.tall - 8.0), "t": 0.0, "c": rune, "v": Vector2(0, -44), "col": Pact.BLUE})
		sung.append(["team", rune])


func _place(delta: float) -> void:
	var goal: float = clampf(kx - V.x * 0.42 + clampf(kv * 0.35, -20.0, 34.0), 0.0, W - V.x)
	if mode != "walk":
		goal = clampf(WELL - V.x * 0.5 + 10.0, 0.0, W - V.x)
	cam = goal if delta <= 0.0 else lerpf(cam, goal, 1.0 - exp(-delta * 2.2))
	world.position.x = -round(cam)
	far.scroll_to(cam * 0.12)
	mid.scroll_to(cam * 0.4)
	front.scroll_to(cam * 1.5)
	_team(delta)
	# the stag keeps beside the keeper, a step ahead
	var want: float = minf(kx + 60.0, WELL - 16.0 - 100.0 if mode != "walk" else 99999.0)
	if mode != "walk":
		want = WELL - 138.0 if team.size() < 2 else tx[-1] - 46.0
	var gap: float = want - sx
	var sv: float = clampf(gap * 2.4, -SPEED * 1.25, SPEED * 1.25) if absf(gap) > 5.0 else 0.0
	sx += sv * delta
	stag.position = Vector2(round(sx), GY)
	if absf(sv) > 10.0:
		stag.act("walk", clampf(absf(sv) / 46.0, 0.6, 1.7))
		stag.face(signf(sv))
	else:
		stag.breathe()
		stag.face(signf(kx - sx) if mode == "walk" else 1.0)
	stag.set_glow(_fall(stag, delta))
	main.lights("near_x", kx)
	# the song: a ring runs out from the singer along the road, the place glows
	if ring >= 0.0:
		ring += delta * 0.22
		if ring > 1.3:
			ring = -1.0
	main.lights("ring", ring)
	main.lights("gain", 1.0 + lift * 0.35)
	main.lights("gold", lift * 0.45)
	for l in [mid, far]:
		l.lights("pulse", lift * 0.5 * (0.5 + 0.5 * sin(clock * 2.0)))


# The leader, and the others behind in a line: each follows the one ahead, and
# they make room for each other when they stand.
func _team(delta: float) -> void:
	for i in team.size():
		var x0: float = tx[i]
		if i == 0:
			tx[0] = kx
		else:
			var gap: float = tx[i - 1] - tx[i]
			if absf(gap) > apart:
				tx[i] = tx[i - 1] - signf(gap) * apart
			elif absf(kv) < 4.0 and absf(gap) < apart - 1.0:
				tx[i] -= (1.0 if gap >= 0.0 else -1.0) * 26.0 * delta
		team[i].position = Vector2(round(tx[i]), GY)
		team[i].vel = Vector2(kv if i == 0 else clampf((tx[i] - x0) / maxf(delta, 0.001), -SPEED, SPEED), 0)
		team[i].tick(delta)


func _fall(c, delta: float) -> float:
	var g: float = float(c.data.get("glow", 0.0))
	g = maxf(0.0, g - delta * 0.5)
	c.data["glow"] = g
	return g * 0.8


func _folk(delta: float) -> void:
	for c in crowd:
		c.set_glow(_fall(c, delta))
		if c.data.get("choir", false):
			var come: float = ramp(kx, WELL - 420.0, WELL - 150.0)
			if mode != "walk":
				come = 1.0
			var goal := Vector2(lerpf(c.data["from"], c.home.x, come), c.home.y)
			if c.flyer:
				goal += Vector2(sin(clock * 0.5 + c.t0) * 12.0, sin(clock * 0.9 + c.t0) * 7.0)
				c.position = c.position.lerp(goal, 1.0 - exp(-delta * 0.9))
				c.face(WELL - c.position.x)
			else:
				var dx: float = goal.x - c.position.x
				if absf(dx) > 2.0:
					c.position.x += clampf(dx, -c.speed * delta, c.speed * delta)
					c.act("walk", 0.9)
					c.face(dx)
				else:
					c.face(WELL - c.position.x)
					c.speed_scale = 0.0
			continue
		if c.speed <= 0.0:
			continue
		var r: float = c.data["range"]
		var wp: float = c.data.get("goal", c.home.x)
		var rest: float = c.data.get("rest", randf() * 3.0)
		if rest > 0.0:
			c.data["rest"] = rest - delta
			if not c.flyer:
				c.speed_scale = 0.0
			# a look at the stranger going by
			if absf(kx - c.position.x) < 90.0:
				c.face(kx - c.position.x)
				c.data["rest"] = maxf(c.data["rest"], 0.4)
		elif absf(wp - c.position.x) < 2.0:
			c.data["goal"] = c.home.x + randf_range(-r, r)
			c.data["rest"] = randf_range(0.6, 4.0)
		else:
			c.position.x += signf(wp - c.position.x) * c.speed * delta
			c.face(wp - c.position.x)
			c.speed_scale = 1.0
		if c.flyer:
			c.position.y = c.home.y + sin(clock * 0.8 + c.t0) * 9.0
			c.speed_scale = 1.0
	# the egg at the nest
	if hatch < 0.0 and kx > NEST - 84.0:
		hatch = 0.0
		mark("hatch")
	if hatch >= 0.0:
		hatch += delta
		if tick_ == null and hatch > 0.9:
			tick_ = _Creature.make("tick", "jump")
			tick_.light(Color("1a0f22"), Color("4b2936"), Color("ffce99"), Vector2(1, -1))
			tick_.mat.set_shader_parameter("eye", Color("ffe3a0"))
			tick_.position = Vector2(NEST, GY - 24)
			folk.add_child(tick_)
			_Sfx.play("pop", -16.0, 1.6)
			for i in 14:
				air.add(Vector2(NEST, GY - 26), Vector2(randf_range(-40, 40), randf_range(-60, -10)), randf_range(0.4, 1.1), 2.0, Color("f7dce2"), "petal")
		if tick_ != null:
			_little(delta)
			if kx > NEST + 30.0:
				follows += delta


func _little(delta: float) -> void:
	var last: float = tx[-1]
	var want: float = last - 24.0 * ((1.0 if kv >= 0.0 else -1.0) if tx.size() < 2 else signf(tx[-2] - last))
	var dx: float = want - tick_.position.x
	var hop: float = fposmod(clock * 2.3, 1.0)
	var go: float = clampf(dx * 4.5, -150.0, 150.0) if absf(dx) > 8.0 else 0.0
	tick_.position.x += go * delta
	var h: float = sin(hop * PI) * (9.0 if go != 0.0 else 3.0 if fposmod(clock, 4.0) < 1.0 else 0.0)
	tick_.position.y = round(GY - h)
	tick_.face(dx if go != 0.0 else kx - tick_.position.x)
	tick_.act("walk", 1.2 if go != 0.0 else 0.4)


func _bells(delta: float) -> void:
	# the stag's antlers ring them, passing at the bells' height (the keeper
	# walks under them)
	var ax: float = stag.position.x + ANTLER_X * stag.scale.x
	if _bell_x < 0.0:
		_bell_x = ax
	for i in bells.size():
		var b: Dictionary = bells[i]
		if (_bell_x - b["x"]) * (ax - b["x"]) <= 0.0 and ax != _bell_x and clock - b["last"] > 0.5:
			b["last"] = clock
			b["vel"] = signf(ax - _bell_x) * 5.5
			j.music.note("bell%d" % i, 0.0, 0.0)
			mark("bell%d" % i)
			for q in 8:
				air.add(Vector2(b["x"], GY - 60), Vector2(randf_range(-24, 24), randf_range(-34, 4)), randf_range(0.6, 1.6), 1.0, Color("ffe3a0"))
		b["vel"] += (-b["swing"] * 34.0 - b["vel"] * 0.9) * delta
		b["swing"] += b["vel"] * delta
	_bell_x = ax
	bell_node.queue_redraw()


func _air(delta: float) -> void:
	petal_t -= delta
	if petal_t <= 0.0:
		petal_t = randf_range(0.10, 0.28)
		air.add(Vector2(cam + randf_range(-20, V.x + 120), -6), Vector2(randf_range(-22, -6), randf_range(14, 26)), randf_range(9, 15), [1.0, 2.0, 2.0].pick_random(), [Color("c97a9a"), Color("e2929d"), Color("ffcf87")].pick_random(), "petal")
		if randf() < 0.6:
			air.add(Vector2(cam + randf() * V.x, GY - randf_range(10, 130)), Vector2.ZERO, randf_range(3, 7), [1.0, 1.0, 2.0].pick_random(), [Color("ffcf87"), Color("8fe0f0")].pick_random(), "firefly")
	if mode != "walk" and randf() < delta * (4.0 + 26.0 * lift):
		air.add(Vector2(WELL + randf_range(-58, 58), GY - 2), Vector2(randf_range(-4, 4), randf_range(-44, -18)), randf_range(1.5, 4.0), [1.0, 1.0, 2.0].pick_random(), [Color("ffe3a0"), Color("9fe8f4"), Color("ffcf87")].pick_random())
	if flower >= 0.0:
		flower += delta
	air.tick(delta)


func _glyphs(delta: float) -> void:
	var keep: Array = []
	for g: Dictionary in glyphs:
		g["t"] += delta
		if g["t"] > 0.0:
			g["p"] += g["v"] * delta
			g["v"] = g["v"] * (1.0 - delta * 0.5)
		if g["t"] < 2.6:
			keep.append(g)
	glyphs = keep
	fx.queue_redraw()
	beam.material.set_shader_parameter("power", lift * (0.40 + 0.04 * sin(clock * 1.5)))


# The seven bells, each swinging from the beam on its own cord.
class _Bells extends Node2D:
	var s
	var tex: Texture2D

	func _draw() -> void:
		for i in s.bells.size():
			var b: Dictionary = s.bells[i]
			var top := Vector2(b["x"], GY - 148)
			var drop: float = 56.0 + i * 2.0
			var a: float = -b["swing"] * 0.35
			draw_set_transform(top, a)
			draw_rect(Rect2(0, 0, 1, drop + 2), Color("5e3038"))
			draw_texture_rect_region(tex, Rect2(-24, drop, 48, 72), Rect2(i * 48, 0, 48, 72))
		draw_set_transform(Vector2.ZERO)


# Sung runes, the egg's light, the flower in the empty place, the well's beam.
class _Fx extends Node2D:
	static var _R = Runes
	var s

	func _draw() -> void:
		var f: Font = _R.font()
		for g: Dictionary in s.glyphs:
			if g["t"] < 0.0:
				continue
			var a: float = clampf(g["t"] / 0.12, 0.0, 1.0) * clampf((2.6 - g["t"]) / 1.4, 0.0, 1.0)
			var c: Color = g["col"]
			var p: Vector2 = (g["p"] as Vector2).round()
			draw_string(f, p + Vector2(1, 1), _R.runify(g["c"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.02, 0.01, 0.05, a * 0.7))
			draw_string(f, p, _R.runify(g["c"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(c.r, c.g, c.b, a))
		if s.flower >= 0.0:
			# a flower drifts down into the place kept for the keeper
			var u: float = clampf(s.flower / 2.4, 0.0, 1.0)
			var p := Vector2(1700 + 147 + sin(u * 7.0) * 12.0 * (1.0 - u), lerpf(GY - 130, GY - 36, u)).round()
			draw_rect(Rect2(p + Vector2(-2, -1), Vector2(5, 3)), Color("f7dce2"))
			draw_rect(Rect2(p + Vector2(-1, -2), Vector2(3, 5)), Color("f7dce2"))
			draw_rect(Rect2(p + Vector2(0, 0), Vector2(1, 1)), Color("e8914d"))
