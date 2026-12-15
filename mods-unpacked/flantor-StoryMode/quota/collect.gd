extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# The collection at the dome (#482, v2 #486), in the level itself, on every
# player's own game. Night comes down and Halcyon says the quota is reached;
# searchlights, then the hauler (art/quota/hauler.png) comes down over the
# dome and its beam lifts every mineral of the run out of it, the company
# counting as they go (Quota.EXTRACTION, up to 95%). The last of them rise
# slowly: "PREPARING TO RECYCLE DOME.", a laser turret unfolds under the hull
# and puts its mark on the glass. The keepers panic; the leader grabs on to a
# mineral going up (the use key; or the keeper does at the last moment), every
# player's keeper to one of their own. As they rise the laser fires and the
# dome is gone: a blast, debris, a burning ruin. The last minerals go up into
# the hauler with them ("EXTRACTION 100%", "EXTRACTION COMPLETE.") and the
# hauler climbs away.
# Everything stands by the dome's own outline, so it fits every dome.
# The journey (quota/quota_journey.gd) gives it time, keys, words and fades.

const SurfaceShot = preload("res://mods-unpacked/flantor-StoryMode/endings/surface_shot.gd")

const NAME := "StoryQuotaCollect"
# Absolute z: over the dome's glass (32).
const Z_WASH := 40
const Z_LIGHTS := 41
const Z_RUIN := 41
const Z_SHIP := 42
const Z_BEAM := 43
const Z_GEMS := 44
const Z_FOLK := 45
const Z_FX := 46
const Z_WORDS := 60
const KEEPER_IN := 34.0              # the keepers stand this far inside the glass's foot
const FLOOR_UP := 3.0
const BAY := Vector2(500, 330)       # the lens in hauler.png (art/tools/quota/hauler.py)
const LAMPS: Array = [Vector2(386, 304), Vector2(614, 304)]
const THRUST: Array = [Vector2(170, 334), Vector2(830, 334)]
const TURRET := Vector2(700, 246)    # the laser's mount, under the hull
const ARM := 46.0                    # how far its barrel comes down
const RIDE_IN := 6.0                  # the last minerals go into the lens this far under it

var dome: Vector2
var dome_node = null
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
var to_send: int = 0
var sent: int = 0
var arrived: int = 0
var pups: Array = []                 # {"p", "from", "to", "grip", "jump"}
var rides: Array = []                # the last minerals: {"g" (in ride_gems), "dx", "dy", "in"}; the first one per keeper
var ride_gems: Gems
var crate_y: float = 0.0             # where the last minerals are (the first row's)
var crate_v: float = 0.0
var grabbed: bool = false
var grab_t: float = 0.0
var air: Motes
var fx: Node2D
var ruin: Node2D
var shot = null
var climb: float = 0.0               # the hauler leaving, px a second
var arm: float = 0.0                 # the turret's barrel, 0 up .. 1 down
var charge: float = 0.0              # its muzzle's glow, 0 .. 1
var mark_on: float = 0.0             # its aiming mark on the glass
var firing: float = 0.0              # the laser itself, 0 .. 1
var blasted: bool = false            # the dome is gone
var flash: float = 0.0
var debris: Array = []               # {"p", "v", "s", "c", "spin", "life"}
var rng := RandomNumberGenerator.new()
var _said: int = 0
var _hidden: Array = []
var _rumble: float = 0.0
var _gem_t: float = 0.0
var _ruin_t: float = -1.0            # since the keepers went aboard: the camera on the ashes
var _said_at: float = 0.0
var gem_speed: float = 1.0           # the stream's clock: slow motion from "Wait!" till the laser's charge
var _plink: float = 0.0
var _shot_i: int = 0
var _cut: bool = false
var _pct_i: int = 0                  # the extraction's lines said
var _done_said: bool = false
var _aboard: bool = false
var _prep_at: int = -1               # lines shown when PREPARING was queued
var _fade_at: float = -1.0


static func find():
	return Level.map.get_node_or_null(NAME) if Level.map != null and is_instance_valid(Level.map) else null


func setup() -> bool:
	var d = Level.getDome("team1")
	if d == null or not is_instance_valid(d):
		return false
	dome_node = d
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
	ruin = _Ruin.new()
	ruin.s = self
	_sub(Z_RUIN, ruin)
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
	ride_gems = Gems.new()
	folk.add_child(ride_gems)
	air = motes(_sub(Z_FX), 700)
	fx = _Fx.new()
	fx.s = self
	_sub(Z_FX, fx)
	words = _sub(Z_WORDS)
	mix = run_mix()
	var pieces: int = 0
	for e: Array in mix:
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
	j.music.play("", 0.0, 0.0, 2.0)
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
		pups.append({"p": p, "from": from, "to": dome + Vector2(foot - KEEPER_IN - i * apart, -FLOOR_UP), "jump": 0.0})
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
		if step in ["after", "away"]:
			# over the ashes, where the camera is
			return Vector2(dome.x, dome.y - top - 30.0)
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


# The laser's muzzle, at the end of its barrel (world).
func muzzle() -> Vector2:
	return ship.position + TURRET + Vector2(0, ARM * soft(arm) + 8.0)


# Where it hits: the middle of the dome.
func target() -> Vector2:
	return Vector2(dome.x, dome.y - top * 0.45)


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
			if st > Quota.NIGHT_S and j.read_out() and st > 3.6:
				_to("rumble")
				_Sfx.play("pact_drill", -18.0, 0.35)
		"rumble":
			lamps_on = move_toward(lamps_on, 1.0, delta / 2.0)
			_quake(delta, 1.4)
			if st > 2.4 and not j.speaking():
				_to("descend")
				j.music.play("arrive", 0.0, 0.0, 1.0)
				# the company's song: the title theme at half speed, huge
				j.music.vplay("hauler", j.music.TITLE_LOOP["keeper1"], {"pitch": 0.5, "lp": 1400.0, "wet": 0.5, "room": 0.95, "damp": 0.3, "db": -3.0, "fade": 6.0})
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
				j.music.vset("hauler", "lp", 3600.0, 8.0)
				j.music.vset("hauler", "db", 0.0, 6.0)
		"beam":
			beam_on = move_toward(beam_on, 1.0, delta * 2.0)
			beam_w = move_toward(beam_w, 1.0, delta * 1.2)
			beam_len = move_toward(beam_len, 1.0, delta * 1.4)
			if beam_len >= 1.0:
				# past the run's count too: no gap while the last line is said
				_release(delta, true)
			if st > 2.2 and _shot_i == 1:
				_shot_i = 2
				_frame(0.0, 64.0 + (top - 53.0) / 2.0, 330.0, 210.0, 2.6)
			if st > Quota.COLLECT_S * 0.6 and _shot_i == 2:
				_shot_i = 3
				_frame(0.0, 150.0 + (top - 53.0) / 2.0, 480.0, 360.0, 3.5)
			# how far it is, as the minerals go up
			if _pct_i < Quota.EXTRACTION.size() and not j.speaking() and float(arrived) / maxf(1.0, to_send) >= float(Quota.EXTRACTION[_pct_i][0]):
				j.say([["company", Quota.EXTRACTION[_pct_i][1]]], _mouth, -0.5)
				_pct_i += 1
			# on once 95% is said: the stream keeps going (#486 notes: no gap)
			if st > Quota.COLLECT_S * 0.5 and _pct_i >= Quota.EXTRACTION.size() and not j.speaking():
				_to("collected")
				_last_minerals()
		"collected":
			# the stream goes on; the last of them come up out of the floor among
			# it and slow to a hover; then the company's next job
			_release(delta, true)
			_crate_rise(delta, 3.0)
			if st < 0.1:
				_frame(0.0, 185.0 + (top - 53.0) / 2.0, 640.0, 440.0, 2.5)
			if st > 1.6 and _prep_at < 0:
				_prep_at = j.shown.size()
				j.say(Quota.PREPARING, _mouth)
			# the music stops dead on the line
			if _prep_at >= 0 and j.shown.size() >= _prep_at + Quota.PREPARING.size() and not _cut:
				_cut = true
				j.music.vtape("hauler", 1.8)
				j.music.play("", 0.0, 0.0, 0.6)
				mark("cut")
				_Sfx.play("seal_strain", -12.0, 0.8)
			if _cut:
				arm = move_toward(arm, 1.0, delta / 1.6)
			if _cut and j.read_out() and arm >= 1.0:
				_to("aim")
				_said = j.shown.size()
				j.say(Quota.PANIC, _mouth)
				_Sfx.play("ship_denied", -8.0, 0.7)
				for d: Dictionary in pups:
					d["panic"] = 0.001
		"aim":
			# "Wait!": everything in the beam slows right down
			gem_speed = move_toward(gem_speed, Quota.SLOWMO, delta * 2.5)
			_crate_rise(delta, 8.0)
			mark_on = move_toward(mark_on, 1.0, delta * 1.5)
			charge = move_toward(charge, 0.35, delta * 0.2)
			if st < 0.1:
				_frame(0.0, 110.0 + (top - 53.0) / 2.0, 420.0, 300.0, 1.4)
			if st > 0.9 and j.hint == "" and not grabbed:
				j.hint = Quota.GRAB_HINT
			if not grabbed and st > Quota.GRAB_WINDOW_S:
				_grab()
			if grabbed:
				grab_t += delta
				if grab_t > 0.9:
					_to("rise")
					j.music.play("laser", 0.0, 0.0, 0.5)
					_Sfx.play("seal_strain", -10.0, 1.2)
					_frame(0.0, 165.0 + (top - 53.0) / 2.0, 560.0, 420.0, 1.6)
		"rise":
			gem_speed = move_toward(gem_speed, 1.0, delta * 0.8)
			crate_v = move_toward(crate_v, 26.0, delta * 20.0)
			crate_y = maxf(crate_y - crate_v * delta, lens().y + 30.0)
			charge = move_toward(charge, 1.0, delta / Quota.CHARGE_S)
			_quake(delta, 0.6 + charge * 1.6)
			if st >= Quota.CHARGE_S:
				_to("fire")
				firing = 1.0
				flash = 1.0
				_Sfx.play("q_laser", -2.0, 0.8)
				_Sfx.play("q_laser_hum", -6.0, 0.6)
				InputSystem.shake(8.0, 0.6, 18.0)
		"fire":
			crate_y = maxf(crate_y - crate_v * delta, lens().y + 30.0)
			_quake(delta, 3.0)
			_burn(delta)
			if st > 0.45 and not blasted:
				_blast()
			if st > Quota.FIRE_S:
				_to("after")
				firing = 0.0
				charge = 0.0
				mark_on = 0.0
				_Sfx.play("ship_door_close", -14.0, 0.6)
		"after":
			# up into the lens with the last minerals
			crate_v = move_toward(crate_v, 60.0, delta * 60.0)
			crate_y -= crate_v * delta
			arm = move_toward(arm, 0.0, delta / 1.2)
			if _aboard:
				beam_on = move_toward(beam_on, 0.0, delta * 0.6)
			if _all_in() and not _aboard:
				_aboard = true
				_ruin_t = 0.0
				mark("aboard")
				_Sfx.play("clang", -16.0, 0.6)
				# down to the ashes, and held there (#486 notes): a beat, then the words
				_frame(0.0, 70.0 + (top - 53.0) / 2.0, 420.0, 260.0, 2.2)
			if _ruin_t >= 0.0:
				_ruin_t += delta
			if _ruin_t >= Quota.RUIN_BEAT_S and not _done_said:
				_done_said = true
				_said_at = st
				j.say(Quota.COMPLETE, _mouth)
			if _done_said and j.read_out() and not j.speaking() and st > _said_at + 1.0:
				_to("away")
				climb = 6.0
				_Sfx.play("ship_liftoff", -10.0, 0.5)
		"away":
			climb = minf(climb + delta * 50.0, 240.0)
			ship_y -= climb * delta
			lamps_on = move_toward(lamps_on, 0.0, delta * 0.5)
			# still on the ashes; the hauler goes up out of the picture
			if st > 3.8 and j.read_out() and not j.speaking() and _fade_at < 0.0:
				_fade_at = st
				j.fade(1.0, 1.6)
			if _fade_at >= 0.0 and st > _fade_at + 1.8:
				over = true
	night = move_toward(night, 1.0, delta / Quota.NIGHT_S)
	flash = move_toward(flash, 0.0, delta * 1.6)
	wash.material.set_shader_parameter("night", soft(night) * (1.0 - flash * 0.8))
	_place_ship()
	ship.lights("gain", 0.6 + 0.6 * beam_on)
	ship.lights("clock", clock)
	_people(delta)
	_gems(delta)
	_crate_place()
	_debris(delta)
	beam.queue_redraw()
	sweep.queue_redraw()
	fx.queue_redraw()
	ruin.queue_redraw()
	air.tick(delta)
	if randf() < delta * 2.0 and not blasted:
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
	if step == "aim" and not grabbed:
		_grab()


func wants_tap() -> bool:
	return step == "aim" and not grabbed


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
	if not blasted:
		_blast(true)
	# the hauler's song stops with the cut, as it does at the line
	if j != null and is_instance_valid(j.music) and j.music.has_method("vstop"):
		j.music.vstop("hauler", 0.6)


# --- the laser and the dome --------------------------------------------------------------

# Sparks and smoke where it hits.
func _burn(delta: float) -> void:
	var at: Vector2 = target() if not blasted else Vector2(dome.x, dome.y - 4.0)
	for i in int(delta * 90.0) + 1:
		var a: float = rng.randf_range(-PI, 0.0)
		var sp: float = rng.randf_range(40, 160)
		air.add(at + Vector2(rng.randf_range(-8, 8), rng.randf_range(-4, 4)), Vector2(cos(a) * sp, sin(a) * sp), rng.randf_range(0.2, 0.6), [1.0, 2.0][rng.randi() % 2], [Color("fff2c0"), Color("ffb040"), Color("ff5a3c")][rng.randi() % 3])


# The dome goes: a flash, its pieces thrown out, then only the ruin.
func _blast(quiet: bool = false) -> void:
	blasted = true
	mark("blast")
	if dome_node != null and is_instance_valid(dome_node):
		dome_node.visible = false
	if quiet:
		return
	flash = 1.0
	_Sfx.play("q_blast", 0.0, 0.8)
	_Sfx.play("boom", -4.0, 0.6)
	InputSystem.shake(14.0, 1.2, 16.0)
	var cols: Array = [Color("5f6b78"), Color("8a96a3"), Color("343c48"), Color("9fd8f0"), Color("cfeffa"), Color("a8721c")]
	for i in 90:
		var a: float = rng.randf_range(-PI * 0.95, -PI * 0.05)
		var sp: float = rng.randf_range(60, 300)
		debris.append({"p": Vector2(dome.x + rng.randf_range(-foot, foot) * 0.8, dome.y - rng.randf_range(4, top)), "v": Vector2(cos(a) * sp, sin(a) * sp), "s": float(rng.randi_range(1, 4)), "c": cols[rng.randi() % cols.size()], "life": rng.randf_range(1.6, 3.2)})
	for i in 120:
		var a: float = rng.randf_range(-PI, 0.0)
		var sp: float = rng.randf_range(20, 120)
		air.add(Vector2(dome.x + rng.randf_range(-foot, foot), dome.y - rng.randf_range(0, top)), Vector2(cos(a) * sp, sin(a) * sp * 0.6), rng.randf_range(0.5, 1.4), rng.randf_range(2.0, 4.0), [Color("fff2c0"), Color("ffb040"), Color("ff7a3c"), Color("c0442a")][rng.randi() % 4])


func _debris(delta: float) -> void:
	var floor_y: float = dome.y - 1.0
	for i in range(debris.size() - 1, -1, -1):
		var d: Dictionary = debris[i]
		d["life"] -= delta
		var v: Vector2 = d["v"]
		v.y += 380.0 * delta
		var p: Vector2 = d["p"] + v * delta
		if p.y > floor_y:
			p.y = floor_y
			v = Vector2(v.x * 0.4, -absf(v.y) * 0.2)
		d["p"] = p
		d["v"] = v
		if d["life"] <= 0.0:
			debris.remove_at(i)
	if blasted:
		# smoke off the ruin, embers in it
		if rng.randf() < delta * 14.0:
			air.add(Vector2(dome.x + rng.randf_range(-foot, foot) * 0.7, dome.y - rng.randf_range(2, 10)), Vector2(rng.randf_range(-4, 8), -rng.randf_range(8, 22)), rng.randf_range(2.5, 4.5), rng.randf_range(3.0, 5.0), Color(0.16, 0.14, 0.18, 0.55))
		if rng.randf() < delta * 10.0:
			air.add(Vector2(dome.x + rng.randf_range(-foot, foot) * 0.6, dome.y - rng.randf_range(1, 6)), Vector2(rng.randf_range(-6, 6), -rng.randf_range(10, 30)), rng.randf_range(0.4, 1.0), 1.0, Color("ffb040"))


# --- the minerals ------------------------------------------------------------------------

# Out of the dome's floor and up the beam into the lens, faster as they go.
# `more`: on past the run's count, the stream not stopping until "Wait!".
func _release(delta: float, more: bool = false) -> void:
	if sent >= to_send and not more:
		return
	_gem_t += delta
	var per: float = Quota.COLLECT_S / float(to_send)
	while _gem_t > per and (sent < to_send or more):
		_gem_t -= per
		var u: float = minf(1.0, float(sent) / to_send)
		var x: float = dome.x + rng.randf_range(-foot * 0.75, foot * 0.75) * (1.0 - u * 0.3)
		var y: float = dome.y - rng.randf_range(2.0, 10.0)
		var g: Dictionary = gems.add(Vector2(x, y), Vector2(rng.randf_range(-20, 20), -rng.randf_range(30, 70)), pick(mix, rng))
		g["t"] = 0.0
		g["home"] = x - dome.x
		sent += 1


func _gems(delta: float) -> void:
	var lens_p: Vector2 = lens()
	delta *= gem_speed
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
			_plink -= 1.0
			if _plink <= 0.0:
				_plink = 3.0
				j.music.note("plink", rng.randf_range(-2, 9), -14.0)
			if rng.randf() < 0.4:
				air.add(lens_p + Vector2(rng.randf_range(-10, 10), 4), Vector2(rng.randf_range(-12, 12), rng.randf_range(-6, 6)), 0.6, 1.0, Color("fff4d0"))
		i -= 1
	gems.queue_redraw()



# --- the last minerals and the keepers -----------------------------------------------------------

# The last of the run's minerals, out of the dome's floor: one for each keeper
# to grab (the run's finest, side by side across the beam, rows of four), and
# a few more round them.
# They come up out of the floor at the stream's speed and slow to a hover
# (crate_v eases down), the few more below them coming up after.
func _last_minerals() -> void:
	crate_y = dome.y + 4.0 + (pups.size() - 1) / 4 * 34.0
	crate_v = 24.0
	var best: String = mix[-1][0]
	for i in pups.size():
		rides.append({"g": ride_gems.add(Vector2.ZERO, Vector2.ZERO, best), "dx": -15.0 + (i % 4) * 10.0, "dy": -(i / 4) * 34.0, "in": false})
	for i in Quota.LAST_EXTRA:
		rides.append({"g": ride_gems.add(Vector2.ZERO, Vector2.ZERO, pick(mix, rng)), "dx": rng.randf_range(-20, 20), "dy": rng.randf_range(6, 40), "in": false})
	mark("last")


func _crate_rise(delta: float, speed: float) -> void:
	crate_v = move_toward(crate_v, speed, delta * 10.0)
	crate_y = maxf(crate_y - crate_v * delta, lens().y + 60.0)


# Each in the beam, drifting a little; into the lens they go one by one.
func _crate_place() -> void:
	var top: float = lens().y + RIDE_IN
	for i in rides.size():
		var r: Dictionary = rides[i]
		var g: Dictionary = r["g"]
		var y: float = crate_y + float(r["dy"])
		var x: float = dome.x + float(r["dx"]) * clampf((y - top) / 60.0, 0.15, 1.0) + sin(clock * 1.3 + i * 2.1) * 1.0
		g["p"] = Vector2(round(x), round(y))
		# out of the floor (unseen below it), into the lens at the top
		g["a"] = clampf((y - top) / 10.0, 0.0, 1.0) * clampf((dome.y - 2.0 - y) / 6.0, 0.0, 1.0)
		var gone: bool = y <= top
		if i < pups.size():
			# its keeper goes on up into the light after it, fading as it goes
			var p = pups[i]["p"]
			p.modulate.a = clampf((y + p.tall - top) / p.tall, 0.0, 1.0)
			gone = p.modulate.a <= 0.0
			p.visible = not gone
		if not r["in"] and gone:
			r["in"] = true
			if rng.randf() < 0.6:
				air.add(lens() + Vector2(rng.randf_range(-6, 6), 4), Vector2(rng.randf_range(-12, 12), rng.randf_range(-6, 6)), 0.6, 1.0, Color("fff4d0"))
	ride_gems.queue_redraw()


func _all_in() -> bool:
	return not rides.is_empty() and rides.all(func(r): return r["in"])


# Where keeper `i` holds on: under its mineral, arms up.
func _ride_grip(i: int) -> Vector2:
	if i >= rides.size():
		return Vector2(dome.x, crate_y)
	return (rides[i]["g"]["p"] as Vector2) + Vector2(0, 3.0 + pups[i]["p"].tall)


func _people(delta: float) -> void:
	for i in pups.size():
		var d: Dictionary = pups[i]
		var p = d["p"]
		if d["jump"] <= 0.0:
			var u: float = ramp(t, 0.5, 2.6)
			var at: Vector2 = (d["from"] as Vector2).lerp(d["to"], u)
			# the walk's speed from the unrounded path: from the drawn (rounded)
			# position it reads backwards on some frames and the keeper flips
			var was: Vector2 = d.get("at", at)
			d["at"] = at
			p.vel = (at - was) / maxf(delta, 0.001) if u > 0.0 and u < 1.0 else Vector2(0, -20 if step in ["descend", "hang", "beam"] else 0)
			# the laser comes round: they dart one way and the other, no way out
			var pan: float = float(d.get("panic", 0.0))
			if pan > 0.0:
				d["panic"] = pan + delta
				var dx: float = sin(pan * 5.2 + i * 1.7) * 10.0
				at.x = (d["to"] as Vector2).x - 10.0 + dx
				p.vel = Vector2(cos(pan * 5.2 + i * 1.7) * 52.0, -30.0)
			p.position = at.round()
		else:
			# up to its mineral, then hanging on under it
			d["jump"] += delta
			var goal: Vector2 = _ride_grip(i)
			var k: float = clampf(d["jump"] / 0.9, 0.0, 1.0)
			var at: Vector2 = (d["to"] as Vector2).lerp(goal, soft(k)) + Vector2(0, -sin(k * PI) * 14.0)
			p.vel = Vector2((goal.x - p.position.x) * 3.0, -40.0)
			p.position = at.round()
			p.hover = 1.0 - k
		p.tick(delta)


# --- drawing -------------------------------------------------------------------------------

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
			if s.step in ["beam", "collected", "aim", "rise", "fire"]:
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


# The thrusters' fire, the laser turret and its mark, the laser, the debris,
# the flash.
class _Fx extends Node2D:
	var s

	func _draw() -> void:
		var o: Vector2 = s.ship.position
		# thrusters: they burn harder going up
		var hot: float = 0.35 + (0.65 if s.step in ["descend", "away"] else 0.0) + s.climb / 300.0
		for th: Vector2 in s.THRUST:
			var at: Vector2 = o + th
			for i in 10:
				var u: float = i / 10.0
				var w: float = lerpf(40.0, 14.0, u) * (0.9 + 0.1 * sin(s.clock * 30.0 + i))
				draw_rect(Rect2(round(at.x - w / 2.0), round(at.y + 1 + i * 3), round(w), 3), Color(0.62, 0.91, 1.0, hot * 0.22 * (1.0 - u)))
		# the turret: a mount, an arm coming down, the barrel turned to the dome
		if s.arm > 0.0:
			var m0: Vector2 = (o + s.TURRET).round()
			var mz: Vector2 = s.muzzle().round()
			draw_rect(Rect2(m0.x - 9, m0.y - 2, 18, 6), Color("1d232d"))
			draw_rect(Rect2(m0.x - 9, m0.y - 2, 18, 1), Color("5f6b78"))
			draw_rect(Rect2(m0.x - 3, m0.y + 4, 6, mz.y - m0.y - 8), Color("262d39"))
			draw_rect(Rect2(m0.x - 3, m0.y + 4, 1, mz.y - m0.y - 8), Color("46505e"))
			var aim: Vector2 = (s.target() - mz).normalized()
			var side := Vector2(-aim.y, aim.x)
			var pts := PackedVector2Array([mz - aim * 6 + side * 5, mz + aim * 10 + side * 3, mz + aim * 10 - side * 3, mz - aim * 6 - side * 5])
			draw_colored_polygon(pts, Color("343c48"))
			draw_rect(Rect2(mz.x - 6, mz.y - 6, 12, 9), Color("151a22"))
			draw_rect(Rect2(mz.x - 6, mz.y - 6, 12, 2), Color("f2b632"))
			# the glow at its end, growing as it charges
			var tip: Vector2 = mz + aim * 10.0
			if s.charge > 0.0:
				var pulse: float = 0.75 + 0.25 * sin(s.clock * (8.0 + s.charge * 30.0))
				for r: Array in [[9.0, 0.12], [6.0, 0.25], [3.0, 0.6], [1.5, 1.0]]:
					var rr: float = r[0] * (0.4 + s.charge)
					draw_circle(tip, rr, Color(1.0, 0.35 + 0.5 * (1.0 if r[1] > 0.5 else 0.0), 0.25, r[1] * s.charge * pulse))
			# the aiming mark on the glass: a red dot and its line
			if s.mark_on > 0.0 and s.firing <= 0.0 and not s.blasted:
				var tg: Vector2 = s.target() + Vector2(sin(s.clock * 3.1) * 2.0, cos(s.clock * 2.3) * 1.0)
				var steps: int = int(tip.distance_to(tg) / 4.0)
				for k in steps:
					if k % 2 == 0:
						var q: Vector2 = tip.lerp(tg, float(k) / steps)
						draw_rect(Rect2(q.round(), Vector2.ONE), Color(1.0, 0.2, 0.15, 0.45 * s.mark_on))
				var b: float = 0.6 + 0.4 * sin(s.clock * 10.0)
				draw_rect(Rect2(tg.round() - Vector2(2, 2), Vector2(5, 5)), Color(1.0, 0.15, 0.1, 0.3 * s.mark_on))
				draw_rect(Rect2(tg.round() - Vector2(1, 1), Vector2(3, 3)), Color(1.0, 0.3, 0.2, b * s.mark_on))
			# the laser
			if s.firing > 0.0:
				var to: Vector2 = s.target() if not s.blasted else Vector2(s.dome.x, s.dome.y - 2.0)
				var wob: float = 1.0 + 0.15 * sin(s.clock * 60.0)
				for band: Array in [[26.0, Color(1.0, 0.18, 0.12, 0.18)], [16.0, Color(1.0, 0.35, 0.18, 0.45)], [9.0, Color(1.0, 0.75, 0.45, 0.85)], [4.0, Color(1.0, 0.98, 0.9, 1.0)]]:
					draw_line(tip, to, band[1], band[0] * wob)
				for r: Array in [[30.0, 0.12], [18.0, 0.3], [9.0, 0.8]]:
					draw_circle(to, r[0] * wob, Color(1.0, 0.8, 0.55, r[1]))
		# the dome's pieces
		for d: Dictionary in s.debris:
			var a: float = clampf(d["life"] / 0.6, 0.0, 1.0)
			var c: Color = d["c"]
			draw_rect(Rect2((d["p"] as Vector2).round(), Vector2(d["s"], d["s"])), Color(c.r, c.g, c.b, a))
		# the flash
		if s.flash > 0.0:
			var at: Vector2 = Vector2(s.dome.x, s.dome.y - s.top * 0.4)
			draw_circle(at, 40.0 + 200.0 * (1.0 - s.flash), Color(1.0, 0.92, 0.75, 0.25 * s.flash))
			draw_circle(at, 20.0 + 90.0 * (1.0 - s.flash), Color(1.0, 0.97, 0.9, 0.6 * s.flash))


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


# Where the dome stood: a scorched mound, burning low.
class _Ruin extends Node2D:
	var s

	func _draw() -> void:
		if not s.blasted:
			return
		var x0: float = s.dome.x
		var y0: float = s.dome.y
		var w: float = s.foot
		# the scorched ground
		for i in range(-int(w * 1.6), int(w * 1.6), 2):
			var u: float = absf(i) / (w * 1.6)
			draw_rect(Rect2(x0 + i, y0 - 2.0, 2, 3), Color(0.05, 0.04, 0.05, 0.85 * (1.0 - u * u)))
		# the stumps of the frame, black and glowing at the cuts
		var r := RandomNumberGenerator.new()
		r.seed = 4861
		var x: float = -w * 0.95
		while x < w * 0.95:
			var h: float = r.randf_range(3.0, 14.0) * (1.0 - absf(x) / w * 0.6)
			var ww: float = r.randf_range(3.0, 8.0)
			draw_rect(Rect2(round(x0 + x), round(y0 - h), round(ww), round(h)), Color("151a22"))
			draw_rect(Rect2(round(x0 + x), round(y0 - h), round(ww), 1), Color("343c48"))
			var glow: float = 0.55 + 0.45 * sin(s.clock * 2.0 + x)
			draw_rect(Rect2(round(x0 + x), round(y0 - h), round(ww), 1), Color(1.0, 0.45, 0.2, 0.6 * glow))
			x += ww + r.randf_range(1.0, 7.0)
		# low flames
		for k in 9:
			var fx_: float = x0 + (k - 4) * w * 0.2 + sin(k * 7.3) * 6.0
			var fh: float = 4.0 + 3.0 * sin(s.clock * (6.0 + k) + k)
			draw_rect(Rect2(round(fx_), round(y0 - 3.0 - fh), 2, round(fh)), Color(1.0, 0.55, 0.2, 0.8))
			draw_rect(Rect2(round(fx_), round(y0 - 3.0 - fh * 0.5), 2, round(fh * 0.5)), Color(1.0, 0.9, 0.6, 0.9))

