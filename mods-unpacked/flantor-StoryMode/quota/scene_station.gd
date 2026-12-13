extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# The station (#486): aboard Deployment Satellite HS-01, walked left to
# right. Nobody is left aboard; the machine runs on.
#
#   receiving  the crate comes in from the dock on the belt, the team on it,
#              under the company's mining music from a broken speaker
#   cloning    four tanks, one of each keeper, built from the bottom up (the
#              signs give how far: Quota.TANKS); what is built floats in the
#              liquid, the rest is a hologram; each tank hums its keeper's own
#              theme under the liquid, louder as the keeper passes; the
#              scientists' bones round the tanks
#   deployment the arm on its rail, the cradle with its empty pod, the hatch
#   bridge     the planet in the window, the crew dead at the helm, and the
#              system console: the use key replays the most recent logs
#              (quota/log_terminal.gd)
#
# Once the logs are closed: the alarm, the music dies, a hatch opens in the
# ceiling and the cleanup drone comes down on its cable, looks the keepers
# over, and its laser unmakes them one by one, top to bottom, the way the
# tanks make them (clone.gdshader run backwards). It goes back up; the room
# is empty. On black, the system writes the last lines (Quota.AFTER_LOGS).
# Player one walks (online the leader's walk comes from quota_director.gd);
# "logs" and "close" go to the other games. Art: art/tools/quota/station.py
# (its constants are mirrored here).

const LogTerminal = preload("res://mods-unpacked/flantor-StoryMode/quota/log_terminal.gd")
const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow
const PACT_ART := "res://mods-unpacked/flantor-StoryMode/art/pact/"

const W := 1500.0
const GY := 214.0
const TANK_X: Array = [430.0, 550.0, 670.0, 790.0]
const INNER := Vector2(36, 84)          # the glass's inside, from (x - 18, GLASS_Y)
const GLASS_Y := 100.0
const SIGN_Y := 58.0
const CRADLE_X := 900.0
const HATCH := Vector2(876, 924)        # the hole in the floor
const RAIL_Y := 30.0
const PARK_X := 900.0                   # the arm's carriage, at rest
const WIN := Rect2(1040, 34, 360, 116)
const TERM_X := 1452.0
const TERM_SCREEN := Rect2(1438, 146, 30, 22)
const STAND_X := 1426.0                 # where the keeper stands to use it
const PA := Vector2(232, 50)
const DOCK := Vector2(44, 150)
const BELT_TOP := 203.0
const CRATE := Vector2(30, 20)
const CRATE_FROM := 64.0
const CRATE_TO := 252.0
const BELT_S := 3.4
const SPEED := 50.0
const POD := Vector2(40, 40)
const POD_FEET := 34.0                  # its legs' foot, from its top
const GLOBE := 760.0
const LIQUID_HOLO := Color(0.45, 0.95, 1.0)
const READY := Color("6aff8a")
const SIGN_COL := Color("7fe0ff")

var back
var main
var world: Node2D
var win_clip: Control
var stars: Stars
var globe: ColorRect
var gm: ShaderMaterial
var under: Node2D                       # behind the clones: the cables
var clones: Node2D
var over_: Node2D                       # in front of the clones: the beams, the signs
var pod
var folk: Node2D
var fx: Node2D
var air: Motes
var team: Array = []
var tx: Array = []
var hop: Array = []                     # each keeper's hop off the crate, 0..1
var apart: float = 16.0
var tanks: Array = []                   # {"kind", "pct", "x", "group", "p", "mat", "back", "front", "h", "feet", "lift"}
var step: String = "arrive"             # arrive, walk, logs, drone, after
var st: float = 0.0
var kx: float = CRATE_TO + 34.0
var kv: float = 0.0
var cam: float = 0.0
var crate_x: float = CRATE_FROM
var iris: float = 1.0                   # the dock's hatch closing behind the crate
var idle: float = 0.0
var walked: float = 0.0
var term = null                         # log_terminal.gd while open
var at_console: bool = false
var still: float = 0.0                  # since the keeper last moved
var shake: float = 0.0
# the deployment room, at rest
var arm_x: float = PARK_X
var claw_y: float = RAIL_Y + 10.0
# the cleanup drone
var drone: Node2D
var lid: float = 0.0                    # the ceiling's hatch, open 0..1
var red: float = 0.0                    # the alarm's light
var dead: Array = []                    # per keeper: {"g": CanvasGroup, "m": ShaderMaterial, "t": since hit, "x", "h"}
var scorch: Array = []                  # floor marks: x
var after_term = null                   # the last lines, on black
var close: bool = false                 # cut in close on the drone
var rng := RandomNumberGenerator.new()
var _said: Dictionary = {}              # one-shots of the deployment
var _spark_t: float = 0.0


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 1.4)
	j.set_view(240.0)
	V = j.view()
	rng.seed = 23113
	var bg := ColorRect.new()
	bg.color = Color("020306")
	bg.size = V
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	_space()
	back = layer("st_back", false, world)
	main = layer("st_main", false, world)
	main.lights("wave", 2.0)
	main.lights("blink", 1.0)
	_glows()
	under = _Under.new()
	under.s = self
	world.add_child(under)
	clones = Node2D.new()
	world.add_child(clones)
	over_ = _Over.new()
	over_.s = self
	world.add_child(over_)
	_tanks()
	pod = _Layer.make("pod", V.x, false, PACT_ART)
	world.add_child(pod)
	pod.position = Vector2(CRADLE_X - POD.x / 2.0, GY - POD_FEET)
	folk = Node2D.new()
	world.add_child(folk)
	team = troupe(folk)
	apart = 16.0 if team.size() <= 4 else 12.0
	for i in team.size():
		tx.append(crate_x)
		hop.append(0.0)
		team[i].hover = 0.0
	drone = _Drone.new()
	drone.s = self
	drone.visible = false
	world.add_child(drone)
	fx = _Fx.new()
	fx.s = self
	world.add_child(fx)
	air = motes(world, 500)
	_music_in()
	_Sfx.play("q_servo", -20.0, 0.7)
	mark("arrive")
	_place(0.0)


# The bridge's window: the stars and the planet, lamps out (only the pact's
# ending lights them).
func _space() -> void:
	win_clip = Control.new()
	win_clip.clip_contents = true
	win_clip.position = WIN.position
	win_clip.size = WIN.size
	win_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(win_clip)
	var sky := ColorRect.new()
	sky.color = Color("04040c")
	sky.size = WIN.size
	win_clip.add_child(sky)
	stars = Stars.new()
	stars.size = Vector2(WIN.size.x + 160.0, WIN.size.y)
	stars.seed_ = 486
	stars.count = 150
	win_clip.add_child(stars)
	globe = ColorRect.new()
	globe.size = Vector2(GLOBE, GLOBE)
	gm = ShaderMaterial.new()
	gm.shader = load(SH + "globe.gdshader")
	gm.set_shader_parameter("land", _Assets.tex(PACT_ART + "globe.png"))
	gm.set_shader_parameter("lamps", _Assets.tex(PACT_ART + "globe_l.png"))
	gm.set_shader_parameter("size", GLOBE)
	gm.set_shader_parameter("wave", 0.0)
	gm.set_shader_parameter("gold", 0.0)
	globe.material = gm
	win_clip.add_child(globe)


# The tanks' light on the wall and the floor.
func _glows() -> void:
	for x: float in TANK_X:
		var w := glow_at(Vector2(110, 150), Color(0.20, 0.80, 0.66), 0.20)
		w.position = Vector2(x - 55.0, 64.0)
		world.add_child(w)
		var f := glow_at(Vector2(120, 30), Color(0.25, 0.90, 0.72), 0.45)
		f.position = Vector2(x - 60.0, GY - 13.0)
		world.add_child(f)
	var r := glow_at(Vector2(70, 50), Color(1.0, 0.25, 0.18), 0.22)
	r.position = Vector2(CRADLE_X - 35.0, GY - 40.0)
	world.add_child(r)


# Which clone is in which tank. The next keeper is the last; with
# NEXT_IS_PLAYER a copy of the leading player's own keeper, its kind swapped
# into that place.
func _tanks() -> void:
	var kinds: Array = []
	var pcts: Array = []
	for t_: Array in Quota.TANKS:
		kinds.append(t_[0])
		pcts.append(float(t_[1]) / 100.0)
	var mine: Dictionary = j.cast[0] if not j.cast.is_empty() else _Puppet.spec_named(kinds[-1])
	if Quota.NEXT_IS_PLAYER:
		var at: int = kinds.find(mine["kind"])
		if at >= 0 and at != kinds.size() - 1:
			kinds[at] = kinds[-1]
			kinds[-1] = mine["kind"]
	for i in kinds.size():
		var spec: Dictionary = mine if i == kinds.size() - 1 and Quota.NEXT_IS_PLAYER else _Puppet.spec_named(kinds[i], 0)
		var x: float = TANK_X[i]
		var b := ColorRect.new()
		b.size = INNER
		b.position = Vector2(x - INNER.x / 2.0, GLASS_Y)
		b.material = _tank_mat(false, i)
		world.add_child(b)
		world.move_child(b, under.get_index())
		var g := CanvasGroup.new()
		g.fit_margin = 4.0
		var gmat := ShaderMaterial.new()
		gmat.shader = load(QSH + "clone.gdshader")
		gmat.set_shader_parameter("seed", float(i) * 3.7)
		gmat.set_shader_parameter("view_h", V.y)
		gmat.set_shader_parameter("view_w", V.x)
		g.material = gmat
		clones.add_child(g)
		var p = _Puppet.of(spec)
		p.hover = 0.0
		p.spr.speed_scale = 0.45
		g.add_child(p)
		var h: float = p.tall - (3.0 if p.flies else 0.0)
		var fr := ColorRect.new()
		fr.size = INNER
		fr.position = b.position
		fr.material = _tank_mat(true, i)
		world.add_child(fr)
		world.move_child(fr, over_.get_index())
		tanks.append({"kind": kinds[i], "pct": pcts[i], "x": x, "group": g, "p": p, "mat": gmat, "back": b, "front": fr, "h": h,
			"feet": GLASS_Y + INNER.y * 0.5 + h * 0.5, "level": 3.0, "flash": 0.0, "stir": 0.0})


func _tank_mat(front: bool, i: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(QSH + "tank.gdshader")
	m.set_shader_parameter("px", INNER)
	m.set_shader_parameter("front", front)
	m.set_shader_parameter("seed", float(i) * 1.37 + 0.2)
	m.set_shader_parameter("level", 3.0)
	return m


func walking() -> bool:
	return step == "walk"


func tick(delta: float) -> void:
	_advance(delta, "")
	st += delta
	match step:
		"arrive":
			_arrive(delta)
		"walk":
			_walk(delta)
		"logs":
			_logs(delta)
		"drone":
			_drone(delta)
		"after":
			_after(delta)
	_clones(delta)
	_place(delta)
	_sound()
	air.tick(delta)
	under.queue_redraw()
	over_.queue_redraw()
	fx.queue_redraw()


func _to(s: String) -> void:
	step = s
	st = 0.0
	mark(s)


# --- receiving -------------------------------------------------------------------------------

func _arrive(delta: float) -> void:
	crate_x = lerpf(CRATE_FROM, CRATE_TO, soft(clampf(st / BELT_S, 0.0, 1.0)))
	iris = clampf(1.0 - st / 1.4, 0.0, 1.0)
	if st >= BELT_S and not _said.has("stop"):
		_said["stop"] = true
		_Sfx.play("clang", -12.0, 0.7)
	for i in team.size():
		hop[i] = clampf((st - BELT_S - 0.3 - i * 0.14) / 0.55, 0.0, 1.0)
	if st > BELT_S + 0.95 + team.size() * 0.14:
		kx = CRATE_TO + 34.0
		_to("walk")


# --- the walk -------------------------------------------------------------------------------

func _walk(delta: float) -> void:
	var d: float = j.walk_dir()
	if d != 0.0:
		idle = 0.0
	else:
		idle += delta
		if idle > Quota.IDLE_WALK_S and not at_console:
			d = 1.0
	var x0: float = kx
	if j.leader:
		kv = move_toward(kv, d * SPEED, 200.0 * delta)
		kx = clampf(kx + kv * delta, CRATE_TO + 24.0, STAND_X)
	elif j.led_x >= 0.0:
		kx = lerpf(kx, j.led_x, 1.0 - exp(-delta * 9.0))
		kv = lerpf(kv, clampf((kx - x0) / maxf(delta, 0.001), -SPEED, SPEED), 1.0 - exp(-delta * 10.0))
	walked += absf(kx - x0)
	if kx == x0 and j.leader:
		kv = 0.0
	var was: bool = at_console
	at_console = kx > STAND_X - 40.0
	if at_console and not was:
		mark("console")
	# standing there (or pushing on past it): the logs play by themselves
	still = still + delta if absf(kx - x0) < 0.01 else 0.0
	if at_console:
		j.hint = Quota.LOGS_HINT
		if still > Quota.LOGS_IDLE_S and j.leader:
			_open_logs()
	else:
		j.hint = Quota.WALK_HINT if walked < 40.0 and st > 1.2 else ""
	# what is passed, for playtests
	for i in tanks.size():
		var id: String = "tank_%d" % i
		if not _said.has(id) and kx > float(tanks[i]["x"]) - 30.0:
			_said[id] = true
			mark(id)
	if not _said.has("bridge") and kx > WIN.position.x:
		_said["bridge"] = true
		mark("bridge")


func wants_tap() -> bool:
	return true


func tap() -> void:
	match step:
		"walk":
			if at_console:
				_open_logs()
		"logs":
			if term != null and term.finished():
				_close_logs()
			elif term != null:
				term.hurry()


func follow(what: String, _data: Array) -> void:
	match what:
		"logs":
			if step in ["arrive", "walk"]:
				kx = STAND_X
				_open_logs()
		"close":
			if step == "logs":
				_close_logs()


# --- the logs ---------------------------------------------------------------------------------

func _open_logs() -> void:
	if step == "logs" or term != null:
		return
	_to("logs")
	kv = 0.0
	j.hint = ""
	term = LogTerminal.new()
	term.setup(j, Quota.log_lines(_waves(), maxi(1, j.cast.size())))
	j.add_child(term)
	j.move_child(term, j.hud.get_index())
	j.lead("logs")


func _waves() -> int:
	return int(Data.ofOr("team1.monsters.cycle", 1))


func _logs(delta: float) -> void:
	kv = 0.0
	kx = move_toward(kx, STAND_X, 30.0 * delta)
	if term == null:
		return
	term.tick(delta)
	if term.finished():
		if not _said.has("logs_read"):
			_said["logs_read"] = true
			mark("logs_read")
		j.hint = Quota.CLOSE_HINT
		if term.idle > Quota.CLOSE_IDLE_S and j.leader:
			_close_logs()


func _close_logs() -> void:
	if step != "logs":
		return
	j.hint = ""
	if term != null:
		term.close()
	j.lead("close")
	_to("drone")
	_said.clear()
	_said["bridge"] = true


# --- the cleanup drone ------------------------------------------------------------------------

const HATCH_X := 1398.0                 # the ceiling's hatch, over the keepers
const CEIL_Y := 14.0
const HANG := Vector2(1398, 124)        # where the drone hangs to look and shoot


func _drone(delta: float) -> void:
	if term != null:
		term.tick(delta)
		if term.gone():
			term.queue_free()
			term = null
	var t_down: float = Quota.DRONE_ALARM_S
	var t_scan: float = t_down + 0.5 + Quota.DRONE_DOWN_S
	var t_charge: float = t_scan + Quota.DRONE_SCAN_S
	var t_fire: float = t_charge + Quota.DRONE_CHARGE_S
	var n: int = team.size()
	var t_done: float = t_fire + Quota.DRONE_ZAP_S + 0.55 * (n - 1)
	# the alarm; the music dies
	red = move_toward(red, 1.0 if st < t_fire + Quota.DRONE_ZAP_S else 0.35, delta * 1.5)
	if _once("alarm", 0.35):
		_Sfx.play("q_alarm", 2.0, 0.8)
		mark("alarm")
		var m = j.music
		if m.has_method("vplay"):
			m.vtape("pa", 2.2)
			for i in tanks.size():
				m.vstop("tank%d" % i, 1.6)
	if _once("alarm2", 1.15):
		_Sfx.play("q_alarm", 2.0, 0.8)
	# the hatch, and down it comes on its cable
	if st > t_down:
		lid = move_toward(lid, 1.0, delta * 2.5)
		if _once("hatch", t_down):
			_Sfx.play("q_drone", -12.0, 0.8)
	if st > t_down + 0.5:
		drone.visible = true
		var u: float = clampf((st - t_down - 0.5) / Quota.DRONE_DOWN_S, 0.0, 1.0)
		# falls fast, brakes, bobs once on the cable
		var e: float = 1.0 - pow(1.0 - u, 3.0)
		var bob: float = sin(clampf((u - 0.7) / 0.3, 0.0, 1.0) * PI) * 4.0
		drone.at = Vector2(HANG.x, lerpf(CEIL_Y - 10.0, HANG.y, e) + bob)
		if _once("down", t_down + 0.5):
			_Sfx.play("q_servo", -16.0, 1.4)
			mark("drone")
	# cut in close as it comes to a stop; it looks them over
	if _once("close", t_scan - 0.35):
		close = true
		mark("close")
	drone.look = _aim(0)
	if st > t_scan and st < t_charge:
		drone.scan = (st - t_scan) / Quota.DRONE_SCAN_S
		if _once("scan", t_scan) or _once("scan2", t_scan + Quota.DRONE_SCAN_S * 0.5):
			_Sfx.play("pact_beep", -14.0, 0.7)
	else:
		drone.scan = -1.0
	if _once("scanned", t_scan + Quota.DRONE_SCAN_S * 0.2):
		mark("scan")
	# the charge
	if st > t_charge and st < t_fire:
		drone.charge = (st - t_charge) / Quota.DRONE_CHARGE_S
		if _once("charge", t_charge):
			_Sfx.play("q_charge", -14.0, 0.9)
		if rng.randf() < delta * 50.0:
			var a: float = rng.randf() * TAU
			var eye: Vector2 = drone.eye()
			air.add(eye + Vector2(cos(a), sin(a)) * rng.randf_range(10, 18), -Vector2(cos(a), sin(a)) * rng.randf_range(16, 30), 0.4, 1.0, [Color("ff5a3c"), Color("ffd0a0")][rng.randi() % 2])
	# the beam: each keeper in turn, nearest the console first
	drone.firing = -1
	for i in n:
		var t0: float = t_fire + 0.55 * i
		if st >= t0 and st < t0 + Quota.DRONE_ZAP_S:
			drone.firing = i
			drone.charge = 1.0
		if _once("zap%d" % i, t0):
			_unmake(i)
	for d: Dictionary in dead:
		d["t"] += delta
		var k: float = clampf(d["t"] / (Quota.DRONE_ZAP_S * 0.85), 0.0, 1.0)
		var top: float = GY - float(d["h"]) - 1.0
		d["cut"] = lerpf(top, GY + 1.0, k * k * (3.0 - 2.0 * k))
		# the shader counts in the view's pixels: through the close shot's scale
		d["m"].set_shader_parameter("cut", round(world.position.y + d["cut"] * world.scale.y))
		d["m"].set_shader_parameter("clock", clock)
		# the outline of what was there lingers, then goes
		d["m"].set_shader_parameter("ghost", clampf(1.0 - (d["t"] - Quota.DRONE_ZAP_S) / 1.4, 0.0, 1.0) * 0.8)
		if k < 1.0 and rng.randf() < delta * 70.0:
			air.add(Vector2(d["x"] + rng.randf_range(-6, 6), d["cut"]), Vector2(rng.randf_range(-24, 24), -rng.randf_range(10, 40)), rng.randf_range(0.4, 1.1), 1.0, [Color("ffd08a"), Color("ff7a40"), Color("fff4e0")][rng.randi() % 3])
		if d["t"] > Quota.DRONE_ZAP_S and rng.randf() < delta * 6.0:
			air.add(Vector2(d["x"] + rng.randf_range(-5, 5), GY - 2.0), Vector2(rng.randf_range(-3, 3), -rng.randf_range(6, 14)), rng.randf_range(1.2, 2.2), 1.0, Color(0.55, 0.55, 0.6, 0.5))
	if drone.firing >= 0:
		drone.charge = 1.0
	elif st >= t_fire:
		drone.charge = move_toward(drone.charge, 0.0, delta * 2.0)
	# it goes back up; the room, empty
	if st > t_done + 0.8:
		var u2: float = clampf((st - t_done - 0.8) / 1.8, 0.0, 1.0)
		drone.at.y = lerpf(HANG.y, CEIL_Y - 12.0, u2 * u2)
		if _once("up", t_done + 0.8):
			_Sfx.play("q_servo", -18.0, 1.2)
			mark("gone")
		if u2 >= 1.0:
			drone.visible = false
			lid = move_toward(lid, 0.0, delta * 2.0)
	if _once("black", t_done + Quota.DRONE_AFTER_S):
		j.fade(1.0, 1.8)
	if st > t_done + Quota.DRONE_AFTER_S + 2.0:
		_to("after")
	drone.queue_redraw()


# Where the drone aims at keeper `i`: its chest.
func _aim(i: int) -> Vector2:
	if i >= team.size():
		return Vector2(STAND_X, GY - 10.0)
	return Vector2(round(tx[i]), GY - 10.0)


# Keeper `i` hit: from now on drawn through the clone shader, its line coming
# down from the head.
func _unmake(i: int) -> void:
	var p = team[i]
	var g := CanvasGroup.new()
	g.fit_margin = 4.0
	var m := ShaderMaterial.new()
	m.shader = load(QSH + "clone.gdshader")
	m.set_shader_parameter("view_h", V.y)
	m.set_shader_parameter("view_w", V.x)
	m.set_shader_parameter("wet", 0.0)
	m.set_shader_parameter("seed", 9.0 + i)
	m.set_shader_parameter("line_col", Color("ffe2b0"))
	m.set_shader_parameter("holo", Color("ff8a5c"))
	m.set_shader_parameter("cut", round(world.position.y + (GY - p.tall - 1.0) * world.scale.y))
	g.material = m
	folk.add_child(g)
	p.reparent(g)
	dead.append({"g": g, "m": m, "t": 0.0, "x": tx[i], "h": p.tall, "cut": GY - p.tall})
	scorch.append(tx[i])
	shake = 2.5
	_Sfx.play("q_laser", -10.0, 1.3)
	_Sfx.play("q_unmake", -12.0, 0.9)
	mark("zap%d" % i)


# On black: the system's last word, then on to the pod.
func _after(delta: float) -> void:
	if Quota.AFTER_LOGS.is_empty():
		over = true
		return
	if after_term == null and not _said.has("after"):
		_said["after"] = true
		after_term = LogTerminal.new()
		after_term.setup(j, Quota.log_lines(_waves(), maxi(1, team.size()), Quota.AFTER_LOGS), true)
		j.add_child(after_term)
		j.move_child(after_term, j.hud.get_index())
		mark("after_logs")
	if after_term == null:
		return
	after_term.tick(delta)
	if after_term.finished() and after_term.idle > 2.4:
		after_term.close()
	if after_term.gone():
		after_term.queue_free()
		after_term = null
		over = true


func _once(id: String, at: float) -> bool:
	if st >= at and not _said.has(id):
		_said[id] = true
		return true
	return false


# --- the clones --------------------------------------------------------------------------

func _clones(delta: float) -> void:
	for i in tanks.size():
		var k: Dictionary = tanks[i]
		var g: CanvasGroup = k["group"]
		var bob: float = 0.0
		bob = round(sin(clock * 0.7 + i * 1.9) * 1.5)
		var feet: float = k["feet"] + bob
		g.position = Vector2(round(k["x"]), round(feet))
		k["p"].vel = Vector2.ZERO
		k["p"].tick(delta)
		var m: ShaderMaterial = k["mat"]
		m.set_shader_parameter("cut", round(feet - k["h"] * float(k["pct"])))
		m.set_shader_parameter("clock", clock)
		m.set_shader_parameter("wet", 0.35 * (1.0 - clampf((float(k["level"]) - 3.0) / 60.0, 0.0, 1.0)))
		for r: ColorRect in [k["back"], k["front"]]:
			var tm: ShaderMaterial = r.material
			tm.set_shader_parameter("halo_y", feet - k["h"] * 0.5 - r.position.y)
			tm.set_shader_parameter("clock", clock + i * 3.1)
			tm.set_shader_parameter("level", k["level"])
			tm.set_shader_parameter("flash", k["flash"])
			tm.set_shader_parameter("stir", k["stir"])
		# sparks off the build line
		if float(k["pct"]) < 1.0:
			_spark_t -= delta
			if _spark_t <= 0.0:
				_spark_t = 0.09
				var tk: Dictionary = tanks[rng.randi() % tanks.size()]
				if float(tk["pct"]) < 1.0:
					var cy: float = tk["feet"] - tk["h"] * tk["pct"]
					air.add(Vector2(tk["x"] + rng.randf_range(-6, 6), cy), Vector2(rng.randf_range(-8, 8), -rng.randf_range(2, 10)), rng.randf_range(0.2, 0.5), 1.0, [LIQUID_HOLO, Color("e8fff6")][rng.randi() % 2])


# Where a tank's build line is now, in the scene.
func cut_of(k: Dictionary) -> float:
	return round(float(k["feet"]) - float(k["h"]) * float(k["pct"]))


# --- the place moving round them ------------------------------------------------------------

func _place(delta: float) -> void:
	var goal: float = clampf(kx - V.x * 0.4 + clampf(kv * 0.4, -20.0, 30.0), 0.0, W - V.x)
	match step:
		"arrive":
			goal = 0.0
		"logs":
			goal = W - V.x
		"drone", "after":
			goal = W - V.x
	var rate: float = 1.8
	cam = goal if delta <= 0.0 else lerpf(cam, goal, 1.0 - exp(-delta * rate))
	shake = maxf(0.0, shake - delta * 5.0)
	var sh := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake if shake > 0.05 else Vector2.ZERO
	if close:
		# the close shot on the drone and the keepers, twice the size
		var f := Vector2(minf(HANG.x + 4.0, W - V.x / 4.0), 162.0)
		world.scale = Vector2(2, 2)
		world.position = (V / 2.0 - f * 2.0 + sh * 2.0).round()
	else:
		world.scale = Vector2.ONE
		world.position = (Vector2(-cam, 0) + sh).round()
	# the space outside moves slower than the ship
	var par: float = (cam - (W - V.x)) * 0.82
	stars.position = Vector2(round(-80.0 + par * 0.25), 0)
	globe.position = Vector2(round(WIN.size.x * 0.55 - GLOBE / 2.0 + par * 0.6), round(WIN.size.y * 0.5 - 28.0))
	gm.set_shader_parameter("turn", 0.62 + clock * 0.0015)
	gm.set_shader_parameter("clock", clock)
	stars.dim = 1.0
	_team(delta)
	main.lights("near_x", kx)
	main.lights("near_gain", 0.25)
	pod.position = Vector2(CRADLE_X - POD.x / 2.0, GY - POD_FEET)


func _team(delta: float) -> void:
	var near_tank: float = 0.0
	for x: float in TANK_X:
		near_tank = maxf(near_tank, clampf(1.0 - absf(kx - x) / 70.0, 0.0, 1.0))
	folk.modulate = Color(0.86, 0.88, 0.94).lerp(Color(0.80, 1.0, 0.95), near_tank * 0.8)
	for i in team.size():
		var p = team[i]
		var x0: float = tx[i]
		var y: float = GY
		if step == "arrive":
			var on := Vector2(crate_x - 6.0 + (i % 3) * 6.0, BELT_TOP - CRATE.y - (i / 3) * 3.0)
			var off := Vector2(CRATE_TO + 34.0 - i * apart, GY)
			var h: float = soft(hop[i])
			var at: Vector2 = on.lerp(off, h) + Vector2(0, -sin(hop[i] * PI) * 14.0)
			tx[i] = at.x
			y = at.y
			p.vel = Vector2(40.0 if hop[i] > 0.0 and hop[i] < 1.0 else 0.0, 0.0)
		elif i == 0:
			tx[0] = kx
			p.vel = Vector2(kv, 0)
		else:
			var gap: float = tx[i - 1] - tx[i]
			if absf(gap) > apart:
				tx[i] = tx[i - 1] - signf(gap) * apart
			elif absf(kv) < 4.0 and absf(gap) < apart - 1.0:
				tx[i] -= (1.0 if gap >= 0.0 else -1.0) * 26.0 * delta
			tx[i] = maxf(tx[i], CRATE_TO + 10.0)
			p.vel = Vector2(clampf((tx[i] - x0) / maxf(delta, 0.001), -SPEED, SPEED), 0)
		if step in ["logs", "drone", "after"]:
			p.vel = Vector2.ZERO
		p.position = Vector2(round(tx[i]), round(y))
		p.tick(delta)


# --- the music ------------------------------------------------------------------------------

# The company's mining music from the bay's speaker; each tank's keeper's own
# theme under its liquid. All four start together and stay in step.
func _music_in() -> void:
	var m = j.music
	m.play("", 0.0, 0.0, 1.5)
	if not m.has_method("vplay"):
		return
	# from the dock on, the song plays on: the hull's muffle gives way to the speaker
	if m.vhas("pa"):
		for key: String in m.PA_FX:
			m.vset("pa", key, m.PA_FX[key], 2.5)
	else:
		var o: Dictionary = m.PA_FX.duplicate()
		o.merge({"db": -60.0, "room": 0.55, "damp": 0.4})
		m.vplay("pa", m.PA_SONG, o)
	for i in tanks.size():
		var kind: String = tanks[i]["kind"]
		m.vplay("tank%d" % i, m.TITLE_LOOP.get(kind, m.TITLE_LOOP["keeper1"]), {"db": -60.0, "lp": 620.0, "chorus": 0.45, "wet": 0.55, "room": 0.9, "damp": 0.6})


func _sound() -> void:
	var m = j.music
	if not m.has_method("vplay"):
		return
	var ear: float = kx if step in ["arrive", "walk", "logs"] else cam + V.x / 2.0
	if step == "arrive":
		ear = crate_x
	if step in ["drone", "after"]:
		return
	var pa: float = clampf(1.0 - (absf(ear - PA.x) - 40.0) / 520.0, 0.0, 1.0)
	m.vset("pa", "db", lerpf(-48.0, -5.0, pow(pa, 1.3)) if pa > 0.0 else -60.0)
	for i in tanks.size():
		var d: float = absf(ear - float(tanks[i]["x"]))
		var w: float = exp(-pow(d / 52.0, 2.0))
		m.vset("tank%d" % i, "db", maxf(-60.0, -8.0 + 20.0 * log(maxf(w, 0.0001)) / log(10.0)))


func skipped() -> void:
	for t_ in [term, after_term]:
		if t_ != null and is_instance_valid(t_):
			t_.queue_free()
	term = null
	after_term = null
	# the speaker's song and the tanks' themes go with the room, as the drone
	# would have stopped them (else they play on into the launch)
	var m = j.music
	if m != null and is_instance_valid(m) and m.has_method("vstop"):
		m.vstop("pa", 0.6)
		for i in tanks.size():
			m.vstop("tank%d" % i, 0.6)


func _exit_tree() -> void:
	for t_ in [term, after_term]:
		if t_ != null and is_instance_valid(t_):
			t_.queue_free()


# --- drawing --------------------------------------------------------------------------------------

# Behind the clones: the cables down from each cap.
class _Under extends Node2D:
	var s

	func _draw() -> void:
		for i in s.tanks.size():
			var k: Dictionary = s.tanks[i]
			if not k["group"].visible:
				continue
			var x: float = k["x"]
			var head: float = float(k["feet"]) - float(k["h"]) + 2.0
			if float(k["level"]) > s.INNER.y - 2.0:
				continue
			for side in [-1.0, 1.0]:
				var a := Vector2(x + side * 7.0, s.GLASS_Y)
				var b := Vector2(x + side * 2.0, head + 3.0)
				for n in 12:
					var u: float = n / 11.0
					var p: Vector2 = a.lerp(b, u) + Vector2(sin(u * PI) * side * 2.0 + sin(s.clock * 0.9 + u * 3.0 + side) * u * 0.8, 0)
					draw_rect(Rect2(p.round(), Vector2(1, 2)), Color(0.05, 0.16, 0.14, 0.9))


# In front of the clones: the build heads and their beams, the signs.
class _Over extends Node2D:
	var s

	func _draw() -> void:
		for i in s.tanks.size():
			var k: Dictionary = s.tanks[i]
			var x: float = k["x"]
			var pct: float = k["pct"]
			if pct < 1.0 and k["group"].visible:
				var cy: float = s.cut_of(k)
				for side in [-1.0, 1.0]:
					var hx: float = x + side * 16.0 - (1.0 if side > 0.0 else 0.0)
					draw_rect(Rect2(hx - 1.0, cy - 2.0, 3, 4), Color("5f6b78"))
					draw_rect(Rect2(hx, cy - 1.0, 1, 1), Color("e8fff6"))
					var tgt := Vector2(x + sin(s.clock * 6.0 + i + side * 1.7) * 7.0, cy)
					for n in 10:
						var p: Vector2 = Vector2(hx, cy - 1.0).lerp(tgt, n / 10.0)
						draw_rect(Rect2(p.round(), Vector2.ONE), Color(0.55, 1.0, 1.0, 0.35 + 0.25 * sin(s.clock * 30.0 + n)))
			# the sign: its keeper and how far it is
			var r := Rect2(x - 25.0, s.SIGN_Y + 1.0, 50.0, 18.0)
			var done: bool = pct >= 1.0
			var col: Color = s.READY if done else s.SIGN_COL
			var fl: float = 0.9 + 0.1 * sin(s.clock * 2.3 + i * 1.3)
			if not done and i == s.tanks.size() - 1 and fposmod(s.clock, 2.0) < 0.12:
				fl = 0.55
			col.a = fl
			var name_: String = s.Quota.TANK_NAMES.get(k["kind"], k["kind"])
			s.pixel_text(self, name_, Vector2(round(x - s.text_w(name_) / 2.0), r.position.y + 2.0), col)
			var bar := Rect2(x - 22.0, r.position.y + 11.0, 26.0, 3.0)
			draw_rect(bar, Color(col.r * 0.2, col.g * 0.2, col.b * 0.2, 1.0))
			draw_rect(Rect2(bar.position, Vector2(round(bar.size.x * pct), bar.size.y)), col)
			var n: String = "%d%%" % int(round(pct * 100.0))
			s.pixel_text(self, n, Vector2(x + 23.0 - s.text_w(n), r.position.y + 10.0), col)


# Over everything in the ship: the crate, the belt, the dock, the arm, the
# hatch, the console's screen.
class _Fx extends Node2D:
	var s

	func _disc(c: Vector2, r: float, col: Color) -> void:
		for y in range(-int(r), int(r) + 1):
			var hw: float = floor(sqrt(maxf(0.0, r * r - y * y)) + 0.35)
			draw_rect(Rect2(c.x - hw, c.y + y, hw * 2.0 + 1.0, 1), col)

	func _draw() -> void:
		# the dock's iris closing behind the crate
		if s.iris > 0.0:
			_disc(s.DOCK, round(29.0 * s.iris), Color("020306"))
			if s.iris > 0.1:
				_disc(s.DOCK, round(29.0 * s.iris) - 3.0, Color("0a0c12"))
		# the belt's rollers turning
		var turning: bool = s.step == "arrive" and s.st < s.BELT_S
		for x in range(74, 280, 10):
			var ph: int = int(s.clock * 12.0) % 2 if turning else 0
			draw_rect(Rect2(x + 1 + ph * 2, s.GY - 7, 1, 1), Color("a9b3bd"))
		# the crate
		var cr := Rect2(round(s.crate_x - s.CRATE.x / 2.0), s.BELT_TOP - s.CRATE.y, s.CRATE.x, s.CRATE.y)
		draw_rect(cr.grow(1), Color("05060a"))
		draw_rect(cr, Color("a8721c"))
		draw_rect(Rect2(cr.position, Vector2(cr.size.x, 3)), Color("f2b632"))
		draw_rect(Rect2(cr.position + Vector2(0, cr.size.y - 3), Vector2(cr.size.x, 3)), Color("6b4512"))
		for x in range(3, int(cr.size.x) - 2, 4):
			draw_rect(Rect2(cr.position + Vector2(x, 4), Vector2(1, cr.size.y - 8)), Color("6b4512"))
		s.pixel_text(self, "HM", cr.position + Vector2(8, 8), Color("2e1d0e"))
		# the speaker, buzzing
		var pa: float = 0.5 + 0.5 * sin(s.clock * 13.0)
		draw_rect(Rect2(s.PA.x - 7, s.PA.y + 5, 15, 1), Color(1.0, 0.7, 0.3, 0.12 * pa))
		# the arm: its carriage on the rail, the rod, the claw
		var ax: float = round(s.arm_x)
		draw_rect(Rect2(ax - 7, s.RAIL_Y + 2, 14, 6), Color("343c48"))
		draw_rect(Rect2(ax - 7, s.RAIL_Y + 2, 14, 1), Color("8a96a3"))
		draw_rect(Rect2(ax - 2, s.RAIL_Y + 4, 1, 1), Color("1d232d"))
		var cy: float = round(s.claw_y)
		draw_rect(Rect2(ax - 1, s.RAIL_Y + 8, 2, cy - s.RAIL_Y - 8), Color("5f6b78"))
		draw_rect(Rect2(ax, s.RAIL_Y + 8, 1, cy - s.RAIL_Y - 8), Color("8a96a3"))
		draw_rect(Rect2(ax - 6, cy - 2, 12, 3), Color("46505e"))
		var w: float = 6.0
		for side in [-1.0, 1.0]:
			draw_rect(Rect2(ax + side * w - (1.0 if side < 0.0 else 0.0), cy, 1, 7), Color("a9b3bd"))
			draw_rect(Rect2(ax + side * (w - 1.0) - (1.0 if side < 0.0 else 0.0), cy + 6, 1, 1), Color("a9b3bd"))
		# the hatch's doors, shut
		var dw: float = (s.HATCH.y - s.HATCH.x) / 2.0
		for side in [0, 1]:
			var x0: float = s.HATCH.x if side == 0 else s.HATCH.y - dw
			draw_rect(Rect2(x0, s.GY, dw, 4), Color("2a313d"))
			draw_rect(Rect2(x0, s.GY, dw, 1), Color("76828f"))
		# where the drone's beam left the keepers: a burn on the floor
		for x: float in s.scorch:
			draw_rect(Rect2(round(x) - 7, s.GY - 1, 14, 2), Color(0.04, 0.03, 0.03, 0.75))
			draw_rect(Rect2(round(x) - 4, s.GY - 2, 8, 1), Color(0.04, 0.03, 0.03, 0.6))
			for n in 3:
				if fposmod(s.clock * 1.3 + n * 0.37 + x * 0.01, 1.0) < 0.5:
					draw_rect(Rect2(round(x) - 5 + n * 4, s.GY - 1, 1, 1), Color(1.0, 0.45, 0.2, 0.7))
		# the system console's screen: idle lines, or the logs running
		var sr: Rect2 = s.TERM_SCREEN
		var on: bool = s.step == "logs"
		for row in range(4):
			var lw: float = fmod(17.0 + row * 7.0 + (s.clock * 9.0 if on else 0.0) * (row + 1), sr.size.x - 6.0) + 3.0
			draw_rect(Rect2(sr.position.x + 2, sr.position.y + 3 + row * 4, lw, 1), Color(0.37, 0.96, 0.66, 0.55 if on else 0.25))
		if fposmod(s.clock, 1.0) < 0.5:
			draw_rect(Rect2(sr.position.x + 2, sr.position.y + 18, 2, 2), Color(0.62, 0.96, 0.78, 0.9))
		# the alarm's light over the room
		if s.red > 0.0:
			var pulse: float = 0.55 + 0.45 * sin(s.clock * 5.0)
			draw_rect(Rect2(s.cam - 4.0, 0, s.V.x + 8.0, s.V.y), Color(1.0, 0.08, 0.04, 0.13 * s.red * pulse))


# The cleanup drone (#486): a Halcyon machine on a cable out of the ceiling,
# one red eye. Drawn in code, in the ship's pixels; also draws the hatch it
# comes out of.
class _Drone extends Node2D:
	var s
	var at: Vector2 = Vector2.ZERO
	var look: Vector2 = Vector2.ZERO
	var scan: float = -1.0               # 0..1 while it looks the keepers over
	var charge: float = 0.0              # 0..1
	var firing: int = -1                 # the keeper the beam is on

	func eye() -> Vector2:
		return (at + Vector2(0, 5)).round()

	func _disc(c: Vector2, r: float, col: Color) -> void:
		for y in range(-int(r), int(r) + 1):
			var hw: float = floor(sqrt(maxf(0.0, r * r - y * y)) + 0.35)
			draw_rect(Rect2(c.x - hw, c.y + y, hw * 2.0 + 1.0, 1), col)

	func _draw() -> void:
		var hx: float = s.HATCH_X
		var cy: float = s.CEIL_Y
		# the hatch: a slot in the ceiling, its doors sliding apart
		if s.lid > 0.0:
			draw_rect(Rect2(hx - 13, 0, 26, cy + 1), Color("020306"))
			var dw: float = round(13.0 * (1.0 - s.lid))
			draw_rect(Rect2(hx - 13, cy - 2, dw, 3), Color("2a313d"))
			draw_rect(Rect2(hx + 13 - dw, cy - 2, dw, 3), Color("2a313d"))
			draw_rect(Rect2(hx - 14, cy + 1, 28, 1), Color(1.0, 0.25, 0.15, 0.5 * s.lid * (0.6 + 0.4 * sin(s.clock * 5.0))))
		if not visible:
			return
		var p: Vector2 = at.round()
		# the cable
		draw_rect(Rect2(p.x, 0, 1, p.y - 8), Color("5f6b78"))
		draw_rect(Rect2(p.x - 1, 0, 1, p.y - 8), Color("2a313d"))
		draw_rect(Rect2(p.x - 3, p.y - 9, 6, 3), Color("46505e"))
		# the thrusters' flicker, under the side pods
		for side in [-1.0, 1.0]:
			var tx: float = p.x + side * 12.0 - 1.0
			var fl: float = 2.0 + float(int(s.clock * 30.0 + side) % 3)
			draw_rect(Rect2(tx, p.y + 4, 2, fl), Color(0.75, 0.92, 1.0, 0.55))
			draw_rect(Rect2(tx, p.y + 4, 2, 1), Color("e8fff6"))
		# the body: a dark hull, a light top edge, the company's amber band
		draw_rect(Rect2(p.x - 11, p.y - 6, 22, 11), Color("05060a"))
		draw_rect(Rect2(p.x - 10, p.y - 5, 20, 9), Color("2a313d"))
		draw_rect(Rect2(p.x - 10, p.y - 5, 20, 1), Color("8a96a3"))
		draw_rect(Rect2(p.x - 10, p.y - 2, 20, 2), Color("f2b632"))
		draw_rect(Rect2(p.x - 10, p.y, 20, 1), Color("a8721c"))
		draw_rect(Rect2(p.x - 10, p.y + 3, 20, 1), Color("1d232d"))
		# side pods
		for side in [-1.0, 1.0]:
			var sx: float = p.x + (11.0 if side > 0.0 else -15.0)
			draw_rect(Rect2(sx, p.y - 3, 4, 7), Color("05060a"))
			draw_rect(Rect2(sx + 1, p.y - 2, 2, 5), Color("46505e"))
		# the eye: a lens under the hull, looking at the keepers
		var e: Vector2 = eye()
		_disc(e, 3.0, Color("05060a"))
		_disc(e, 2.0, Color("3a0d0a"))
		var d: Vector2 = (look - e).normalized() if look != e else Vector2.DOWN
		var pupil: Vector2 = (e + d * 1.0).round()
		var hot: float = clampf(maxf(charge, 0.35 if scan >= 0.0 else 0.2), 0.0, 1.0)
		draw_rect(Rect2(pupil, Vector2.ONE), Color(1.0, 0.35 + 0.6 * charge, 0.25 + 0.6 * charge))
		for r in range(1, 5):
			_disc(pupil, r + charge * 3.0, Color(1.0, 0.2, 0.1, 0.06 * hot * (5 - r)))
		# the scan: a red sheet of light run down over the keepers and back up
		if scan >= 0.0 and not s.team.is_empty():
			var xs: Array = []
			for i in s.team.size():
				xs.append(s.tx[i])
			var x0: float = xs.min() - 9.0
			var x1: float = xs.max() + 9.0
			var q: float = absf(fposmod(scan * 2.0, 2.0) - 1.0)
			var y: float = round(lerpf(s.GY - 26.0, s.GY - 1.0, 1.0 - q))
			draw_colored_polygon(PackedVector2Array([pupil, Vector2(x0, y), Vector2(x1, y)]), Color(1.0, 0.15, 0.08, 0.10))
			draw_rect(Rect2(x0, y, x1 - x0, 1), Color(1.0, 0.3, 0.2, 0.8))
		# the beam
		if firing >= 0 and firing < s.dead.size():
			var dd: Dictionary = s.dead[firing]
			var to := Vector2(round(dd["x"] + sin(s.clock * 40.0)), round(minf(dd["cut"], s.GY - 2.0)))
			draw_line(pupil, to, Color(1.0, 0.2, 0.1, 0.35), 5.0)
			draw_line(pupil, to, Color("ff5a3c"), 3.0)
			draw_line(pupil, to, Color("fff4e0"), 1.0)
			_disc(to, 4.0, Color(1.0, 0.45, 0.2, 0.45))
			_disc(to, 2.0, Color("fff4e0"))
			_disc(pupil, 4.0, Color(1.0, 0.6, 0.4, 0.6))
