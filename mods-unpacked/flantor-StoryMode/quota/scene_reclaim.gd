extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# The reclamation deck (#482), between the hold and the boardroom: a catwalk
# over the works. The leading player walks, every other player's keeper
# behind. Overhead the hook line brings the dead keepers back from their
# sites, hung by the feet; over the vat each hook lets go and the body drops
# in. A pipe runs from the vat to five printers, where the next keepers are
# printed from the bottom up, each a copy of a player's own keeper (every
# player's in turn), the screen counting the copies. Then the lift up to the
# boardroom. Lines: Quota.RECLAIM_PLACES. Art: art/tools/quota/reclaim.py
# (its constants are mirrored here).
# Online the other games take the walk from the leader's (quota_director).

const W := 1800.0
const GY := 332.0
const RAIL_Y := 28.0
const RAIL_END := 1000.0
const DROP_X := 640.0                 # where a hook lets go, over the vat
const VAT := Vector2(470, 810)
const RIM_Y := 172.0
const SLURRY := Rect2(488, 186, 304, 138)   # the window into the vat
const SURF_Y := 214.0                 # the slurry's top
const PIPE_Y := 140.0
const BAYS_X := 1030.0
const BAY_W := 60.0
const BAY_STEP := 84.0
const BAY_TOP := 156.0
const BAY_BOT := 320.0
const BAY_N := 5
const BAY_IN := Color("0c1519")
const MON := Rect2(1140, 50, 240, 70)
const LIFT := Vector2(1650, 1740)
const HOOK_V := 26.0                  # the line's speed, px/s
const HOOK_GAP := 58.0
const CHAIN := 34.0
const DEAD_SCALE := 1.8
const PRINT_S := 14.0                 # one bay's cycle: empty, printing (1-7), standing (7-12), out (12-14)
const OUT_AT := 12.0
const PRINT_SCALE := 3.0
const SPEED := 64.0
const IDLE_WALK_S := 12.0

const KINDS: Array = ["keeper1", "keeper2", "keeper3", "keeper4"]
const DEAD_TINT := Color(0.78, 0.66, 0.7)
const FRESH_TINT := Color(1.0, 0.8, 0.76)
const SLIME := Color("7e464c")
const SLIME_DARK := Color("47252e")
const SLIME_HI := Color("b97c78")

var far
var main
var front
var world: Node2D
var back: Node2D
var dead: CanvasGroup
var fresh: CanvasGroup
var folk: Node2D
var fx: Node2D
var air: Motes
var team: Array = []
var tx: Array = []
var apart: float = 16.0
var kx: float = 40.0
var kv: float = 0.0
var cam: float = 0.0
var mode: String = "walk"             # walk, lift, done
var place: int = 0
var said: Dictionary = {}
var until: Dictionary = {}
var idle: float = 0.0
var walked: float = 0.0
var hooks: Array = []                 # {"x", "p" (puppet or null), "st": hang|fall|sink, "y", "vy", "sw"}
var bays: Array = []                  # {"p": puppet, "spec_i", "done"}
var copies: int = 0
var mirrored: bool = false           # a printed copy seen walking with the keeper
var lift_t: float = -1.0
var lift_y: float = 0.0
var focus_x: float = -1.0
var rng := RandomNumberGenerator.new()
var _bub_t: float = 0.0


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 1.4)
	j.music.play("reclaim", 0.0, 2.0, 2.0)
	rng.seed = 4388
	copies = Quota.PRINT_FIRST
	far = layer("recl_far")
	far.lights("wave", 2.0)
	world = Node2D.new()
	add_child(world)
	back = _Back.new()
	back.s = self
	world.add_child(back)
	dead = CanvasGroup.new()
	dead.self_modulate = DEAD_TINT
	world.add_child(dead)
	main = layer("recl_main", false, world)
	main.lights("wave", 2.0)
	main.lights("blink", 1.0)
	fresh = CanvasGroup.new()
	fresh.self_modulate = FRESH_TINT
	world.add_child(fresh)
	fx = _Fx.new()
	fx.s = self
	world.add_child(fx)
	folk = Node2D.new()
	world.add_child(folk)
	team = troupe(folk)
	apart = 16.0 if team.size() <= 4 else 12.0
	for i in team.size():
		tx.append(kx - i * apart)
		team[i].hover = 0.0
	air = motes(world, 700)
	front = layer("hold_front", true)
	# the line comes in full
	var x: float = DROP_X - 8.0
	while x > -HOOK_GAP:
		_hook(x)
		x -= HOOK_GAP
	for i in BAY_N:
		bays.append({"p": null, "n": 0, "done": false})
	_place(0.0)


func walking() -> bool:
	return mode == "walk" and t > 1.0


func tick(delta: float) -> void:
	_advance(delta, "")
	match mode:
		"walk":
			_walk(delta)
		"lift":
			_lift(delta)
	_hooks(delta)
	_print(delta)
	_place(delta)
	air.tick(delta)
	fx.queue_redraw()
	back.queue_redraw()


# --- the walk -------------------------------------------------------------------------------

func _limit() -> float:
	var lim: float = LIFT.x + 40.0
	for p: Dictionary in Quota.RECLAIM_PLACES:
		if said.has(p["id"]) and not said[p["id"]]:
			lim = minf(lim, until[p["id"]])
	return lim


func _walk(delta: float) -> void:
	var d: float = j.walk_dir() if t > 0.6 else 0.0
	if d != 0.0:
		idle = 0.0
	else:
		idle += delta
		if idle > IDLE_WALK_S:
			d = 1.0
	j.hint = Quota.WALK_HINT if walked < 40.0 and t > 2.5 else ""
	var x0: float = kx
	if j.leader:
		kv = move_toward(kv, d * SPEED, 240.0 * delta)
		kx = clampf(kx + kv * delta, 20.0, _limit())
	elif j.led_x >= 0.0:
		kx = lerpf(kx, j.led_x, 1.0 - exp(-delta * 9.0))
		kv = lerpf(kv, clampf((kx - x0) / maxf(delta, 0.001), -SPEED, SPEED), 1.0 - exp(-delta * 10.0))
	walked += absf(kx - x0)
	if kx == x0:
		kv = 0.0
	while place < Quota.RECLAIM_PLACES.size() and kx > float(Quota.RECLAIM_PLACES[place]["x"]) - 60.0:
		var p: Dictionary = Quota.RECLAIM_PLACES[place]
		said[p["id"]] = false
		until[p["id"]] = maxf(float(p["x"]), kx) + 60.0
		focus_x = float(p["x"])
		mark(p["id"])
		if p["id"] == "print":
			_Sfx.play("eerie", -8.0, 0.8)
		j.say(p["lines"], _mouth)
		place += 1
	if not j.speaking():
		for id: String in said:
			if not said[id]:
				said[id] = true
				focus_x = -1.0
				mark(id + "_done")
	if said.get("print", false) and kx > LIFT.x + 4.0 and j.leader:
		_go_up()


func _go_up() -> void:
	if mode != "walk":
		return
	mode = "lift"
	lift_t = 0.0
	j.hint = ""
	mark("lift")
	_Sfx.play("ship_door_close", -10.0, 0.8)
	j.lead("lift")


func follow(what: String, _data: Array) -> void:
	if what == "lift":
		_go_up()


func _mouth(who: String) -> Vector2:
	if who == "company":
		return Vector2(V.x / 2.0, 52.0)
	return Vector2(kx - cam, GY - 34.0 - lift_y)


# Into the cage, the gate, up; the picture goes dark as it rises.
func _lift(delta: float) -> void:
	lift_t += delta
	kv = 0.0
	kx = move_toward(kx, (LIFT.x + LIFT.y) / 2.0 + apart * (team.size() - 1) * 0.5, 40.0 * delta)
	if lift_t > 1.2:
		lift_y = 70.0 * soft((lift_t - 1.2) / 3.4) * ((lift_t - 1.2) / 3.4) * 1.6
		if int((lift_t - 1.2) * 3.0) != int((lift_t - 1.2 - delta) * 3.0):
			_Sfx.play("clang", -24.0, 0.6)
	if lift_t > 2.6 and j.veil.color.a < 0.5:
		j.fade(1.0, 1.8, Color("2a1606"))
	if lift_t > 4.6 and mode == "lift":
		mode = "done"
		over = true


# --- the hook line ---------------------------------------------------------------------------

func _hook(x: float) -> void:
	var h := {"x": x, "p": null, "st": "hang", "y": 0.0, "vy": 0.0, "sw": rng.randf() * TAU}
	if x < DROP_X:
		var kind: String = KINDS[rng.randi() % KINDS.size()]
		# now and then one of the players' own kind, in their own colours
		if not j.cast.is_empty() and rng.randf() < 0.3:
			h["p"] = _Puppet.of(j.cast[rng.randi() % j.cast.size()])
		else:
			h["p"] = _Puppet.of(_Puppet.spec_named(kind, rng.randi() % 4))
		h["p"].hover = 0.0
		h["p"].rotation = PI
		h["p"].scale = Vector2(DEAD_SCALE, DEAD_SCALE)
		dead.add_child(h["p"])
	hooks.append(h)


func _hooks(delta: float) -> void:
	for h: Dictionary in hooks:
		h["x"] += HOOK_V * delta
		var p = h["p"]
		if p == null:
			continue
		match h["st"]:
			"hang":
				var sw: float = sin(clock * 1.3 + h["sw"]) * 0.06
				p.rotation = PI + sw
				p.position = Vector2(round(h["x"] - sin(sw) * CHAIN), round(RAIL_Y + 4.0 + CHAIN))
				if h["x"] >= DROP_X:
					h["st"] = "fall"
					h["y"] = p.position.y
					h["vy"] = 0.0
					var near: float = clampf(1.0 - absf(DROP_X - (cam + V.x / 2.0)) / 500.0, 0.0, 1.0)
					_Sfx.play("drop", -30.0 + near * 18.0, 0.7)
			"fall":
				h["vy"] += 330.0 * delta
				h["y"] += h["vy"] * delta
				p.rotation = move_toward(p.rotation, PI + 0.3, delta * 0.6)
				p.position = Vector2(round(DROP_X - 2.0), round(h["y"]))
				if h["y"] + p.tall * DEAD_SCALE > SURF_Y:
					h["st"] = "sink"
					h["vy"] = 10.0
					_splash()
			"sink":
				h["y"] += h["vy"] * delta
				h["vy"] = move_toward(h["vy"], 6.0, delta * 20.0)
				p.position = Vector2(round(DROP_X - 2.0 + sin(clock + h["sw"]) * 2.0), round(h["y"]))
				if h["y"] > SURF_Y + 70.0:
					p.queue_free()
					h["p"] = null
	# the line goes on: a new hook comes in at the left, old ones go off at the right
	var first: float = 99999.0
	for h: Dictionary in hooks:
		first = minf(first, h["x"])
	if first > -HOOK_GAP * 0.5:
		_hook(first - HOOK_GAP)
	for i in range(hooks.size() - 1, -1, -1):
		if hooks[i]["x"] > RAIL_END + 20.0 and hooks[i]["p"] == null:
			hooks.remove_at(i)
	# the slurry breathes
	_bub_t -= delta
	if _bub_t <= 0.0:
		_bub_t = rng.randf_range(0.15, 0.5)
		air.add(Vector2(rng.randf_range(SLURRY.position.x + 8.0, SLURRY.end.x - 8.0), SURF_Y - 1.0), Vector2(rng.randf_range(-3, 3), -rng.randf_range(4, 12)), rng.randf_range(0.3, 0.8), 1.0, SLIME_HI)


func _splash() -> void:
	var near: float = clampf(1.0 - absf(DROP_X - (cam + V.x / 2.0)) / 500.0, 0.0, 1.0)
	_Sfx.play("spit", -26.0 + near * 16.0, 0.55)
	for i in 26:
		var a: float = rng.randf_range(-PI * 0.9, -PI * 0.1)
		var sp: float = rng.randf_range(30, 110)
		air.add(Vector2(DROP_X + rng.randf_range(-6, 6), SURF_Y - 2.0), Vector2(cos(a) * sp * 0.6, sin(a) * sp), rng.randf_range(0.3, 0.55), rng.randf_range(1.0, 2.0), [SLIME, SLIME_HI, SLIME_DARK][rng.randi() % 3])


# --- the printers ---------------------------------------------------------------------------

func _phase(i: int) -> float:
	return fposmod(t + 4.0 + i * 2.3, PRINT_S)


func _print(delta: float) -> void:
	for i in BAY_N:
		var b: Dictionary = bays[i]
		var u: float = _phase(i)
		if u < 1.0:
			if b["p"] != null:
				b["p"].queue_free()
				b["p"] = null
			b["done"] = false
			continue
		if b["p"] == null:
			# every player's keeper in turn; one player: always theirs
			var spec: Dictionary = j.cast[(copies + i) % j.cast.size()] if not j.cast.is_empty() else _Puppet.spec_named("keeper1")
			var p = _Puppet.of(spec)
			p.scale = Vector2(PRINT_SCALE, PRINT_SCALE)
			p.hover = 0.0
			p.position = Vector2(BAYS_X + i * BAY_STEP + BAY_W / 2.0, BAY_BOT)
			fresh.add_child(p)
			b["p"] = p
			b["n"] = copies
			copies += 1
		var p = b["p"]
		p.modulate.a = 1.0 if u < OUT_AT else clampf(1.0 - (u - OUT_AT) / 1.4, 0.0, 1.0)
		p.position.y = BAY_BOT + (0.0 if u < OUT_AT else (u - OUT_AT) * 8.0)
		# printed, it stands and does what the keeper does: walks when they
		# walk, turns when they turn, stops when they stop
		if u >= 7.0 and u < OUT_AT and not team.is_empty():
			p.vel = Vector2(team[0].vel.x, 0.0)
			if absf(p.vel.x) > 6.0 and absf(p.position.x - kx) < 220.0 and not mirrored:
				mirrored = true
				mark("mirror")
		else:
			p.vel = Vector2.ZERO
		p.tick(delta)
		if u >= 7.0 and not b["done"]:
			b["done"] = true
			if absf(p.position.x - (cam + V.x / 2.0)) < 400.0:
				_Sfx.play("seal_settle", -20.0, 1.4)


# How much of bay i is printed, 0..1.
func printed(i: int) -> float:
	var u: float = _phase(i)
	return clampf((u - 1.0) / 6.0, 0.0, 1.0)


# --- the place moving round them --------------------------------------------------------------

func _place(delta: float) -> void:
	var goal: float = clampf(kx - V.x * 0.4 + clampf(kv * 0.35, -20.0, 30.0), 0.0, W - V.x)
	if focus_x >= 0.0:
		goal = clampf(lerpf(focus_x - V.x * 0.5, kx - V.x * 0.4, 0.35), 0.0, W - V.x)
	if mode != "walk":
		goal = clampf((LIFT.x + LIFT.y) / 2.0 - V.x * 0.62, 0.0, W - V.x)
	cam = goal if delta <= 0.0 else lerpf(cam, goal, 1.0 - exp(-delta * 1.8))
	world.position = Vector2(-round(cam), 0)
	far.position = Vector2(-round(cam * 0.4), 0)
	front.scroll_to(cam * 1.4)
	front.position.y = -280.0
	_team(delta)
	main.lights("near_x", kx)
	main.lights("near_gain", 0.25)


func _team(delta: float) -> void:
	for i in team.size():
		var x0: float = tx[i]
		if mode != "walk":
			var goal: float = LIFT.x + 12.0 + (i % 6) * ((LIFT.y - LIFT.x - 24.0) / 5.0)
			tx[i] = move_toward(tx[i], goal, 50.0 * delta)
		elif i == 0:
			tx[0] = kx
		else:
			var gap: float = tx[i - 1] - tx[i]
			if absf(gap) > apart:
				tx[i] = tx[i - 1] - signf(gap) * apart
			elif absf(kv) < 4.0 and absf(gap) < apart - 1.0:
				tx[i] -= (1.0 if gap >= 0.0 else -1.0) * 26.0 * delta
		team[i].position = Vector2(round(tx[i]), round(GY - lift_y))
		team[i].vel = Vector2(kv if i == 0 and mode == "walk" else clampf((tx[i] - x0) / maxf(delta, 0.001), -SPEED, SPEED), 0)
		team[i].tick(delta)


func skipped() -> void:
	pass


# --- drawing --------------------------------------------------------------------------------------

# Behind the picture: inside the vat, the slurry, dark and slow.
class _Back extends Node2D:
	var s

	func _draw() -> void:
		var r: Rect2 = s.SLURRY
		draw_rect(Rect2(r.position, Vector2(r.size.x, s.SURF_Y - r.position.y)), Color("0d080b"))
		draw_rect(Rect2(r.position.x, s.SURF_Y, r.size.x, r.end.y - s.SURF_Y), s.SLIME_DARK.darkened(0.3))
		# clots turning over
		for k in 36:
			var fx_: float = fposmod(k * 37.7 + s.clock * (4.0 + (k % 5)), r.size.x)
			var fy: float = s.SURF_Y + 6.0 + fposmod(k * 19.3 + sin(s.clock * 0.4 + k) * 8.0, r.end.y - s.SURF_Y - 8.0)
			var c: Color = s.SLIME if k % 3 else s.SLIME_HI
			draw_rect(Rect2(round(r.position.x + fx_), round(fy), 2 + k % 3, 1 + k % 2), Color(c.r, c.g, c.b, 0.55))


# In front: the slurry's murk over what sinks, its top, the pipe's flow, the
# printing, the screen, the lift's cage.
class _Fx extends Node2D:
	var s

	func _draw() -> void:
		var r: Rect2 = s.SLURRY
		var top: float = s.SURF_Y
		# the murk: thin at the top, so what goes in is seen going down
		for k in 12:
			var y0: float = top + 2.0 + (r.end.y - top - 2.0) * k / 12.0
			var a: float = 0.42 + 0.5 * k / 11.0
			draw_rect(Rect2(r.position.x, round(y0), r.size.x, ceil((r.end.y - top - 2.0) / 12.0)), Color(s.SLIME_DARK.r, s.SLIME_DARK.g * 0.9, s.SLIME_DARK.b, a))
		# light from above on the top of it
		draw_rect(Rect2(r.position.x, top + 3.0, r.size.x, 6), Color(s.SLIME.r, s.SLIME.g, s.SLIME.b, 0.35))
		for x in range(int(r.position.x), int(r.end.x), 2):
			var wy: float = top + sin(x * 0.07 + s.clock * 1.6) * 1.2 + sin(x * 0.19 - s.clock * 0.9) * 0.6
			draw_rect(Rect2(x, round(wy), 2, 2), s.SLIME_HI)
			draw_rect(Rect2(x, round(wy) + 2.0, 2, 1), s.SLIME)
		# the hooks and their chains
		for h: Dictionary in s.hooks:
			var hx: float = h["x"]
			if hx < -10.0 or hx > s.RAIL_END + 10.0:
				continue
			var sw: float = sin(s.clock * 1.3 + h["sw"]) * 0.06 if h["st"] == "hang" else 0.0
			var tip := Vector2(hx - sin(sw) * s.CHAIN, s.RAIL_Y + 4.0 + s.CHAIN)
			draw_rect(Rect2(round(hx) - 2.0, s.RAIL_Y - 2.0, 5, 5), Color("262d39"))
			for k in int(s.CHAIN / 3.0):
				var c: Vector2 = Vector2(hx, s.RAIL_Y + 3.0).lerp(tip, k / (s.CHAIN / 3.0))
				draw_rect(Rect2(round(c.x), round(c.y), 1, 2), Color("46505e"))
			var open_: bool = h["st"] != "hang" or h["p"] == null
			draw_rect(Rect2(round(tip.x) - 2.0, round(tip.y) - 1.0, 5, 2), Color("8a96a3"))
			draw_rect(Rect2(round(tip.x) + (2.0 if open_ else 1.0), round(tip.y), 1, 3), Color("8a96a3"))
		# the pipe's flow, pulsing toward the printers
		var px0: float = s.VAT.y + 10.0
		var px1: float = s.BAYS_X + (s.BAY_N - 1) * s.BAY_STEP + s.BAY_W / 2.0
		for x in range(int(px0), int(px1), 60):
			for k in 5:
				var bx: float = x + fposmod(s.clock * 30.0 + k * 9.0 + x * 0.3, 40.0)
				draw_rect(Rect2(round(bx), s.PIPE_Y - 2.0, 3, 4), Color(s.SLIME_HI.r, s.SLIME_HI.g, s.SLIME_HI.b, 0.8))
		# the printers: the unprinted part hidden, the print head, its light
		for i in s.BAY_N:
			var x: float = s.BAYS_X + i * s.BAY_STEP
			var p: float = s.printed(i)
			var u: float = s._phase(i)
			var body_h: float = 20.0 * s.PRINT_SCALE + 4.0
			var line_y: float = s.BAY_BOT - body_h * p
			if u >= 1.0 and u < 7.0:
				draw_rect(Rect2(x, s.BAY_TOP + 3.0, s.BAY_W, line_y - s.BAY_TOP - 3.0), s.BAY_IN)
				draw_rect(Rect2(x, round(line_y) - 1.0, s.BAY_W, 2), Color(0.5, 0.95, 1.0, 0.9))
				draw_rect(Rect2(x + 2.0, round(line_y) - 4.0, s.BAY_W - 4.0, 2), Color(0.5, 0.95, 1.0, 0.25))
				var hx: float = x + s.BAY_W / 2.0 + sin(s.clock * 11.0 + i) * (s.BAY_W * 0.32)
				draw_rect(Rect2(round(hx) - 3.0, round(line_y) - 3.0, 7, 3), Color("a9b3bd"))
				draw_rect(Rect2(round(hx) - 1.0, round(line_y), 2, 2), Color("fff6d8"))
				# the feed down from the pipe
				draw_rect(Rect2(x + s.BAY_W / 2.0 - 1.0, s.BAY_TOP + 3.0, 2, line_y - s.BAY_TOP - 6.0), Color(s.SLIME_HI.r, s.SLIME_HI.g, s.SLIME_HI.b, 0.5))
			elif u < 1.0:
				draw_rect(Rect2(x, s.BAY_TOP + 3.0, s.BAY_W, s.BAY_BOT - s.BAY_TOP - 3.0), s.BAY_IN)
			# its lamp: amber printing, green done
			var lamp: Color = Color("ffb040") if u >= 1.0 and u < 7.0 else (Color("6aff8a") if u >= 7.0 and fposmod(s.clock * 2.0, 1.0) < 0.6 else Color("1d232d"))
			draw_rect(Rect2(x + s.BAY_W - 6.0, s.BAY_TOP - 6.0, 3, 3), lamp)
		# the screen: the copy being printed, counting up
		var lines: Array = []
		for l: String in s.Quota.PRINT_SCREEN:
			lines.append(l.replace("{n}", s.Quota.money(s.copies - 1).trim_prefix("$")))
		var m: Rect2 = s.MON
		var blink: float = 0.85 + 0.15 * sin(s.clock * 3.0)
		s.panel(self, lines, m.get_center(), Color("7fe0ff"), 1, Color("04070a"), blink)
		# the lift: its cage and floor, rising
		var l0: float = s.LIFT.x
		var l1: float = s.LIFT.y
		var fy: float = s.GY - s.lift_y
		draw_rect(Rect2(l0 + 4.0, fy, l1 - l0 - 8.0, 4), Color("46505e"))
		draw_rect(Rect2(l0 + 4.0, fy, l1 - l0 - 8.0, 1), Color("a9b3bd"))
		var shut: float = clampf(s.lift_t / 1.0, 0.0, 1.0) if s.lift_t >= 0.0 else 0.0
		for k in range(0, int((l1 - l0 - 8.0) * shut), 6):
			draw_rect(Rect2(l0 + 4.0 + k, fy - 30.0, 1, 30), Color("5f6b78"))
		draw_rect(Rect2(l0 + 4.0, fy - 31.0, l1 - l0 - 8.0, 2), Color("343c48"))
