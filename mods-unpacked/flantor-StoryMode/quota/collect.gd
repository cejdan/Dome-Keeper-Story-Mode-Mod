extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# The collection at the dome (#482), in the level itself, on every player's
# own game. Night comes down and Halcyon's memo types out; searchlights, then
# the hauler (art/quota/hauler.png) comes down over the dome; its beam lifts
# every mineral of the run out of the dome, and a counter on its gondola adds
# them up. Then the company says what it thinks of the keeper, and the beam
# starts to pull up with the last crate in it: the leader grabs on (the use
# key; or the keeper does at the last moment), and every player's keeper goes
# up with it as the hauler climbs away. The dome is left alone in the dark.
# Everything stands by the dome's own outline, so it fits every dome.
# The journey (quota/quota_journey.gd) gives it time, keys, words and fades.

const SurfaceShot = preload("res://mods-unpacked/flantor-StoryMode/endings/surface_shot.gd")

const NAME := "StoryQuotaCollect"
# Absolute z: over the dome's glass (32).
const Z_WASH := 40
const Z_LIGHTS := 41
const Z_SHIP := 42
const Z_BEAM := 43
const Z_GEMS := 44
const Z_FOLK := 45
const Z_FX := 46
const Z_WORDS := 60
const KEEPER_IN := 34.0              # the keepers stand this far inside the glass's foot
const FLOOR_UP := 3.0
const BAY := Vector2(500, 330)       # the lens in hauler.png (art/tools/quota/hauler.py)
const HAUL_W := 1000.0
const LAMPS: Array = [Vector2(386, 304), Vector2(614, 304)]
const THRUST: Array = [Vector2(170, 334), Vector2(830, 334)]
const PANEL := Vector2(500, 296)     # the counter, on the gondola
const CRATE := Vector2(30, 20)

var dome: Vector2
var foot: float = 73.0
var top: float = 53.0
var words: Node2D
var step: String = "night"
var st: float = 0.0
var night: float = 0.0
var wash: ColorRect
var ship
var ship_y: float = 0.0              # the lens's y (world)
var hang_y: float = 0.0              # where it hangs
var beam: Node2D
var beam_w: float = 0.0              # 0 .. 1
var beam_len: float = 0.0            # 0 .. 1 down to the dome's floor
var beam_on: float = 0.0
var sweep: Node2D
var lamps_on: float = 0.0
var gems: Gems
var mix: Array = []
var total: int = 0                   # what the run's minerals were worth
var counted: float = 0.0
var to_send: int = 0
var sent: int = 0
var arrived: int = 0
var pups: Array = []                 # {"p", "from", "to", "grip"}
var crate: Node2D
var crate_y: float = 0.0
var crate_v: float = 0.0
var grabbed: bool = false
var grab_t: float = 0.0
var air: Motes
var fx: Node2D
var shot = null
var climb: float = 0.0               # the hauler leaving, px a second
var rng := RandomNumberGenerator.new()
var _said: int = 0
var _hidden: Array = []
var _rumble: float = 0.0
var _gem_t: float = 0.0
var _plink: float = 0.0
var _left_t: float = 0.0
var _shot_i: int = 0
var _follow := Vector2.ZERO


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
	var path = d.get_node_or_null("CupolaPath")
	if path is Path2D and path.curve != null and path.curve.point_count > 1:
		foot = 0.0
		top = 0.0
		for p: Vector2 in path.curve.get_baked_points():
			foot = maxf(foot, p.x)
			top = maxf(top, -p.y)
	rng.seed = hash([Level.levelSeed, "quota"])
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
	m.set_shader_parameter("pool", Vector2(1200.0, 900.0 - 30.0) / wash.size)
	m.set_shader_parameter("pool_r", 120.0)
	m.set_shader_parameter("col", Color(0.10, 0.10, 0.22))
	wash.material = m
	w.add_child(wash)
	sweep = _Sweep.new()
	sweep.s = self
	_sub(Z_LIGHTS, sweep)
	ship = layer("hauler", false, _sub(Z_SHIP))
	ship.lights("wave", 0.0)
	ship.lights("asleep", 0.04)
	ship.lights("blink", 1.0)
	hang_y = dome.y - top - Quota.HAUL_UP
	ship_y = hang_y - 620.0
	_place_ship()
	beam = _Beam.new()
	beam.s = self
	_sub(Z_BEAM, beam)
	gems = Gems.new()
	_sub(Z_GEMS, gems)
	var folk := _sub(Z_FOLK)
	_keepers(folk)
	crate = _Crate.new()
	crate.visible = false
	folk.add_child(crate)
	air = motes(_sub(Z_FX), 500)
	fx = _Fx.new()
	fx.s = self
	_sub(Z_FX, fx)
	words = _sub(Z_WORDS)
	mix = run_mix()
	total = 0
	var pieces: int = 0
	for e: Array in mix:
		total += int(e[1]) * Minerals.value_of(e[0])
		pieces += int(e[1])
	to_send = clampi(pieces, Quota.GEMS_MIN, Quota.GEMS_MAX)
	for k in Keepers.getAll():
		if is_instance_valid(k):
			_hidden.append(k)
	shot = SurfaceShot.new()
	if shot.setup():
		add_child(shot)
		shot.frame(40.0, 70.0 + (top - 53.0) / 2.0, 520.0, 290.0 + (top - 53.0), 3.0)
	else:
		shot.free()
		shot = null
	for sky in get_tree().get_nodes_in_group("team1.weather"):
		if is_instance_valid(sky) and sky.has_method("stop"):
			sky.stop()
	j.music.play("memo", 0.0)
	mark("night")


func _keepers(folk: Node2D) -> void:
	var all: Array = troupe(folk)
	var apart: float = minf(18.0, (foot * 2.0 - KEEPER_IN - 22.0) / maxf(1.0, all.size() - 1))
	for i in all.size():
		var p = all[i]
		var pid: String = j.cast[i]["pid"]
		var k = Keepers.getKeeper(pid) if pid != "" and Keepers.hasKeeper(pid) else null
		var from: Vector2 = dome + Vector2(0, -12)
		if k != null and is_instance_valid(k) and absf(k.global_position.x - dome.x) < foot and k.global_position.y < dome.y and k.global_position.y > dome.y - top:
			from = k.global_position + Vector2(0, 12)
		p.position = from
		var grip: Vector2 = Vector2(-CRATE.x / 2.0 + 4.0 + (i % 4) * ((CRATE.x - 8.0) / 3.0), CRATE.y / 2.0 + 16.0 + (i / 4) * 12.0)
		pups.append({"p": p, "from": from, "to": dome + Vector2(foot - KEEPER_IN - i * apart, -FLOOR_UP), "grip": grip, "jump": 0.0})
	ModLoaderLog.info("Quota collect: %d keepers, the first at %s, the dome at %s" % [pups.size(), pups[0]["p"].position if not pups.is_empty() else Vector2.ZERO, dome], "flantor-StoryMode")


func _cam():
	var cam = shot._cams[0]["cam"] if shot != null and not shot._cams.is_empty() else null
	return cam if cam != null and is_instance_valid(cam) else null


func word_scale() -> float:
	var cam = _cam()
	return 0.94 / cam.zoom.x if cam != null else 0.36


func word_width(_who: String) -> float:
	var cam = _cam()
	return cam.get_viewport_rect().size.x * 0.86 if cam != null else INF


func keep_in(x: float, w: float) -> float:
	var cam = _cam()
	if cam == null:
		return x
	var room: float = maxf(0.0, (cam.get_viewport_rect().size.x / cam.zoom.x * 0.96 - w) / 2.0)
	var mid: float = cam.get_screen_center_position().x
	return clampf(x, mid - room, mid + room)


func leave() -> void:
	if shot != null and is_instance_valid(shot):
		shot.set_process(false)
	visible = false
	set_process(false)


func _to(s: String) -> void:
	step = s
	st = 0.0
	mark(s)


func _mouth(who: String) -> Vector2:
	if who == "company":
		if step in ["night", "rumble"]:
			return Vector2(dome.x, dome.y - top - 120.0)
		return Vector2(dome.x, ship_y + 34.0)
	var p: Vector2 = pups[0]["p"].position
	return Vector2(p.x - 6.0, p.y - 34.0)


func _frame(dx: float, up: float, w: float, h: float, secs: float) -> void:
	if shot != null:
		shot.frame(dx, up, w, h, secs)


# Holds every camera on `at` (world), at least w x h px in view.
func _hold(at: Vector2, w: float, h: float) -> void:
	if shot == null:
		return
	shot._at = at
	shot._w = w
	shot._h = h
	shot._t = shot._pan_s


func _place_ship() -> void:
	ship.position = Vector2(round(dome.x - BAY.x), round(ship_y - BAY.y))


func lens() -> Vector2:
	return Vector2(dome.x, ship_y)


# --- the steps ----------------------------------------------------------------------------

func tick(delta: float) -> void:
	_advance(delta, "")
	st += delta
	for k in _hidden:
		if is_instance_valid(k):
			k.visible = false
	match step:
		"night":
			if st > 1.2 and _said == 0:
				_said = 1
				j.say(Quota.MEMO, _mouth)
			if st > Quota.NIGHT_S and j.shown.size() >= 2:
				_to("rumble")
				_Sfx.play("pact_drill", -18.0, 0.35)
		"rumble":
			lamps_on = move_toward(lamps_on, 1.0, delta / 2.0)
			_quake(delta, 1.4)
			if st > 2.4 and not j.speaking():
				_to("descend")
				j.music.play("arrive", 0.0, 0.0, 1.0)
				_Sfx.play("ship_liftoff", -10.0, 0.55)
		"descend":
			var u: float = ramp(st, 0.0, Quota.DESCEND_S)
			ship_y = lerpf(hang_y - 620.0, hang_y, u)
			ship.lights("wave", ramp(st, Quota.DESCEND_S * 0.25, Quota.DESCEND_S * 1.05) * 1.25)
			_dust(delta, u)
			_quake(delta, 2.5 * (1.0 - u) + 0.6)
			if st < 0.1:
				_frame(0.0, 250.0, 900.0, 560.0, 1.8)
			elif u > 0.55 and _shot_i == 0:
				_shot_i = 1
				_frame(0.0, 185.0 + (top - 53.0) / 2.0, 640.0, 440.0, Quota.DESCEND_S * 0.5)
			if u >= 1.0:
				_to("hang")
				InputSystem.shake(4.0, 0.6, 12.0)
				_Sfx.play("ship_land", -16.0, 0.6)
		"hang":
			if st > 1.3:
				_to("beam")
				_Sfx.play("beam", -10.0, 0.7)
				_Sfx.play("charge", -14.0, 0.5)
		"beam":
			beam_on = move_toward(beam_on, 1.0, delta * 2.0)
			beam_w = move_toward(beam_w, 1.0, delta * 1.2)
			beam_len = move_toward(beam_len, 1.0, delta * 1.4)
			if st > 1.6 and _said == 1:
				_said = 2
				j.say(Quota.ARRIVED, _mouth)
			if beam_len >= 1.0:
				_release(delta)
			if st > 2.2 and _shot_i == 1:
				_shot_i = 2
				_frame(0.0, 64.0 + (top - 53.0) / 2.0, 330.0, 210.0, 2.6)
			if st > Quota.COLLECT_S * 0.6 and _shot_i == 2:
				_shot_i = 3
				_frame(0.0, 150.0 + (top - 53.0) / 2.0, 480.0, 360.0, 3.5)
			if sent >= to_send and arrived >= sent and st > Quota.COLLECT_S * 0.5:
				_to("collected")
				crate.visible = true
				crate_y = dome.y - 6.0
				_said = j.shown.size()
				j.say(Quota.COLLECTED, _mouth)
		"collected":
			_crate_rise(delta, 5.0)
			if st < 0.1:
				_frame(0.0, 185.0 + (top - 53.0) / 2.0, 640.0, 440.0, 2.5)
			# the music stops dead on the company's answer
			if j.shown.size() >= _said + 3 and j.music.cue == "arrive":
				j.music.play("", 0.0, 0.0, 0.25)
				mark("cut")
			if j.shown.size() >= _said + 4 and j.read_out():
				_to("grab")
				j.music.play("left", 0.0, 1.5, 0.5)
				j.hint = Quota.GRAB_HINT
				climb = 8.0
				_Sfx.play("ship_liftoff", -12.0, 0.45)
		"grab":
			_crate_rise(delta, 14.0)
			if st < 0.1:
				_frame(0.0, 70.0 + (top - 53.0) / 2.0, 330.0, 220.0, 1.6)
			ship_y -= climb * delta
			beam_w = move_toward(beam_w, 0.5, delta * 0.08)
			if not grabbed and st > Quota.GRAB_WINDOW_S:
				_grab()
			if grabbed:
				grab_t += delta
				if grab_t > 1.0:
					_to("lift")
					j.say(Quota.LIFT, _mouth)
					j.music.play("lift", 0.0, 0.0, 1.0)
		"lift":
			climb = minf(climb + delta * 70.0, 260.0)
			ship_y -= climb * delta
			crate_v = climb
			crate_y = maxf(crate_y - crate_v * delta, lens().y + CRATE.y)
			# the camera goes up with them
			_follow = _follow.lerp(Vector2(dome.x, crate_y + 30.0), 1.0 - exp(-delta * 3.0)) if st > 0.05 else Vector2(dome.x, crate_y + 30.0)
			_hold(_follow, 330.0, 220.0)
			if st > 4.5:
				_to("alone")
				beam_on = 0.0
				_frame(20.0, 70.0 + (top - 53.0) / 2.0, 420.0, 250.0, 0.05)
				for d: Dictionary in pups:
					d["p"].visible = false
				crate.visible = false
		"alone":
			lamps_on = move_toward(lamps_on, 0.0, delta)
			if st > 3.6 and not j.speaking():
				j.fade(1.0, 1.4)
			if st > 5.2 and not j.speaking():
				over = true
	night = move_toward(night, 1.0, delta / Quota.NIGHT_S)
	wash.material.set_shader_parameter("night", soft(night))
	_place_ship()
	ship.lights("gain", 0.6 + 0.6 * beam_on)
	ship.lights("clock", clock)
	_people(delta)
	_gems(delta)
	_crate_place()
	beam.queue_redraw()
	sweep.queue_redraw()
	fx.queue_redraw()
	air.tick(delta)
	if randf() < delta * 2.0:
		air.add(dome + Vector2(randf_range(-260, 260), -randf_range(4, 90)), Vector2(0, -4), randf_range(3, 6), 1.0, Color("bfe8ff"), "firefly")


# The thrusters' wash on the ground as it comes down.
func _dust(delta: float, u: float) -> void:
	if u < 0.45:
		return
	for th: Vector2 in THRUST:
		var x: float = ship.position.x + th.x
		if rng.randf() < delta * 40.0 * u:
			var side: float = [-1.0, 1.0][rng.randi() % 2]
			air.add(Vector2(x + rng.randf_range(-30, 30), dome.y - rng.randf_range(0, 6)), Vector2(side * rng.randf_range(30, 90), -rng.randf_range(4, 20)), rng.randf_range(1.2, 2.6), [1.0, 2.0][rng.randi() % 2], Color(0.55, 0.5, 0.62, 0.6))


func _quake(delta: float, k: float) -> void:
	_rumble -= delta
	if _rumble <= 0.0:
		_rumble = 0.45
		InputSystem.shake(k, 0.5, 14.0)


func tap() -> void:
	if step == "grab" and not grabbed:
		_grab()


func wants_tap() -> bool:
	return step == "grab" and not grabbed


func follow(what: String, _data: Array) -> void:
	if what == "grab" and not grabbed:
		_grab()


func _grab() -> void:
	grabbed = true
	j.hint = ""
	j.lead("grab")
	mark("grab")
	_Sfx.play("clang", -12.0, 0.8)
	for d: Dictionary in pups:
		d["jump"] = 0.001


func skipped() -> void:
	pass


# --- the minerals ------------------------------------------------------------------------

# Out of the dome's floor and up the beam into the lens, faster as they go.
func _release(delta: float) -> void:
	if sent >= to_send:
		return
	_gem_t += delta
	var per: float = Quota.COLLECT_S / float(to_send)
	while _gem_t > per and sent < to_send:
		_gem_t -= per
		var u: float = float(sent) / to_send
		var x: float = dome.x + rng.randf_range(-foot * 0.75, foot * 0.75) * (1.0 - u * 0.3)
		var y: float = dome.y - rng.randf_range(2.0, 10.0)
		var g: Dictionary = gems.add(Vector2(x, y), Vector2(rng.randf_range(-20, 20), -rng.randf_range(30, 70)), pick(mix, rng))
		g["t"] = 0.0
		g["home"] = x - dome.x
		sent += 1


func _gems(delta: float) -> void:
	var lens_p: Vector2 = lens()
	var i: int = gems.gs.size() - 1
	while i >= 0:
		var g: Dictionary = gems.gs[i]
		g["t"] += delta
		var p: Vector2 = g["p"]
		# pulled to the beam's middle, then up, faster and faster
		var pull: float = clampf(g["t"] / 1.4, 0.0, 1.0)
		var want_x: float = dome.x + g["home"] * (1.0 - pull) * clampf((p.y - lens_p.y) / (dome.y - lens_p.y), 0.0, 1.0) + sin(g["t"] * 4.0 + g["ph"]) * 3.0 * (1.0 - pull * 0.5)
		var v: Vector2 = g["v"]
		v.y = move_toward(v.y, -40.0 - g["t"] * 70.0, 120.0 * delta)
		p.x = lerpf(p.x, want_x, 1.0 - exp(-delta * 2.5))
		p.y += v.y * delta
		g["v"] = v
		g["p"] = p
		if p.y < lens_p.y + 14.0:
			g["a"] = clampf((p.y - lens_p.y) / 14.0, 0.0, 1.0)
		if p.y <= lens_p.y + 2.0:
			gems.gs.remove_at(i)
			arrived += 1
			counted += float(total) / maxf(1.0, to_send)
			_plink -= 1.0
			if _plink <= 0.0:
				_plink = 3.0
				j.music.note("plink", rng.randf_range(-2, 9), -14.0)
			if rng.randf() < 0.4:
				air.add(lens_p + Vector2(rng.randf_range(-10, 10), 4), Vector2(rng.randf_range(-12, 12), rng.randf_range(-6, 6)), 0.6, 1.0, Color("fff4d0"))
		i -= 1
	gems.queue_redraw()


# --- the crate and the keepers -----------------------------------------------------------

func _crate_rise(delta: float, speed: float) -> void:
	crate_v = move_toward(crate_v, speed, delta * 10.0)
	crate_y = maxf(crate_y - crate_v * delta, lens().y + CRATE.y + 30.0)


func _crate_place() -> void:
	crate.position = Vector2(round(dome.x), round(crate_y))
	crate.wob = sin(clock * 1.7) * 1.0
	crate.queue_redraw()


func _people(delta: float) -> void:
	for d: Dictionary in pups:
		var p = d["p"]
		if d["jump"] <= 0.0:
			var u: float = ramp(t, 0.5, 2.6)
			var at: Vector2 = (d["from"] as Vector2).lerp(d["to"], u)
			p.vel = (at - p.position) / maxf(delta, 0.001) if u > 0.0 and u < 1.0 else Vector2(0, -20 if step in ["descend", "hang", "beam"] else 0)
			p.position = at
		else:
			# up to the crate, then hanging on under it
			d["jump"] += delta
			var goal: Vector2 = crate.position + d["grip"]
			var k: float = clampf(d["jump"] / 0.9, 0.0, 1.0)
			var at: Vector2 = (d["to"] as Vector2).lerp(goal, soft(k)) + Vector2(0, -sin(k * PI) * 14.0)
			p.vel = Vector2((goal.x - p.position.x) * 3.0, -40.0)
			p.position = at.round()
			p.hover = 1.0 - k
		p.tick(delta)


# --- drawing -------------------------------------------------------------------------------

# The beam, from the lens down to the dome's floor: an additive column of
# dithered light with rings running up it.
class _Beam extends Node2D:
	var s

	func _init() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _draw() -> void:
		if s.beam_on <= 0.0:
			return
		var top: Vector2 = s.lens()
		var foot: float = s.dome.y
		var bot: float = lerpf(top.y, foot, s.beam_len)
		var half: float = lerpf(4.0, 26.0, s.beam_w)
		var a: float = s.beam_on
		var y: float = top.y + 4.0
		var c := Color(0.55, 0.88, 1.0)
		while y < bot:
			var depth: float = (y - top.y) / maxf(1.0, foot - top.y)
			var w: float = half * (0.55 + 0.45 * depth)
			var band: float = 0.5 + 0.5 * sin(y * 0.33 + s.clock * 9.0)
			var row: float = a * (0.18 + 0.10 * band)
			draw_rect(Rect2(round(s.dome.x - w), y, round(w * 2.0), 2), Color(c.r, c.g, c.b, row * 0.45))
			draw_rect(Rect2(round(s.dome.x - w * 0.55), y, round(w * 1.1), 2), Color(c.r, c.g, c.b, row * 0.6))
			draw_rect(Rect2(round(s.dome.x - w * 0.2), y, round(w * 0.4), 2), Color(0.9, 0.98, 1.0, row * 0.9))
			# the edges flicker
			if int(y + s.clock * 30.0) % 5 == 0:
				draw_rect(Rect2(round(s.dome.x - w) - 1, y, 1, 2), Color(c.r, c.g, c.b, a * 0.7))
				draw_rect(Rect2(round(s.dome.x + w), y, 1, 2), Color(c.r, c.g, c.b, a * 0.7))
			y += 2.0
		# rings running up
		for i in 6:
			var u: float = fposmod(s.clock * 0.35 + i / 6.0, 1.0)
			var ry: float = lerpf(bot, top.y + 6.0, u)
			if ry > bot:
				continue
			var depth: float = (ry - top.y) / maxf(1.0, foot - top.y)
			var w: float = half * (0.55 + 0.45 * depth) + 2.0
			draw_rect(Rect2(round(s.dome.x - w), round(ry), round(w * 2.0), 1), Color(0.85, 0.97, 1.0, a * 0.5 * (1.0 - u)))
		# a pool of light where it lands
		if s.beam_len >= 1.0:
			for r: int in [70, 50, 32]:
				draw_rect(Rect2(s.dome.x - r, foot - 3, r * 2, 3), Color(c.r, c.g, c.b, a * 0.07))


# The searchlights, sweeping the ground (before the hauler and under it).
class _Sweep extends Node2D:
	var s

	func _init() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _draw() -> void:
		if s.lamps_on <= 0.0:
			return
		var ship_at: Vector2 = s.ship.position
		for i in 2:
			var src: Vector2 = ship_at + s.LAMPS[i]
			if s.step == "rumble":
				src = Vector2(s.dome.x + (i * 2 - 1) * 170.0, s.dome.y - 760.0)
			var aim: float = s.dome.x + sin(s.clock * (0.42 + i * 0.15) + i * 2.0) * 200.0
			if s.step in ["beam", "collected"]:
				aim = lerpf(aim, s.dome.x + (i * 2 - 1) * 26.0, 0.85)
			var foot := Vector2(aim, s.dome.y)
			var a: float = s.lamps_on
			# a cone of dithered rows: bright in the middle, fading as it spreads
			var y: float = src.y + 6.0
			var n: int = 0
			while y < foot.y:
				var u: float = (y - src.y) / maxf(1.0, foot.y - src.y)
				var cx: float = lerpf(src.x, foot.x, u)
				var half: float = 4.0 + u * (34.0 + (foot.y - src.y) * 0.05)
				var k: float = a * (0.055 + 0.03 * (1.0 - u))
				var off: float = 1.0 if n % 2 == 0 else 0.0
				draw_rect(Rect2(round(cx - half) + off, y, round(half * 2.0), 2), Color(1.0, 0.86, 0.6, k * 0.6))
				draw_rect(Rect2(round(cx - half * 0.45), y, round(half * 0.9), 2), Color(1.0, 0.9, 0.7, k * 0.9))
				y += 3.0
				n += 1
			# where it lands
			for r: Array in [[60.0, 0.05], [40.0, 0.08], [22.0, 0.14]]:
				draw_rect(Rect2(foot.x - r[0], foot.y - 3, r[0] * 2.0, 4), Color(1.0, 0.88, 0.62, r[1] * a))
			draw_rect(Rect2(src.x - 6, src.y + 3, 12, 3), Color(1.0, 0.95, 0.8, 0.8 * a))


# The counter on the gondola, the thrusters' fire, the lens.
class _Fx extends Node2D:
	var s

	func _draw() -> void:
		var o: Vector2 = s.ship.position
		if s.step in ["beam", "collected", "grab"]:
			var v: int = int(s.counted) if s.step == "beam" else s.total
			var lines: Array = ["COLLECTED", s.Quota.money(v)]
			s.panel(self, lines, o + s.PANEL, Color("ffb454"), 2)
		# thrusters: they burn harder going up
		var hot: float = 0.35 + (0.65 if s.step in ["descend", "lift"] else 0.0) + s.climb / 300.0
		for th: Vector2 in s.THRUST:
			var at: Vector2 = o + th
			for i in 10:
				var u: float = i / 10.0
				var w: float = lerpf(40.0, 14.0, u) * (0.9 + 0.1 * sin(s.clock * 30.0 + i))
				draw_rect(Rect2(round(at.x - w / 2.0), round(at.y + 1 + i * 3), round(w), 3), Color(0.62, 0.91, 1.0, hot * 0.22 * (1.0 - u)))


# The last crate: an ore container in Halcyon's yellow.
class _Crate extends Node2D:
	var wob: float = 0.0

	func _draw() -> void:
		var w: float = 30.0
		var h: float = 20.0
		var r := Rect2(-w / 2.0, -h / 2.0 + round(wob), w, h)
		draw_rect(r.grow(1), Color("05060a"))
		draw_rect(r, Color("a8721c"))
		draw_rect(Rect2(r.position, Vector2(w, 3)), Color("f2b632"))
		draw_rect(Rect2(r.position + Vector2(0, h - 3), Vector2(w, 3)), Color("6b4512"))
		for x in range(3, int(w) - 2, 4):
			draw_rect(Rect2(r.position + Vector2(x, 4), Vector2(1, h - 8)), Color("6b4512"))
		draw_rect(Rect2(r.position + Vector2(9, 6), Vector2(12, 8)), Color("151a22"))
		var font_px: Array = ["101010", "101101", "111101", "101101", "101101"]
		for yy in font_px.size():
			for xx in 6:
				if font_px[yy][xx] == "1":
					draw_rect(Rect2(r.position + Vector2(10 + xx + (1 if xx > 2 else 0), 7 + yy), Vector2.ONE), Color("f2b632"))
