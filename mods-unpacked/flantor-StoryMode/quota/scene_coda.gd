extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# The coda (#482), by the quota the keeper set in the boardroom.
#
# Any quota (the manager): back in the hold, pod 4,417 opens and the next
# keeper steps out into the cold; the company gives them their assignment
# (Quota.NEXT_MEMO, with the quota just set). Then their drop: down through
# the night to the same site, the keeper's own dome dark beside the new
# one. Quota.MANAGER_CARD.
#
# $0 (the company closes): the hold's lights die, then the pods open, near
# ones first, and the sleepers step down round the keeper; the camera rises
# over a hall of opening doors. Quota.CLOSED_CARD.
# Art: the hold's (hold.py) and the ascent's sky (ascent.py).

const Hold = preload("res://mods-unpacked/flantor-StoryMode/quota/scene_hold.gd")
const KINDS: Array = ["keeper1", "keeper2", "keeper3", "keeper4"]
const RACK0 := 880.0
const RACK_STEP := 158.0
const RACK_COLS := 4
const TIER := 64.0

var closed: bool = false
var part: String = "hall"            # hall, drop, card
var pt: float = 0.0
var far
var mid
var main
var front
var sky
var world: Node2D
var folk: Node2D
var fx: Node2D
var air: Motes
var team: Array = []
var sleepers: Array = []             # {"p", "x", "at", "out"}
var newbie = null
var cam: float = 0.0
var cy: float = Hold.LOW
var dead: float = 0.0
var opened: int = 0
var said: bool = false
var drop_y: float = 0.0
var landed: float = -1.0
var rng := RandomNumberGenerator.new()


func start() -> void:
	closed = j.quota_set == 0 and not j.idle_set
	rng.seed = 4417
	j.veil.color = Color.BLACK
	j.fade(0.0, 1.6)
	j.music.play("closed" if closed else "coda", 0.0, 2.0, 2.0)
	far = layer("hold_far")
	mid = layer("hold_mid")
	world = Node2D.new()
	add_child(world)
	main = layer("hold_main", false, world)
	for l in [main, mid]:
		l.lights("wave", 2.0)
		l.lights("blink", 1.0)
	far.lights("wave", 1.3)
	main.lights("hot", 0.2)
	folk = Node2D.new()
	world.add_child(folk)
	fx = _Fx.new()
	fx.s = self
	world.add_child(fx)
	air = motes(world, 900)
	front = layer("hold_front", true)
	if closed:
		team = troupe(folk)
		var x0: float = Hold.MY_POD + 40.0
		for i in team.size():
			team[i].position = Vector2(round(x0 - i * 15.0), Hold.GY)
			team[i].hover = 0.0
		cam = x0 - V.x * 0.5
		_sleepers()
	else:
		# Keeper 4,417: a fresh print of player one's own keeper, the same
		# template (the reclamation deck's printers)
		newbie = _Puppet.of(j.cast[0] if not j.cast.is_empty() else _Puppet.spec_named("keeper1"))
		newbie.visible = false
		folk.add_child(newbie)
		cam = Hold.NEXT_POD - V.x * 0.5
	_place(0.0)


func tick(delta: float) -> void:
	_advance(delta, "")
	pt += delta
	if closed:
		_closed(delta)
	else:
		_manager(delta)
	air.tick(delta)
	fx.queue_redraw()
	if part == "hall":
		_place(delta)


func _to(p: String) -> void:
	part = p
	pt = 0.0
	mark(p)


# --- the manager's coda ---------------------------------------------------------------------

func _manager(delta: float) -> void:
	match part:
		"hall":
			var px: float = Hold.NEXT_POD - 1.0
			if pt > 2.0 and not newbie.visible:
				newbie.visible = true
				mark("thawed")
				_Sfx.play("seal_settle", -10.0, 1.2)
				for i in 40:
					air.add(Vector2(px + rng.randf_range(-10, 10), Hold.GY - rng.randf_range(4, 50)), Vector2(rng.randf_range(-30, 30), rng.randf_range(-10, 6)), rng.randf_range(1.5, 3.5), 2.0, Color(0.75, 0.92, 1.0, 0.5), "firefly")
			if newbie.visible:
				var k: float = clampf((pt - 2.0) / 0.8, 0.0, 1.0)
				var x: float = px + 10.0 * k
				if said and not j.speaking():
					x = px + 10.0 + (pt - 9.0) * 40.0
					newbie.vel = Vector2(40, 0)
				else:
					newbie.vel = Vector2(1 if k < 1.0 else 0, 0)
				newbie.position = Vector2(round(x), round(Hold.GY - 6.0 * (1.0 - k) - sin(k * PI) * 6.0))
				newbie.hover = 1.0 - k
				newbie.tick(delta)
			if pt > 3.8 and not said:
				said = true
				j.say(Quota.NEXT_MEMO, _mouth)
			if said and not j.speaking() and pt > 9.0 and j.veil.color.a < 0.5:
				j.fade(1.0, 1.4)
			if said and not j.speaking() and pt > 11.0:
				_drop_start()
		"drop":
			# down through the night to the site; the new dome lands beside the old
			var u: float = clampf(pt / 7.5, 0.0, 1.0)
			sky.position.y = round(lerpf(0.0, -1040.0, soft(u)))
			drop_y = lerpf(-30.0, 1328.0 - 1040.0, pow(u, 0.8))
			if u >= 1.0 and landed < 0.0:
				landed = 0.0
				mark("landed")
				_Sfx.play("ship_land", -6.0, 0.8)
				sky.lights("dead", 1.0)
				for i in 50:
					air.add(Vector2(_new_dome().x + rng.randf_range(-16, 16), _new_dome().y), Vector2(rng.randf_range(-40, 40), -rng.randf_range(5, 30)), rng.randf_range(0.8, 2.0), 1.0, Color("6a3a70"))
			if landed >= 0.0:
				landed += delta
				if landed > 1.6 and j.hud.title == "":
					j.hud.title = Quota.MANAGER_CARD
					j.hud.title_t = 0.0
				# the picture stays behind the end screen
				if landed > 6.6:
					j.hud.title = ""
					over = true


func _drop_start() -> void:
	_to("drop")
	for l in [far, mid, main, front]:
		l.visible = false
	world.visible = true
	folk.visible = false
	sky = layer("asc_sky")
	move_child(sky, 0)
	sky.lights("wave", 2.0)
	sky.position = Vector2((V.x - 640.0) / 2.0, 0)
	world.position = Vector2.ZERO
	j.fade(0.0, 0.8)
	_Sfx.play("ship_liftoff", -14.0, 0.7)


# Where the new dome comes down, in the view: just right of the old one.
func _new_dome() -> Vector2:
	return Vector2(sky.position.x + 360.0, sky.position.y + 1400.0 - 72.0)


# --- the company closes -------------------------------------------------------------------

func _sleepers() -> void:
	# the bottom tier's pods on the view, nearest the keeper first
	var xs: Array = []
	var rx: float = RACK0
	while rx + RACK_COLS * 32 <= 1960.0:
		for c in RACK_COLS:
			var px: float = rx + c * 32 + 4.0
			if px != Hold.MY_POD and absf(px - (Hold.MY_POD + 40.0)) < 380.0:
				xs.append(px - 1.0)
		rx += RACK_STEP
	var mid_x: float = Hold.MY_POD + 40.0
	xs.sort_custom(func(a, b): return absf(a - mid_x) < absf(b - mid_x))
	for x in xs:
		var p = _Puppet.of(_Puppet.spec_named(KINDS[rng.randi() % KINDS.size()]))
		p.visible = false
		p.position = Vector2(x, Hold.GY - 6.0)
		folk.add_child(p)
		folk.move_child(p, 0)
		sleepers.append({"p": p, "x": x, "at": -1.0, "to": x + rng.randf_range(-14, 14) + (mid_x - x) * rng.randf_range(0.15, 0.4)})


func _closed(delta: float) -> void:
	match part:
		"hall":
			# the lights die along their wake; red blinks on
			if pt > 1.5:
				dead = minf(0.88, (pt - 1.5) / 3.0)
				if pt - delta <= 1.5:
					_Sfx.play("eerie", -12.0, 0.6)
			for l in [main, mid, far]:
				l.lights("dead", dead)
			if pt > 5.0 and not said:
				said = true
				j.say(Quota.CLOSED, _mouth)
			# the pods open, nearest first
			var due: int = int(maxf(0.0, pt - 5.5) / 0.32)
			while opened < mini(due, sleepers.size()):
				var s: Dictionary = sleepers[opened]
				s["at"] = 0.0
				s["p"].visible = true
				if opened < 10 or opened % 3 == 0:
					_Sfx.play("seal_settle", -16.0 + randf() * 4.0, 1.0 + randf() * 0.4)
				for i in 16:
					air.add(Vector2(s["x"] + rng.randf_range(-9, 9), Hold.GY - rng.randf_range(4, 50)), Vector2(rng.randf_range(-24, 24), rng.randf_range(-12, 4)), rng.randf_range(1.5, 3.2), 2.0, Color(0.7, 0.9, 1.0, 0.45), "firefly")
				opened += 1
			for s: Dictionary in sleepers:
				if s["at"] < 0.0:
					continue
				s["at"] += delta
				var k: float = clampf(s["at"] / 0.7, 0.0, 1.0)
				var p = s["p"]
				var x: float = lerpf(s["x"], s["to"], clampf((s["at"] - 1.2) / 3.0, 0.0, 1.0))
				p.position = Vector2(round(x), round(Hold.GY - 6.0 * (1.0 - k) - sin(k * PI) * 5.0))
				p.hover = 0.0 if k >= 1.0 else 1.0
				p.vel = Vector2(signf(s["to"] - s["x"]) * (20.0 if s["at"] > 1.2 and s["at"] < 4.2 else 0.5), 0)
				p.tick(delta)
			for p in team:
				p.vel = Vector2(signf(sin(pt * 0.3)) * 0.5, 0)
				p.tick(delta)
			# the hall above: doors opening everywhere, little cold breaths
			if pt > 8.0 and rng.randf() < delta * 40.0:
				air.add(Vector2(cam + rng.randf_range(0, V.x), Hold.GY - rng.randf_range(70, 520)), Vector2(rng.randf_range(-6, 6), rng.randf_range(-8, -2)), rng.randf_range(0.8, 2.0), 1.0, Color(0.6, 0.9, 1.0, 0.8))
			if pt > 14.0:
				cy = lerpf(Hold.LOW, 0.0, soft(clampf((pt - 14.0) / 8.0, 0.0, 1.0)))
			if pt > 20.0 and j.hud.title == "":
				j.hud.title = Quota.CLOSED_CARD
				j.hud.title_t = 0.0
			if pt > 25.6:
				j.hud.title = ""
				over = true


func _place(_delta: float) -> void:
	world.position = Vector2(-round(cam), -round(cy))
	far.position = Vector2(-round(cam * 0.15), -round(cy * 0.3 + 196.0))
	mid.position = Vector2(-round(cam * 0.45), -round(cy * 0.6 + 112.0))
	front.scroll_to(cam * 1.4)
	front.position.y = round(-280.0 + (Hold.LOW - cy) * 1.25)


func _mouth(who: String) -> Vector2:
	if who == "company":
		return Vector2(V.x / 2.0, 64.0)
	if not team.is_empty():
		return (team[0].position as Vector2) - Vector2(round(cam), round(cy)) + Vector2(0, -34)
	return Vector2(V.x / 2.0, 200.0)


class _Fx extends Node2D:
	var s

	func _draw() -> void:
		if s.part == "drop":
			_drop()
			return
		if not s.closed:
			# the pod: open now, its label
			var lines: Array = [s.Quota.POD_NEXT[0], s.Quota.POD_NEXT[1], "DEPLOYED"]
			s.panel(self, lines, Vector2(s.Hold.NEXT_POD + 29.0, s.Hold.GY - s.Hold.POD_H - 18.0), Color("7fe0ff"), 1, Color("0a0f18"), 0.9)
		else:
			# the emergency light: a slow red pulse over everything once dark
			var a: float = s.dead * (0.06 + 0.05 * sin(s.clock * 2.2))
			draw_rect(Rect2(s.cam, s.cy, s.V.x, s.V.y + 600.0), Color(1.0, 0.1, 0.08, a))
			# each opened pod's door, swung out, the cold light in it
			for d: Dictionary in s.sleepers:
				if d["at"] < 0.0:
					continue
				var x: float = d["x"]
				var o: float = clampf(d["at"] / 0.3, 0.0, 1.0)
				draw_rect(Rect2(round(x - 10.0), s.Hold.GY - 52.0, 20, 46), Color(0.5, 0.85, 1.0, 0.16 * (1.0 - clampf(d["at"] / 8.0, 0.0, 0.7))))
				draw_rect(Rect2(round(x + 10.0), s.Hold.GY - 52.0, round(3.0 * o), 46), Color("283746"))

	func _drop() -> void:
		var c: Vector2 = s._new_dome()
		if s.landed < 0.0:
			# the new keeper's dome, falling in its trail of fire
			var y: float = s.drop_y if s.drop_y < c.y else c.y
			var p := Vector2(c.x, y)
			for k in 14:
				draw_rect(Rect2(round(p.x - 3.0 + sin(k + s.clock * 30.0) * 1.0), round(p.y - 14.0 - k * 5.0), 6, 5), Color(1.0, 0.6 - k * 0.03, 0.2, 0.6 - k * 0.04))
			s.draw_dome(self, p, Color("3f84a0"))
		else:
			s.draw_dome(self, c, Color("7fe0ff"))
			var g: float = 0.25 + 0.1 * sin(s.clock * 1.5)
			draw_circle(c + Vector2(0, -6), 18.0, Color(0.5, 0.9, 1.0, g * 0.25))


# A small dome in the sky picture's scale.
func draw_dome(ci: CanvasItem, at: Vector2, glass: Color) -> void:
	for y in range(-11, 1):
		var half: float = 15.0 * sqrt(maxf(0.0, 1.0 - pow(y / 11.0, 2.0)))
		ci.draw_rect(Rect2(round(at.x - half), round(at.y + y - 1.0), round(half * 2.0), 1), Color("050309") if y == -11 else glass.darkened(0.1 * (y + 11) / 11.0))
	ci.draw_rect(Rect2(round(at.x - 15.0), round(at.y - 1.0), 31, 2), Color("343c48"))
