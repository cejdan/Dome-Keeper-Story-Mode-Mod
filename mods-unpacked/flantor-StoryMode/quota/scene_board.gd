extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# The boardroom (#482): behind the gilded door at the top of the hauler. The
# board, eleven of them, dead in their chairs since 2214; the window on the
# planet; the company's sun over the empty head chair. The keeper walks in
# (left, right); near the head the sun's rays wake one by one and its eye
# opens: the company, a machine, talking. It shows the growth on the window
# (the line runs off the glass, up the wall and on through the ceiling) and,
# behind it, the fleet of haulers going to the next sites. Then the keeper
# is promoted, sat in the head chair, and sets the next quota on the dial
# (left, right; the use key approves; nobody touching it, the last quota
# stands). The stamp, the company's word on the number, and the coda.
# Online the leader walks and turns the dial; the others follow
# (lead("dial") while it turns, lead("quota") once approved).
# Art: art/tools/quota/board.py (its constants are mirrored here).

const W := 960.0
const GY := 330.0
const WIN := Rect2(170, 40, 440, 190)
const SUN := Vector2(830, 128)
const SUN_R := 58.0
const HEAD_X := 812.0
const SPEED := 55.0
const IDLE_WALK_S := 3.0
const WAKE_X := 560.0                # the core wakes when the keeper is past this
const STOP_X := 740.0                # where they stand to listen
const READOUT := Rect2(628, 84, 136, 92)
const CONSOLE_X := 770.0

var win
var room
var world: Node2D
var fleet: Node2D
var folk: Node2D
var fx: Node2D
var air: Motes
var team: Array = []
var tx: Array = []
var apart: float = 17.0
var kx: float = 60.0
var kv: float = 0.0
var cam: float = 0.0
var mode: String = "enter"           # enter, wake, core, promo, dial, stamp, said, out
var st: float = 0.0
var idle: float = 0.0
var said_hello: bool = false
var rays: float = 0.0                # the sun's rays awake (lights' wave)
var eye: float = 0.0                 # 0 shut .. 1 open
var chart: float = -1.0              # the line drawn so far (0..1, then off through the ceiling)
var ships: float = -1.0              # the fleet, seconds since it showed
var shown0: int = 0
var value: int = 0
var held: float = 0.0
var step_t: float = 0.0
var dial_idle: float = 0.0
var console: float = 0.0             # risen 0..1
var stamp_t: float = -1.0
var idle_set: bool = false
var dead: float = 0.0                # $0: the lights going out
var sit: float = 0.0
var _lead_t: float = 0.0
var _sent: int = -1
var rng := RandomNumberGenerator.new()


func start() -> void:
	j.veil.color = Color("2a1606")
	j.fade(0.0, 1.8)
	j.music.play("board", 0.0, 2.0, 2.0)
	rng.seed = 2214
	value = j.quota
	world = Node2D.new()
	add_child(world)
	win = layer("board_win", false, world)
	win.position = WIN.position
	fleet = _Fleet.new()
	fleet.s = self
	world.add_child(fleet)
	room = layer("board_room", false, world)
	room.lights("wave", 0.0)
	room.lights("blink", 1.0)
	win.lights("wave", 2.0)
	folk = Node2D.new()
	world.add_child(folk)
	team = troupe(folk)
	apart = 17.0 if team.size() <= 4 else 14.0
	for i in team.size():
		tx.append(kx - i * apart)
	fx = _Fx.new()
	fx.s = self
	world.add_child(fx)
	air = motes(world, 500)
	_place(0.0)


func walking() -> bool:
	return mode == "enter" and t > 1.0


func wants_tap() -> bool:
	return mode == "dial" and console >= 1.0


func tap() -> void:
	if wants_tap() and j.leader:
		_approve(value, false)
		j.lead("quota", [value, false])


func follow(what: String, data: Array) -> void:
	match what:
		"dial":
			value = int(data[0])
		"quota":
			if mode == "dial" or mode == "promo":
				_approve(int(data[0]), bool(data[1]) if data.size() > 1 else false)


# Which way the dial still has to turn to reach `goal` (the scenario's).
func dial_goal(goal: int) -> int:
	if not wants_tap():
		return 0
	if absi(goal - value) < Quota.DIAL_STEP:
		return 0
	return 1 if goal > value else -1


func tick(delta: float) -> void:
	_advance(delta, "")
	st += delta
	match mode:
		"enter":
			_walk(delta)
			if not said_hello and t > 1.4:
				said_hello = true
				j.say(Quota.ENTER, _mouth)
			if kx > WAKE_X:
				_to("wake")
				_Sfx.play("charge", -10.0, 0.45)
		"wake":
			_auto(delta, STOP_X)
			rays = minf(1.1, st / 3.2)
			eye = clampf((st - 3.2) / 0.9, 0.0, 1.0)
			if st > 3.2 and st - delta <= 3.2:
				_Sfx.play("open", -8.0, 0.6)
			if st > 4.6:
				_to("core")
				shown0 = j.shown.size()
				j.say(Quota.CORE_A, _mouth)
		"core":
			_auto(delta, STOP_X)
			var line: int = j.shown.size() - shown0 - 1
			if line >= 5 and chart < 0.0:
				chart = 0.0
				_Sfx.play("beam", -16.0, 1.4)
			if line >= 7 and ships < 0.0:
				ships = 0.0
			if not j.speaking() and st > 1.0:
				_to("promo")
				j.say(Quota.PROMOTION, _mouth)
				_confetti()
		"promo":
			sit = minf(1.0, st / 1.2)
			if st > 1.6 and not j.speaking():
				_to("dial")
				j.say(Quota.DIAL_ASK, _mouth)
				j.music.play("dial", 0.0, 1.0, 1.5)
				_Sfx.play("drop", -12.0, 0.5)
		"dial":
			console = minf(1.0, st / 1.4)
			_dial(delta)
		"stamp":
			if st > 1.1 and mode == "stamp":
				_to("said")
				j.say(_said_lines(), _mouth)
		"said":
			if value == 0 and not idle_set:
				dead = minf(1.0, st / 6.0)
				rays = 1.1 - dead * 1.2
				eye = 1.0 - ramp(st, 4.0, 6.5)
			if not j.speaking() and st > 1.5:
				_to("out")
				j.fade(1.0, 2.0)
		"out":
			if st > 2.2:
				over = true
	if chart >= 0.0:
		chart += delta / 4.0
	if ships >= 0.0:
		ships += delta
	room.lights("wave", rays)
	room.lights("dead", dead)
	win.lights("dead", dead)
	_place(delta)
	_team(delta)
	air.tick(delta)
	fx.queue_redraw()
	fleet.queue_redraw()


func _to(m: String) -> void:
	mode = m
	st = 0.0
	mark(m)


func _walk(delta: float) -> void:
	var d: float = j.walk_dir() if t > 0.6 else 0.0
	if d != 0.0:
		idle = 0.0
	else:
		idle += delta
		if idle > IDLE_WALK_S:
			d = 1.0
	j.hint = Quota.WALK_HINT if t > 2.5 and kx < 200.0 else ""
	var x0: float = kx
	if j.leader:
		kv = move_toward(kv, d * SPEED, 200.0 * delta)
		kx = clampf(kx + kv * delta, 50.0, STOP_X)
	elif j.led_x >= 0.0:
		kx = lerpf(kx, j.led_x, 1.0 - exp(-delta * 9.0))
		kv = clampf((kx - x0) / maxf(delta, 0.001), -SPEED, SPEED)


func _auto(delta: float, goal: float) -> void:
	j.hint = ""
	kv = move_toward(kv, SPEED * 0.7 if kx < goal - 1.0 else 0.0, 160.0 * delta)
	kx = minf(goal, kx + kv * delta)


func _dial(delta: float) -> void:
	if console < 1.0:
		return
	j.hint = Quota.DIAL_HINT if dial_idle < 6.0 or held > 0.0 else Quota.DIAL_OK_HINT
	if not j.leader:
		return
	var d: float = j.walk_dir()
	if d != 0.0:
		dial_idle = 0.0
		held += delta
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.11
			var mul: int = 1 if held < 1.0 else (10 if held < 2.5 else 100)
			var v0: int = value
			value = clampi(value + int(d) * Quota.DIAL_STEP * mul, 0, Quota.DIAL_MAX)
			if value != v0:
				_Sfx.play("pop", -22.0, 2.8 if d > 0.0 else 2.2)
	else:
		held = 0.0
		step_t = 0.0
		dial_idle += delta
		if dial_idle > Quota.DIAL_IDLE_S:
			_approve(j.quota, true)
			j.lead("quota", [j.quota, true])
			return
	_lead_t -= delta
	if _lead_t <= 0.0 and value != _sent:
		_lead_t = 0.1
		_sent = value
		j.lead("dial", [value])


func _approve(v: int, idle_: bool) -> void:
	value = v
	idle_set = idle_
	j.quota_set = v
	j.idle_set = idle_
	j.hint = ""
	console = 1.0
	_to("stamp")
	stamp_t = 0.0
	_Sfx.play("boom", -6.0, 1.3)
	_Sfx.play("clang", -10.0, 0.5)


func _said_lines() -> Array:
	if idle_set:
		return Quota.SAID_IDLE
	if value == 0:
		return Quota.SAID_ZERO
	if value >= Quota.HUGE_AT:
		return Quota.SAID_HUGE
	if value > j.quota:
		return Quota.SAID_HIGHER
	if value == j.quota:
		return Quota.SAID_SAME
	return Quota.SAID_LOWER


func _confetti() -> void:
	_Sfx.play("pop", -10.0, 1.0)
	for i in 160:
		air.add(Vector2(cam + rng.randf_range(0, V.x), rng.randf_range(-40, 10)), Vector2(rng.randf_range(-12, 12), rng.randf_range(20, 46)), rng.randf_range(4, 9), [1.0, 2.0, 2.0].pick_random(), [Color("f2b632"), Color("ffd46a"), Color("7fe0ff"), Color("ff7050"), Color("fff2c0")].pick_random(), "petal")


# The camera: with the keeper while they walk in; over the board and the
# window while the company talks of them; at the head for the dial.
func _place(delta: float) -> void:
	var goal: float = clampf(kx - V.x * 0.42, 0.0, W - V.x)
	if mode in ["wake", "promo", "dial", "stamp", "said", "out"]:
		goal = W - V.x
	if mode == "core":
		var line: int = j.shown.size() - shown0 - 1
		goal = W - V.x if line < 3 or line >= 8 else 150.0
	cam = goal if delta <= 0.0 else lerpf(cam, goal, 1.0 - exp(-delta * 1.3))
	world.position = Vector2(-round(cam), 0)


func _team(delta: float) -> void:
	for i in team.size():
		var x0: float = tx[i]
		if i == 0:
			tx[0] = kx
		else:
			var gap: float = tx[i - 1] - tx[i]
			if absf(gap) > apart:
				tx[i] = tx[i - 1] - signf(gap) * apart
		var at := Vector2(round(tx[i]), GY)
		if i == 0 and sit > 0.0:
			# up into the head chair
			var seat := Vector2(HEAD_X + 2.0, GY - 30.0)
			at = Vector2(tx[0], GY).lerp(seat, soft(sit)) + Vector2(0, -sin(sit * PI) * 14.0)
			team[i].hover = 1.0 - sit
		team[i].position = at.round()
		team[i].vel = Vector2(kv if i == 0 else clampf((tx[i] - x0) / maxf(delta, 0.001), -SPEED, SPEED), 0)
		if i == 0 and sit >= 1.0:
			team[i].vel = Vector2(-1, 0)
		team[i].tick(delta)


func _mouth(who: String) -> Vector2:
	if who == "company":
		return SUN + Vector2(-cam, SUN_R + 34.0)
	return (team[0].position as Vector2) + Vector2(-cam, -34.0) if not team.is_empty() else Vector2(V.x / 2.0, 200)


# --- drawing --------------------------------------------------------------------------------------

static func _oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	if ry < 0.5:
		return
	for y in range(int(-ry), int(ry) + 1):
		var half: float = rx * sqrt(maxf(0.0, 1.0 - pow(y / ry, 2.0)))
		if half >= 0.5:
			ci.draw_rect(Rect2(round(c.x - half), round(c.y + y), round(half * 2.0), 1), col)


# The haulers going out to the next sites, behind the window.
class _Fleet extends Node2D:
	var s

	func _draw() -> void:
		if s.ships < 0.0:
			return
		var r: Rect2 = s.WIN
		for i in 22:
			var depth: float = 0.35 + fposmod(i * 0.618, 1.0) * 0.65
			var speed: float = 6.0 + depth * 14.0
			var x: float = r.position.x - 30.0 + fposmod(i * 97.0 + s.ships * speed, r.size.x + 60.0)
			var y: float = r.position.y + 20.0 + fposmod(i * 37.0, r.size.y * 0.7)
			var a: float = clampf(s.ships / 2.0 - i * 0.12, 0.0, 1.0) * (1.0 - s.dead)
			if a <= 0.0:
				continue
			var w: float = round(8.0 + depth * 16.0)
			var h: float = maxf(2.0, round(w / 5.0))
			draw_rect(Rect2(round(x) - 1.0, round(y) - 1.0, w + 2.0, h + 2.0), Color(0.3, 0.35, 0.45, 0.5 * a))
			draw_rect(Rect2(round(x), round(y), w, h), Color(0.08, 0.09, 0.13, a))
			# its windows, lit
			for k in range(1, int(w) - 1, 3):
				draw_rect(Rect2(round(x) + k, round(y) + 1.0, 1, 1), Color(1.0, 0.83, 0.42, a * (0.9 if (k + i) % 2 == 0 else 0.5)))
			draw_rect(Rect2(round(x + w * 0.5), round(y + h), 2, 1), Color(0.5, 0.9, 1.0, a))
			if fposmod(s.clock + i * 0.3, 1.4) < 0.25:
				draw_rect(Rect2(round(x), round(y), 1, 1), Color(1.0, 0.3, 0.2, a))
			# the beam, now and then, down to some site
			if i % 7 == 0 and fposmod(s.ships * 0.3 + i, 3.0) < 1.0:
				draw_rect(Rect2(round(x + w * 0.5), round(y + h), 2, r.end.y - y - h), Color(0.5, 0.9, 1.0, 0.22 * a))


class _Fx extends Node2D:
	var s

	func _draw() -> void:
		_eye()
		_chart()
		_console()

	func _eye() -> void:
		var o: float = s.eye
		if o <= 0.0:
			return
		var c: Vector2 = s.SUN
		var look: float = clampf((s.team[0].position.x - c.x) / 40.0, -1.0, 1.0) if not s.team.is_empty() else 0.0
		s._oval(self, c, 20.0, 18.0 * o, Color(0.05, 0.12, 0.16))
		s._oval(self, c + Vector2(look * 4.0, 0), 13.0, 13.0 * o, Color("1d4a63"))
		s._oval(self, c + Vector2(look * 4.0, 0), 10.0, 10.0 * o, Color("3f84a0"))
		s._oval(self, c + Vector2(look * 5.0, 0), 6.0, 6.0 * o, Color("7fe0ff"))
		draw_rect(Rect2(round(c.x + look * 6.0 - 1.0), round(c.y - 9.0 * o), 2, round(18.0 * o)), Color("05070c"))
		if o > 0.6:
			draw_rect(Rect2(round(c.x + look * 5.0 + 3.0), round(c.y - 4.0), 2, 2), Color(1, 1, 1, 0.85))

	# The growth: up the window and on, off the glass, up the wall and away.
	func _chart() -> void:
		if s.chart < 0.0:
			return
		var r: Rect2 = s.WIN
		var a: float = clampf(s.chart * 3.0, 0.0, 1.0) * (1.0 - s.dead)
		var col := Color(1.0, 0.72, 0.25, a)
		for gy in range(int(r.position.y) + 20, int(r.end.y), 30):
			draw_rect(Rect2(r.position.x + 10.0, gy, r.size.x - 20.0, 1), Color(1.0, 0.72, 0.25, 0.12 * a))
		draw_rect(Rect2(r.position.x + 12.0, r.position.y + 10.0, 1, r.size.y - 20.0), Color(1.0, 0.72, 0.25, 0.4 * a))
		draw_rect(Rect2(r.position.x + 12.0, r.end.y - 12.0, r.size.x - 24.0, 1), Color(1.0, 0.72, 0.25, 0.4 * a))
		s.pixel_text(self, "GROWTH", r.position + Vector2(18, 14), col)
		s.pixel_text(self, "2214", Vector2(r.position.x + 14.0, r.end.y - 8.0), Color(col, 0.7 * a))
		s.pixel_text(self, "2526", Vector2(r.end.x - 30.0, r.end.y - 8.0), Color(col, 0.7 * a))
		var u_end: float = minf(s.chart, 2.0)
		var prev := Vector2.ZERO
		var n: int = 160
		for i in n + 1:
			var u: float = float(i) / n * 2.0
			if u > u_end:
				break
			var p: Vector2
			if u <= 1.0:
				p = Vector2(lerpf(r.position.x + 14.0, r.end.x - 16.0, u), r.end.y - 14.0 - (exp(u * 4.2) - 1.0) / (exp(4.2) - 1.0) * (r.size.y - 20.0))
			else:
				# off the glass: up the wall and through the ceiling
				var k: float = u - 1.0
				p = Vector2(r.end.x - 16.0 + k * 20.0, r.position.y + 6.0 - k * 200.0)
			if i > 0:
				draw_line(prev, p, col, 2.0)
				draw_line(prev, p, Color(1.0, 0.85, 0.5, 0.15 * a), 5.0)
			prev = p
		if u_end < 2.0 and prev != Vector2.ZERO:
			draw_rect(Rect2(prev - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.95, 0.75, a))

	func _console() -> void:
		if s.console <= 0.0:
			return
		var up: float = s.soft(s.console)
		# the pedestal, up out of the floor in front of the chair
		var h: float = 34.0 * up
		var x: float = s.CONSOLE_X
		draw_rect(Rect2(x - 9, s.GY - h, 18, h), Color("2e1410"))
		draw_rect(Rect2(x - 9, s.GY - h, 18, 2), Color("d9951f"))
		var knob := Vector2(x, s.GY - h + 9.0)
		draw_circle(knob, 6.0, Color("a8721c"))
		draw_circle(knob, 4.0, Color("6b4512"))
		var ang: float = -PI * 0.75 + PI * 1.5 * clampf(log(1.0 + float(s.value) / 5000.0) / log(1.0 + float(s.Quota.DIAL_MAX) / 5000.0), 0.0, 1.0)
		draw_line(knob, knob + Vector2(cos(ang - PI / 2.0), sin(ang - PI / 2.0)) * 5.0, Color("fff2c0"), 1.0)
		# the readout on the wall
		var r: Rect2 = s.READOUT
		var a: float = up * (1.0 - s.dead * 0.8)
		draw_rect(r.grow(2), Color(0.03, 0.02, 0.02, 0.9 * a))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1.0, 0.7, 0.25, a))
		draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color(1.0, 0.7, 0.25, a))
		var amber := Color(1.0, 0.72, 0.25, a)
		var t1: String = s.Quota.DIAL_TITLE
		s.pixel_text(self, t1, Vector2(r.get_center().x - s.text_w(t1) / 2.0, r.position.y + 8.0), amber)
		var v: String = s.Quota.money(s.value)
		var k: int = 2 if s.text_w(v, 2) <= r.size.x - 8 else 1
		var bright := Color(1.0, 0.95, 0.78, a)
		s.pixel_text(self, v, Vector2(r.get_center().x - s.text_w(v, k) / 2.0, r.position.y + 30.0), bright, k)
		if s.mode == "dial" and fposmod(s.clock, 0.8) < 0.5:
			s.pixel_text(self, "<", Vector2(r.position.x + 5.0, r.position.y + 32.0), amber, 2)
			s.pixel_text(self, ">", Vector2(r.end.x - 11.0, r.position.y + 32.0), amber, 2)
		var last: String = s.j.fill(s.Quota.DIAL_LAST)
		s.pixel_text(self, last, Vector2(r.get_center().x - s.text_w(last) / 2.0, r.position.y + 58.0), Color(amber, 0.6 * a))
		# the stamp, slammed on
		if s.stamp_t >= 0.0 or s.mode in ["stamp", "said", "out"]:
			var st_: float = s.st if s.mode == "stamp" else 9.0
			var k2: float = 1.0 + 1.5 * (1.0 - clampf(st_ / 0.14, 0.0, 1.0))
			var word: String = "APPROVED"
			var sw: float = s.text_w(word, 2) * k2 / 2.0 * 2.0
			var c: Vector2 = Vector2(r.get_center().x, r.position.y + 76.0)
			var red := Color(0.95, 0.2, 0.15, minf(1.0, st_ / 0.1))
			var box := Rect2(c - Vector2(sw / 2.0 + 4.0, 9.0 * k2 / 1.0), Vector2(sw + 8.0, 18.0 * k2))
			draw_rect(box, red, false, 2.0)
			s.pixel_text(self, word, c - Vector2(s.text_w(word, 2) / 2.0, 5.0), red, 2)
