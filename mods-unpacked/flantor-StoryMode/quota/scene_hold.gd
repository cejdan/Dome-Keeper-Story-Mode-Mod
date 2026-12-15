extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# The walk through the hauler's hold (#482). The keeper comes in on the
# crate along the intake belt and hops off; the leading player walks (left,
# right), every other player's keeper behind. On the way (Quota.PLACES): the
# furnace, where the run's minerals pour in as fuel; the pod racks, whose
# lights wake as the keeper passes and then, all at once, the hall's
# thousands behind them; the keeper's own pod, open, and the next one,
# thawing; the memorial wall, which the camera climbs while its candles
# light row by row, up to its title, and back down to the names, where an
# arm is engraving the next keeper's plaque. Then the boardroom door opens.
# Art: art/tools/quota/hold.py (its constants are mirrored here).
# Online the other games take the walk from the leader's (quota_director).

const W := 2600.0
const GY := 600.0                    # the floor, in the main picture's px
const LOW := 280.0                   # the camera's height looking along the floor
const BELT_Y := 548.0
const HOPPER := 366.0
const FURNACE := Vector2(620, 392)
const MAW_R := 112.0
const POD_X := Vector2(880, 1960)
const MY_POD := 1580.0
const NEXT_POD := 1612.0
const POD_H := 54.0
const WALL_X := Vector2(1990, 2440)
const NAMES_Y := 526.0
const NAMES_X := 1998.0
const NAME_W := 54.0
const DOOR_X := 2490.0
const SPEED := 70.0
const IDLE_WALK_S := 14.0
const CLIMB_S := 7.5                 # the camera up the wall
const TOP_HOLD_S := 2.2
const DOWN_S := 3.0

var far
var mid
var main
var front
var world: Node2D
var folk: Node2D
var fx: Node2D
var gems: Gems
var air: Motes
var team: Array = []
var tx: Array = []
var apart: float = 17.0
var kx: float = -40.0
var kv: float = 0.0
var cam: float = 0.0
var cy: float = LOW
var mode: String = "ride"            # ride, walk, wall, door, done
var place: int = 0
var said: Dictionary = {}
var until: Dictionary = {}
var idle: float = 0.0
var walked: float = 0.0
var crates: Array = []               # x along the belt; the keeper's is [0]
var ride_x: float = -40.0
var hop: float = -1.0
var wake: float = 0.02               # the pods' lights (main and mid)
var hall: float = 0.0                # the hall's thousands (far), 0..1
var hall_t: float = -1.0
var clunks: int = 0
var wall_t: float = -1.0
var engrave: float = 0.0
var door_t: float = -1.0
var thaw: float = 0.0
var _gem_t: float = 0.0
var _crate_t: float = 0.0
var rng := RandomNumberGenerator.new()
var mix: Array = []


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 1.6)
	j.music.play("hold", 0.0, 2.0, 1.5)
	rng.seed = 4416
	mix = run_mix()
	far = layer("hold_far")
	mid = layer("hold_mid")
	world = Node2D.new()
	add_child(world)
	main = layer("hold_main", false, world)
	main.lights("wave", wake)
	main.lights("hot", 0.6)
	main.lights("blink", 1.0)
	mid.lights("wave", wake)
	far.lights("wave", 0.45)
	gems = Gems.new()
	world.add_child(gems)
	folk = Node2D.new()
	world.add_child(folk)
	team = troupe(folk)
	apart = 17.0 if team.size() <= 4 else 14.0
	for i in team.size():
		tx.append(kx - i * apart)
		team[i].hover = 0.0
	fx = _Fx.new()
	fx.s = self
	world.add_child(fx)
	air = motes(world, 600)
	front = layer("hold_front", true)
	for i in 4:
		crates.append(-40.0 - i * 64.0 - (14.0 if i > 0 else 0.0))
	_place(0.0)


func walking() -> bool:
	return mode == "walk" and t > 1.0


func tick(delta: float) -> void:
	_advance(delta, "")
	match mode:
		"ride":
			_ride(delta)
		"walk":
			_walk(delta)
		"wall":
			_wall(delta)
		"door":
			_door(delta)
		"done":
			if t - door_t > 2.6:
				over = true
	_belt(delta)
	_furnace(delta)
	_pods(delta)
	_place(delta)
	air.tick(delta)
	fx.queue_redraw()
	gems.queue_redraw()


# --- the intake: in on the crate, then off -----------------------------------------------------

func _ride(delta: float) -> void:
	if hop < 0.0:
		ride_x = crates[0]
		for i in team.size():
			tx[i] = ride_x - 6.0 + (i % 3) * 6.0
		if ride_x > 150.0:
			hop = 0.0
			mark("hop")
			_Sfx.play("clang", -20.0, 1.3)
	else:
		hop += delta
		if hop > 0.75:
			mode = "walk"
			kx = tx[0]
			mark("walk")


func _belt(delta: float) -> void:
	for i in crates.size():
		crates[i] += 30.0 * delta
	# a crate at the hopper tips its ore in (the keeper's goes on empty)
	if crates[-1] > -40.0 and crates.size() < 9:
		crates.append(crates[-1] - 64.0)
	for i in range(crates.size() - 1, -1, -1):
		if crates[i] > HOPPER - 10.0:
			for k in 6:
				var g: Dictionary = gems.add(Vector2(HOPPER + rng.randf_range(-6, 6), BELT_Y - 14), Vector2(rng.randf_range(-6, 6), rng.randf_range(-10, 10)), pick(mix, rng))
				g["fall"] = true
				g["life"] = 0.7
			crates.remove_at(i)


# --- the walk -----------------------------------------------------------------------------

func _limit() -> float:
	var lim: float = DOOR_X - 30.0
	for p: Dictionary in Quota.PLACES:
		if said.has(p["id"]) and not said[p["id"]]:
			lim = minf(lim, until[p["id"]])
	if not said.get("wall", false):
		lim = minf(lim, 2290.0)
	return lim


func _walk(delta: float) -> void:
	var d: float = j.walk_dir() if t > 0.6 else 0.0
	if d != 0.0:
		idle = 0.0
	else:
		idle += delta
		if idle > IDLE_WALK_S:
			d = 1.0
	j.hint = Quota.WALK_HINT if walked < 60.0 and t > 2.5 else ""
	var x0: float = kx
	if j.leader:
		kv = move_toward(kv, d * SPEED, 240.0 * delta)
		kx = clampf(kx + kv * delta, 30.0, _limit())
	elif j.led_x >= 0.0:
		kx = lerpf(kx, j.led_x, 1.0 - exp(-delta * 9.0))
		kv = lerpf(kv, clampf((kx - x0) / maxf(delta, 0.001), -SPEED, SPEED), 1.0 - exp(-delta * 10.0))
	walked += absf(kx - x0)
	if kx == x0:
		kv = 0.0
	while place < Quota.PLACES.size() and kx > float(Quota.PLACES[place]["x"]) - 50.0:
		var p: Dictionary = Quota.PLACES[place]
		said[p["id"]] = false
		until[p["id"]] = maxf(float(p["x"]), kx) + 70.0
		mark(p["id"])
		if p["id"] == "pods":
			hall_t = 0.0
			j.music.play("pods", 0.0, 2.5, 3.0)
		if p["id"] == "wall":
			# the camera climbs first, then they speak
			said.erase("wall")
			mode = "wall"
			wall_t = 0.0
			j.music.play("wall", 0.0, 2.0, 2.0)
			place += 1
			return
		j.say(p["lines"], _mouth)
		place += 1
	if not j.speaking():
		for id: String in said:
			if not said[id]:
				said[id] = true
				mark(id + "_done")
	if said.get("wall", false) and kx > DOOR_X - 96.0:
		mode = "door"
		door_t = 0.0
		j.hint = ""
		mark("door")
		_Sfx.play("ship_door_open", -10.0, 0.7)
		j.lead("door")


func follow(what: String, _data: Array) -> void:
	if what == "door" and mode != "door" and mode != "done":
		mode = "door"
		door_t = 0.0
		_Sfx.play("ship_door_open", -10.0, 0.7)


# Where a line stands: over who says it. The company speaks from the hold's
# speakers, at the top of the view.
func _mouth(who: String) -> Vector2:
	if who == "company":
		return Vector2(V.x / 2.0, 64.0)
	return Vector2(kx - cam, GY - cy - 34.0)


# The wall: up to the title as the candles light, a moment there, back down
# to the names; then the words.
func _wall(delta: float) -> void:
	wall_t += delta
	kv = move_toward(kv, 0.0, 200.0 * delta)
	kx = move_toward(kx, 2150.0, 30.0 * delta)
	if wall_t > CLIMB_S + TOP_HOLD_S + DOWN_S + 0.4 and not said.has("wall"):
		said["wall"] = false
		until["wall"] = 2290.0
		mark("wall_words")
		for p: Dictionary in Quota.PLACES:
			if p["id"] == "wall":
				j.say(p["lines"], _mouth)
	if said.has("wall"):
		engrave += delta
		if not j.speaking():
			said["wall"] = true
			mark("wall_done")
			mode = "walk"
			idle = 0.0


func _door(delta: float) -> void:
	door_t += delta
	kx = move_toward(kx, DOOR_X, 34.0 * delta)
	kv = 34.0 if kx < DOOR_X else 0.0
	if door_t > 2.6 and mode == "door":
		mode = "done"
		mark("in")
		j.fade(1.0, 2.0, Color("2a1606"))


# --- the place moving round them -------------------------------------------------------------

func _cam_y() -> float:
	if mode == "wall":
		var u: float = wall_t
		if u < CLIMB_S:
			return lerpf(LOW, 0.0, soft(u / CLIMB_S))
		if u < CLIMB_S + TOP_HOLD_S:
			return 0.0
		return lerpf(0.0, LOW, soft((u - CLIMB_S - TOP_HOLD_S) / DOWN_S))
	# a look up at the racks in the middle of the hall
	var up: float = ramp(kx, 980.0, 1180.0) * (1.0 - ramp(kx, 1380.0, 1540.0))
	return LOW - up * 90.0


func _place(delta: float) -> void:
	var lead_x: float = kx if mode != "ride" else ride_x
	var goal: float = clampf(lead_x - V.x * 0.4 + clampf(kv * 0.35, -20.0, 30.0), 0.0, W - V.x)
	if mode == "wall":
		goal = clampf((WALL_X.x + WALL_X.y) / 2.0 - V.x / 2.0, 0.0, W - V.x)
	if mode in ["door", "done"]:
		goal = clampf(DOOR_X - V.x * 0.5, 0.0, W - V.x)
	cam = goal if delta <= 0.0 else lerpf(cam, goal, 1.0 - exp(-delta * (2.2 if mode != "wall" else 1.4)))
	var want_y: float = _cam_y()
	cy = want_y if mode == "wall" or delta <= 0.0 else lerpf(cy, want_y, 1.0 - exp(-delta * 1.2))
	world.position = Vector2(-round(cam), -round(cy))
	far.position = Vector2(-round(cam * 0.15), -round(cy * 0.3 + 196.0))
	mid.position = Vector2(-round(cam * 0.45), -round(cy * 0.6 + 112.0))
	front.scroll_to(cam * 1.4)
	front.position.y = round(-280.0 + (LOW - cy) * 1.25)
	_team(delta)
	main.lights("near_x", kx)
	main.lights("near_gain", 0.3)


func _team(delta: float) -> void:
	for i in team.size():
		var x0: float = tx[i]
		var y: float = GY
		if mode == "ride" and hop < 0.0:
			y = BELT_Y - 20.0
		elif mode == "ride":
			# off the crate and down to the floor, one after another
			var k: float = clampf((hop - i * 0.08) / 0.6, 0.0, 1.0)
			tx[i] = lerpf(ride_x - 6.0 + (i % 3) * 6.0, ride_x + 20.0 - i * apart, k)
			y = lerpf(BELT_Y - 20.0, GY, k) - sin(k * PI) * 16.0
		elif i == 0:
			tx[0] = kx
		else:
			var gap: float = tx[i - 1] - tx[i]
			if absf(gap) > apart:
				tx[i] = tx[i - 1] - signf(gap) * apart
			elif absf(kv) < 4.0 and absf(gap) < apart - 1.0:
				tx[i] -= (1.0 if gap >= 0.0 else -1.0) * 26.0 * delta
		team[i].position = Vector2(round(tx[i]), round(y))
		team[i].vel = Vector2(kv if i == 0 else clampf((tx[i] - x0) / maxf(delta, 0.001), -SPEED, SPEED), 0) if mode != "ride" else Vector2(30, 0)
		team[i].hover = 0.0 if mode == "ride" and hop < 0.0 else 1.0
		team[i].tick(delta)
		if mode == "done":
			team[i].modulate.a = clampf(1.0 - (t - door_t - 0.3 - i * 0.2) / 0.6, 0.0, 1.0) if absf(tx[i] - DOOR_X) < 30.0 else team[i].modulate.a


# The ore pours into the furnace; sparks; the fire breathes.
func _furnace(delta: float) -> void:
	_gem_t -= delta
	var near: bool = absf(kx - FURNACE.x) < 700.0 or mode == "ride"
	while near and _gem_t <= 0.0:
		_gem_t += 0.07
		var g: Dictionary = gems.add(Vector2(FURNACE.x + rng.randf_range(-7, 7), FURNACE.y - MAW_R + 2.0), Vector2(rng.randf_range(-8, 8), rng.randf_range(20, 50)), pick(mix, rng))
		g["fall"] = true
		g["life"] = 3.0
	var i: int = gems.gs.size() - 1
	while i >= 0:
		var g: Dictionary = gems.gs[i]
		g["life"] -= delta
		var v: Vector2 = g["v"]
		v.y += 260.0 * delta
		g["v"] = v
		g["p"] += v * delta
		var p: Vector2 = g["p"]
		if p.x > FURNACE.x - 200.0:
			# into the fire: they go white and are gone
			var into: float = clampf((p.y - (FURNACE.y - MAW_R + 20.0)) / 70.0, 0.0, 1.0)
			g["a"] = 1.0 - into
			if into >= 1.0:
				if rng.randf() < 0.5:
					air.add(p + Vector2(rng.randf_range(-6, 6), -4), Vector2(rng.randf_range(-40, 40), -rng.randf_range(30, 90)), rng.randf_range(0.4, 1.2), 1.0, [Color("ffe08a"), Color("ffb040"), Color("fff6d8")][rng.randi() % 3])
				g["life"] = 0.0
		if g["life"] <= 0.0 or p.y > GY:
			gems.gs.remove_at(i)
		i -= 1
	if rng.randf() < delta * 18.0 and near:
		var a: float = rng.randf_range(0.0, TAU)
		air.add(FURNACE + Vector2(cos(a), sin(a)) * MAW_R * 0.9, Vector2(cos(a) * 20.0, -rng.randf_range(20, 60)), rng.randf_range(0.6, 1.6), 1.0, Color("ffb040"))
	main.lights("hot", 0.2 + 0.15 * sin(clock * 1.7) + 0.08 * sin(clock * 4.3))


# The pods wake as the keeper comes; then the whole hall at once, row on row
# into the distance; the next keeper's pod thaws.
func _pods(delta: float) -> void:
	var goal: float = 0.02 + 0.43 * clampf((kx + 300.0 - POD_X.x) / (POD_X.y - POD_X.x), 0.0, 1.0)
	if mode == "wall":
		var u: float = clampf(wall_t / CLIMB_S, 0.0, 1.0)
		goal = maxf(0.46, 0.5 + 0.52 * soft(u))
		if wall_t > CLIMB_S:
			goal = 2.0
	elif said.has("wall"):
		goal = 2.0
	wake = maxf(wake, goal)
	main.lights("wave", wake)
	mid.lights("wave", wake)
	if hall_t >= 0.0:
		hall_t += delta
		hall = clampf(hall_t / 6.0, 0.0, 1.0)
		var w: float = 0.45 + hall * 0.8
		far.lights("wave", w)
		var n: int = int(hall * 8.0)
		while clunks < n:
			clunks += 1
			_Sfx.play("clang", -26.0 + clunks * 1.2, 0.45 - clunks * 0.02)
	if kx > NEXT_POD - 200.0:
		thaw = minf(1.0, thaw + delta * 0.08)
		if rng.randf() < delta * 10.0:
			air.add(Vector2(NEXT_POD + 11.0 + rng.randf_range(-8, 8), GY - 8.0), Vector2(rng.randf_range(-20, 20), -rng.randf_range(4, 16)), rng.randf_range(1.5, 3.0), 2.0, Color(0.75, 0.9, 1.0, 0.5), "firefly")


func skipped() -> void:
	pass


# --- drawing --------------------------------------------------------------------------------------

class _Fx extends Node2D:
	var s

	func _draw() -> void:
		# the crates on the belt
		for i in s.crates.size():
			var x: float = s.crates[i]
			var r := Rect2(round(x - 14), s.BELT_Y - 18, 28, 18)
			draw_rect(r.grow(1), Color("05060a"))
			draw_rect(r, Color("a8721c") if i != 0 or s.mode != "ride" else Color("8a5c18"))
			draw_rect(Rect2(r.position, Vector2(28, 2)), Color("f2b632"))
			for xx in range(3, 26, 4):
				draw_rect(Rect2(r.position + Vector2(xx, 3), Vector2(1, 13)), Color("6b4512"))
		# the pods' labels, the keeper's and the next
		s.panel(self, s.Quota.POD_YOU, Vector2(s.MY_POD + 11.0 - 18.0, s.GY - s.POD_H - 18.0), Color("7fe0ff"), 1, Color("0a0f18"), 0.9)
		var blink: float = 1.0 if fposmod(s.clock, 1.0) < 0.6 else 0.45
		s.panel(self, s.Quota.POD_NEXT, Vector2(s.NEXT_POD + 11.0 + 18.0, s.GY - s.POD_H - 18.0), Color("ff7050"), 1, Color("1a0a0a"), blink)
		draw_rect(Rect2(s.NEXT_POD + 8.0, s.GY - s.POD_H + 1.0, 6, 2), Color(1.0, 0.3, 0.2, blink))
		# the thawing pod's frost going, the sleeper showing
		var th: float = s.thaw
		if th > 0.0:
			draw_rect(Rect2(s.NEXT_POD + 15.0, s.GY - s.POD_H + 9.0, 16, 20 * th), Color(0.55, 0.85, 1.0, 0.15 * th))
		# the names on the wall
		for i in 8:
			var x: float = s.NAMES_X + i * s.NAME_W
			var name_: String = s.Quota.WALL_NAMES[i] if i < 7 else s.Quota.WALL_YOU
			var col := Color("ffd46a") if i < 7 else Color("fff2c0")
			s.pixel_text(self, name_, Vector2(x + 25.0 - s.text_w(name_) / 2.0, s.NAMES_Y + 4.0), col)
			var site: String = s.Quota.WALL_SITE
			s.pixel_text(self, site, Vector2(x + 25.0 - s.text_w(site) / 2.0, s.NAMES_Y + 12.0), Color(col.r, col.g, col.b, 0.7))
		# the arm engraving the next keeper's plate, over the keeper's own
		if s.mode in ["wall", "walk", "door", "done"] and s.kx > 1900.0:
			var px: float = s.NAMES_X + 7.0 * s.NAME_W + 20.0
			var py: float = s.NAMES_Y - 10.0
			var tip := Vector2(px + 2.0 + sin(s.clock * 9.0) * 4.0, py + 2.0)
			draw_line(Vector2(px + 40.0, 26.0), Vector2(px + 26.0, py - 30.0), Color("1d232d"), 3.0)
			draw_line(Vector2(px + 26.0, py - 30.0), tip, Color("343c48"), 2.0)
			draw_rect(Rect2(tip - Vector2(1, 1), Vector2(3, 3)), Color("8a96a3"))
			if s.engrave > 0.0 and fposmod(s.clock * 13.0, 1.0) < 0.5:
				draw_rect(Rect2(tip + Vector2(-1, 2), Vector2(2, 2)), Color("fff6d8"))
				for k in 3:
					draw_rect(Rect2(tip + Vector2(randf_range(-6, 6), randf_range(2, 8)), Vector2.ONE), Color("ffd46a"))
		# the boardroom door's leaves, sliding apart
		var open_: float = s.soft(clampf((s.door_t - 0.4) / 1.6, 0.0, 1.0)) if s.door_t >= 0.0 else 0.0
		for side in [-1.0, 1.0]:
			var lx: float = s.DOOR_X + (-36.0 if side < 0.0 else 0.0) + side * open_ * 34.0
			draw_rect(Rect2(round(lx), s.GY - 112.0, 36, 112), Color("6b4a22"))
			draw_rect(Rect2(round(lx), s.GY - 112.0, 36, 1), Color("b08a44"))
			draw_rect(Rect2(round(lx) + (34.0 if side < 0.0 else 1.0), s.GY - 56.0, 1, 8), Color("d4b060"))
			for py in [14.0, 54.0, 94.0]:
				draw_rect(Rect2(round(lx) + 6.0, s.GY - 112.0 + py - 8.0, 24, 28), Color("2e1d0e"), false)
