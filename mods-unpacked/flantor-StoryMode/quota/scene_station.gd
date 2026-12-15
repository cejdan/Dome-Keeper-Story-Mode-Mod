extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# The station (#486): aboard Deployment Satellite HS-01, walked left to
# right. Nobody is left aboard; the machine runs on.
#
#   receiving  the last minerals come in from the dock on the belt, a crate
#              with the team riding in it, under the company's mining music from a
#              broken speaker
#   cloning    four tanks, one of each keeper, built from the bottom up (the
#              signs give how far: Quota.TANKS); what is built floats in the
#              liquid, the rest is a hologram; each tank hums its keeper's own
#              theme under the liquid, louder as the keeper passes; the
#              scientists' bones round the tanks
#   deployment the arm on its rail, the cradle with its empty pod, the hatch
#   (the hall and the bridge start dark: a lamp flickers on over each tank
#   in turn as the keeper comes in, the last lighting the whole hall; the
#   bridge's lights stutter on, off, on, off, on; HALL_IN: the corridor)
#   bridge     the planet in the window, the crew dead at the helm, and the
#              system console: the use key replays the most recent logs
#              (quota/log_terminal.gd)
#
# The keeper says a few words on the walk (Quota.WALK_LINES). Once the logs
# are closed: the cleanup robot (#486 notes 2; below, "the cleanup robot"):
# the field round the keepers, the robot's drop, its advance, the beam that
# unmakes them all, top to bottom, the way the tanks make them (clone.gdshader
# run backwards), to its own music. On black, the system writes the last
# lines (Quota.AFTER_LOGS).
# Player one walks (online the leader's walk comes from quota_director.gd);
# "logs" and "close" go to the other games. Art: art/tools/quota/station.py
# (its constants are mirrored here).

const LogTerminal = preload("res://mods-unpacked/flantor-StoryMode/quota/log_terminal.gd")
const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow
const PACT_ART := "res://mods-unpacked/flantor-StoryMode/art/pact/"

# Everything past the receiving bay sits HALL_IN further on than
# art/tools/quota/station.py paints it: the dark corridor it splices in.
const HALL_IN := 100.0
const W := 1600.0
const GY := 214.0
const TANK_X: Array = [530.0, 650.0, 770.0, 890.0]
const INNER := Vector2(36, 84)          # the glass's inside, from (x - 18, GLASS_Y)
const GLASS_Y := 100.0
const SIGN_Y := 58.0
const CRADLE_X := 1000.0
const HATCH := Vector2(976, 1024)        # the hole in the floor
const RAIL_Y := 30.0
const PARK_X := 1000.0                  # the arm's carriage, at rest
const WIN := Rect2(1140, 34, 360, 116)
const TERM_X := 1552.0
const TERM_SCREEN := Rect2(1538, 146, 30, 22)
const STAND_X := 1526.0                 # where the keeper stands to use it
const PA := Vector2(232, 50)
const DOCK := Vector2(44, 150)
const BELT_TOP := 203.0
const HEAP_FROM := 64.0
const HEAP_TO := 252.0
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
var hop: Array = []                     # each keeper's climb out of the crate, 0..1
var apart: float = 16.0
var tanks: Array = []                   # {"kind", "pct", "x", "group", "p", "mat", "back", "front", "h", "feet", "lift"}
var step: String = "arrive"             # arrive, walk, logs, purge, after
var st: float = 0.0
var kx: float = HEAP_TO + 34.0
var kv: float = 0.0
var cam: float = 0.0
var crate_x: float = HEAP_FROM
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
var heap: Heap                          # the minerals packed in the crate
var bin: Bin                            # the crate on the belt, they ride in it
var bin_front: Bin
# the cleanup robot
var robot: _Robot
var field_node: _Field
var purge_t: float = 0.0                # since the logs closed (the music's time)
var cage := Vector2.ZERO                # the field's two walls, x
var emit: float = 0.0                   # its emitters, down 0..1
var field: float = 0.0                  # the field, on 0..1
var hits: Array = []                    # where keepers hit it: {"p", "t"}
var pk: Array = []                      # per keeper in the cage: {"v", "goal", "stun", "jy", "hop", "seed", "hit", "n"}
var beam: float = 0.0                   # the robot's beam, 0..1
var beam_reach: float = 0.0             # how far its front has gone, 0..1
var wall_heat: float = 0.0              # the end wall where it hit
var beam_hit := Vector2.ZERO            # where
var flash: float = 0.0                  # the screen going white
var shot_zoom: int = 1
var _shot_z_fit: int = 0
var shot_on: String = "wide"
var _shot_was: String = ""
var tint: ColorRect                     # the alarm's red over the picture
var white: ColorRect                    # the flashes
var red: float = 0.0                    # the alarm's light
var dead: Array = []                    # per keeper: {"i", "g": CanvasGroup, "m": ShaderMaterial, "t": since hit, "x", "h", "jy"}
var scorch: Array = []                  # floor marks: x
var scorch_a: Array = []                # each mark's strength, 1 .. 0 cleaned
var cleaner: _Cleaner                   # the little cleaner (#486 notes 3)
# the lights (#486 notes: the dark walk)
var dark: _Dark
var lamp_fx: _LampFx
var hall_t: float = -1.0                # since the keeper came into the hall (-1 not yet)
var lamp_t: Array = [-1.0, -1.0, -1.0, -1.0]   # since the keeper came up to each tank (-1 not yet)
var bridge_t: float = -1.0              # since the keeper came onto the bridge
var lamp: Array = [0.0, 0.0, 0.0, 0.0]  # each tank's lamp, 0 .. 1
var hall_lit: float = 0.0               # the whole hall, 0 .. 1
var bridge_lit: float = 0.0
var _lamp_was: Array = [false, false, false, false, false]
var flap: float = 0.0                   # its flap in the end wall, open 0..1
var clean: Dictionary = {}              # its errand: x, face, stops, at, t, state
var reset_t: float = -1.0               # when the room was clean again
var after_term = null                   # the last lines, on black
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
	bin = Bin.new()
	world.add_child(bin)
	heap = Heap.new()
	heap.w = Bin.W - 8.0
	heap.h = Bin.H + 2.0
	heap.make(run_mix(), 23114, 44)
	world.add_child(heap)
	dark = _Dark.new()
	dark.s = self
	world.add_child(dark)
	lamp_fx = _LampFx.new()
	lamp_fx.s = self
	world.add_child(lamp_fx)
	folk = Node2D.new()
	world.add_child(folk)
	team = troupe(folk)
	bin_front = Bin.new()
	bin_front.front = true
	world.add_child(bin_front)
	apart = 16.0 if team.size() <= 4 else 12.0
	for i in team.size():
		tx.append(crate_x)
		hop.append(0.0)
		team[i].hover = 0.0
	robot = _Robot.new()
	robot.s = self
	robot.visible = false
	world.add_child(robot)
	field_node = _Field.new()
	field_node.s = self
	world.add_child(field_node)
	fx = _Fx.new()
	fx.s = self
	world.add_child(fx)
	cleaner = _Cleaner.new()
	cleaner.s = self
	cleaner.visible = false
	world.add_child(cleaner)
	air = motes(world, 900)
	tint = ColorRect.new()
	tint.size = V
	tint.color = Color(1.0, 0.08, 0.04, 0.0)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)
	white = ColorRect.new()
	white.size = V
	white.color = Color(1, 1, 1, 0)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(white)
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
		"purge":
			_purge(delta)
		"after":
			_after(delta)
	_clones(delta)
	_lights(delta)
	_place(delta)
	_sound()
	air.tick(delta)
	under.queue_redraw()
	over_.queue_redraw()
	fx.queue_redraw()
	field_node.queue_redraw()
	robot.queue_redraw()
	for hh: Dictionary in hits:
		hh["t"] += delta
	hits = hits.filter(func(hh): return hh["t"] < 0.4)
	flash = move_toward(flash, 0.0, delta * 1.4)
	white.color.a = clampf(flash, 0.0, 1.0)
	var pulse: float = 0.55 + 0.45 * sin(clock * 5.0)
	var hush: bool = step == "purge" and purge_t >= Quota.PURGE_HUSH_S and purge_t < Quota.PURGE_FIRE_S
	tint.color = Color(0, 0, 0, 0.45) if hush else Color(1.0, 0.08, 0.04, 0.14 * red * pulse)


func _to(s: String) -> void:
	step = s
	st = 0.0
	mark(s)


# --- the lights ------------------------------------------------------------------------------

const DOOR1_END := 330.0 + HALL_IN      # into the hall (station.py DOOR1)
const DOOR2_X := Vector2(960.0 + HALL_IN, 990.0 + HALL_IN)   # the hall to the bridge
const DARK_A := 0.9                     # how dark a room is with its lights off
const LAMP_NEAR := 60.0                 # a tank's lamp catches once the keeper is this close (#486 notes)
# The bridge's lights from the keeper stepping in: [from (s), on].
const BRIDGE_FLICKER: Array = [[0.0, false], [0.3, true], [0.42, false], [0.68, true], [0.78, false], [1.1, true]]


func _lights(delta: float) -> void:
	# a jump past the walk (a dev start at the console): everything on
	if step in ["logs", "purge", "after"] or (hall_t < 0.0 and kx > DOOR2_X.y + 120.0):
		if hall_t < 0.0:
			hall_t = 99.0
		for i in lamp_t.size():
			if lamp_t[i] < 0.0:
				lamp_t[i] = 99.0
		if bridge_t < 0.0:
			bridge_t = 99.0
	if hall_t < 0.0 and kx > DOOR1_END - 8.0:
		hall_t = 0.0
	# each tank's lamp waits for the keeper to walk up to it
	for i in lamp_t.size():
		if lamp_t[i] < 0.0 and hall_t >= 0.0 and kx > TANK_X[i] - LAMP_NEAR:
			lamp_t[i] = 0.0
			mark("hall_lights" if i == 0 else "lamp_%d" % i)
	if bridge_t < 0.0 and kx > DOOR2_X.y - 4.0:
		bridge_t = 0.0
		mark("bridge_lights")
	if hall_t >= 0.0:
		hall_t += delta
		for i in lamp.size():
			if lamp_t[i] >= 0.0:
				lamp_t[i] += delta
			var on: bool = lamp_t[i] >= 0.0 and _flicker(lamp_t[i])
			lamp[i] = move_toward(lamp[i], 1.0 if on else 0.0, delta * 30.0)
			if on and not _lamp_was[i] and lamp_t[i] < 50.0:
				_Sfx.play("q_lamp", -12.0, rng.randf_range(0.9, 1.1))
			_lamp_was[i] = on
		# the last one: the whole hall comes up with it
		var last: float = lamp_t[lamp_t.size() - 1]
		if last > 0.5 and hall_lit == 0.0 and last < 50.0:
			_Sfx.play("q_lamp_hum", -16.0, 0.8)
		hall_lit = clampf((last - 0.5) / 0.7, 0.0, 1.0) if last >= 0.0 else 0.0
	if bridge_t >= 0.0:
		bridge_t += delta
		var on: bool = false
		for f: Array in BRIDGE_FLICKER:
			if bridge_t >= float(f[0]):
				on = f[1]
		bridge_lit = move_toward(bridge_lit, 1.0 if on else 0.0, delta * 40.0)
		if on and not _lamp_was[4] and bridge_t < 50.0:
			_Sfx.play("q_lamp", -10.0, rng.randf_range(0.8, 0.95))
		_lamp_was[4] = on
	dark.queue_redraw()
	lamp_fx.queue_redraw()


# A lamp catching: on, off, on, off, then on for good (`u` s since it began).
func _flicker(u: float) -> bool:
	if u < 0.0:
		return false
	if u < 0.07:
		return true
	if u < 0.16:
		return false
	if u < 0.22:
		return true
	if u < 0.34:
		return false
	return true


# How dark it is at station x (0 lit .. DARK_A).
func darkness(x: float) -> float:
	var hall_d: float = 1.0 - hall_lit
	for i in lamp.size():
		var d: float = absf(x - float(TANK_X[i]))
		var pool: float = 1.0 - smoothstep(34.0, 72.0, d)
		hall_d = minf(hall_d, 1.0 - pool * lamp[i] * 0.85)
	var corr_d: float = lerpf(0.75, 0.35, hall_lit)
	var bridge_d: float = 1.0 - bridge_lit
	var k: float
	if x < DOOR1_END - HALL_IN:
		# the receiving bay, lit; into the corridor
		k = lerpf(0.0, corr_d, smoothstep(DOOR1_END - HALL_IN - 30.0, DOOR1_END - HALL_IN + 10.0, x))
	elif x < DOOR1_END:
		k = lerpf(corr_d, hall_d, smoothstep(DOOR1_END - 20.0, DOOR1_END + 10.0, x))
	elif x < DOOR2_X.x:
		k = hall_d
	else:
		k = lerpf(hall_d, bridge_d, smoothstep(DOOR2_X.x, DOOR2_X.y, x))
	return clampf(k, 0.0, 1.0) * DARK_A


# --- receiving -------------------------------------------------------------------------------

func _arrive(delta: float) -> void:
	crate_x = lerpf(HEAP_FROM, HEAP_TO, soft(clampf(st / BELT_S, 0.0, 1.0)))
	iris = clampf(1.0 - st / 1.4, 0.0, 1.0)
	if st >= BELT_S and not _said.has("stop"):
		_said["stop"] = true
		_Sfx.play("clang", -12.0, 0.7)
	for i in team.size():
		hop[i] = clampf((st - BELT_S - 0.3 - i * 0.14) / 0.55, 0.0, 1.0)
	if st > BELT_S + 0.95 + team.size() * 0.14:
		kx = _out_x(0)
		_to("walk")


# Where keeper `i` lands climbing out of the crate: in a line right of it,
# the leader at the front.
func _out_x(i: int) -> float:
	return HEAP_TO + 32.0 + (team.size() - 1 - i) * apart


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
		kx = clampf(kx + kv * delta, HEAP_TO + 24.0, STAND_X)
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
	# what the keeper says on the way
	for k in Quota.WALK_LINES.size():
		var l: Array = Quota.WALK_LINES[k]
		if not _said.has("wl%d" % k) and kx > float(l[0]):
			# held while another line is on, dropped once the next one's place is passed
			var next_x: float = float(Quota.WALK_LINES[k + 1][0]) if k + 1 < Quota.WALK_LINES.size() else INF
			if j.speaking() and kx < next_x:
				continue
			_said["wl%d" % k] = true
			if not j.speaking():
				j.say([[l[1], l[2]]], _mouth)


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
	_said.clear()
	_said["bridge"] = true
	_purge_start()


# --- the cleanup robot (#486 notes 2) ---------------------------------------------------
#
# The logs close: the alarm, and a field slams down round the keepers at the
# console. They run, throw themselves at it, beat on it. The ceiling opens at
# the far side of the bridge and the robot drops in, lands, its visor lights;
# it comes a step a second while they back into the corner and the leader
# goes at the field again. It braces, its cannon unfolds and charges, half a
# second of nothing, and its beam goes through the field and every keeper at
# once. Smoke; it powers down. All on Quota.PURGE_* and the music's `purge`
# cue, which keeps the time.

const CEIL_Y := 14.0
const FLAP_X := 1586.0                  # the cleaner's flap in the end wall (#486 notes 3)
const FLAP_W := 12.0
const FLAP_H := 9.0
const CAGE_R := 1582.0                  # the field's far wall, before the end wall
const ROBOT_H := 78.0                   # its height (_Robot: 58 at K 1.35)

# The shots: [from (s), zoom, what]. Cut, not panned: whole-pixel zooms.
const SHOTS: Array = [
	[0.0, 3, "cage"], [2.4, 2, "cage"], [4.3, 3, "lead"], [6.0, 2, "two"], [7.4, 3, "head"],
	[9.0, 2, "two"], [11.8, 3, "huddle"], [13.3, 2, "two"], [15.0, 3, "robot"], [16.7, 3, "huddle"],
	[17.9, 4, "muzzle"], [19.0, 2, "two"], [23.0, 3, "cage"], [24.0, 2, "robot"],
]
# then (PURGE_WIDE_S) the whole room, held: the ashes burning, the cleaner,
# the room as the keeper found it


func _purge_start() -> void:
	_to("purge")
	purge_t = 0.0
	var lo: float = INF
	for x: float in tx:
		lo = minf(lo, x)
	cage = Vector2(minf(lo - 26.0, CAGE_R - 64.0), CAGE_R)
	var stop: float = cage.x - 58.0
	robot.at = Vector2(stop - 84.0, -ROBOT_H - 30.0)
	robot.stop_x = stop
	robot.from_x = robot.at.x
	robot.target = Vector2(CAGE_R - 10.0, GY - 7.0)   # into the huddle in the far corner, down to the floor
	for i in team.size():
		pk.append({"v": 0.0, "goal": -1.0, "stun": 0.0, "jy": 0.0, "hop": 0.0, "seed": 37.0 * i + 11.0, "hit": 0.0, "n": 0})
	var m = j.music
	if m.has_method("vplay"):
		m.vtape("pa", 1.2)
		for i in tanks.size():
			m.vstop("tank%d" % i, 0.8)
	m.play("purge", 0.0, 0.0, 0.3)
	_Sfx.play("q_alarm", 2.0, 0.8)
	mark("purge")


func _purge(delta: float) -> void:
	if term != null:
		term.tick(delta)
		if term.gone():
			term.queue_free()
			term = null
	# the music keeps the time (and it is the same on every game)
	purge_t += delta
	if j.music.cue == "purge":
		var a: float = j.music.at()
		if a >= 0.0 and absf(a - purge_t) > 0.12:
			purge_t = a
	var t_: float = purge_t
	var Q = Quota
	for l: Array in Q.PURGE_LINES:
		if _once("line_%s" % l[0], l[0]):
			j.say([[l[1], l[2]]], _mouth)
	# the alarm, and the field slamming down
	var calm: bool = (t_ >= Q.PURGE_HUSH_S and t_ < Q.PURGE_FIRE_S) or t_ >= Q.PURGE_SHUT_S
	red = move_toward(red, 0.0 if calm else 1.0, delta * (8.0 if t_ < Q.PURGE_FIRE_S else 0.5))
	if _once("alarm2", 1.1) or _once("alarm3", 2.9):
		_Sfx.play("q_alarm", 0.0, 0.8)
	emit = clampf(t_ / Q.PURGE_FIELD_S, 0.0, 1.0)
	if t_ >= Q.PURGE_SHUT_S:
		# the field's emitters back up into the ceiling
		emit = clampf(1.0 - (t_ - Q.PURGE_SHUT_S) / 1.2, 0.0, 1.0)
	if t_ >= Q.PURGE_FIELD_S and t_ < Q.PURGE_FIRE_S:
		field = move_toward(field, 1.0, delta * 8.0)
	if _once("field", Q.PURGE_FIELD_S):
		_Sfx.play("seal_strain", -4.0, 1.4)
		_Sfx.play("seal_zap", -2.0, 0.7)
		shake = 3.0
		flash = 0.35
		mark("field")
	_robot(t_, delta)
	_keepers_in_cage(t_, delta)
	# the beam
	if t_ >= Q.PURGE_FIRE_S:
		var u: float = t_ - Q.PURGE_FIRE_S
		beam_reach = clampf(u / 0.12, 0.0, 1.0)
		beam = 1.0 if u < Q.PURGE_BEAM_S else clampf(1.0 - (u - Q.PURGE_BEAM_S) / 0.5, 0.0, 1.0)
		if _once("fire", Q.PURGE_FIRE_S):
			_fire()
		if u < Q.PURGE_BEAM_S:
			shake = maxf(shake, 3.0 + 3.0 * (1.0 - u / Q.PURGE_BEAM_S))
			# the end wall taking it
			var hit: Vector2 = robot.beam_end()
			for k in 3:
				var a2: float = PI + rng.randf_range(-1.2, 1.2)
				air.add(hit + Vector2(0, rng.randf_range(-8, 8)), Vector2(cos(a2), sin(a2)) * rng.randf_range(40, 160), rng.randf_range(0.3, 0.8), 1.0, [Color("fff4e0"), Color("ffb070"), Color("ff6a3c")][rng.randi() % 3])
		wall_heat = maxf(wall_heat, beam)
	wall_heat = move_toward(wall_heat, 0.25 if t_ > Q.PURGE_FIRE_S and t_ < Q.PURGE_LEAVE_S else 0.0, delta * (0.12 if t_ < Q.PURGE_LEAVE_S else 0.2))
	_dead(delta)
	# the smoke
	if t_ > Q.PURGE_FIRE_S + 0.3 and t_ < Q.PURGE_LEAVE_S + 1.0 and rng.randf() < delta * 16.0:
		air.add(Vector2(rng.randf_range(cage.x, cage.y), GY - rng.randf_range(2, 30)), Vector2(rng.randf_range(-4, 6), -rng.randf_range(6, 16)), rng.randf_range(2.5, 4.5), rng.randf_range(2.0, 4.0), Color(0.2, 0.18, 0.2, 0.5))
	_cleanup(t_, delta)
	if reset_t >= 0.0:
		if _once("black", reset_t + Q.PURGE_HOLD_S):
			j.fade(1.0, Q.PURGE_BLACK_T)
			mark("black")
		if t_ >= reset_t + Q.PURGE_HOLD_S + Q.PURGE_BLACK_T + 0.3:
			_to("after")
	_shot(t_)
	robot.queue_redraw()


func _shot(t_: float) -> void:
	for s_: Array in SHOTS:
		if t_ >= float(s_[0]):
			shot_zoom = int(s_[1])
			shot_on = s_[2]
	if t_ >= Quota.PURGE_WIDE_S:
		# the whole room from here on: the ashes, the cleaner, the room as it was
		shot_zoom = 1
		shot_on = "wide"
	if shot_on == "two":
		# both in it, the robot's back to the end wall: wider if a big team's cell needs it
		# (fitted where it stands as the shot opens, so a shot never jumps)
		if shot_on != _shot_was or _shot_z_fit == 0:
			var z: int = shot_zoom
			while z > 1 and CAGE_R + 12.0 - (robot.at.x - 34.0) > V.x / z:
				z -= 1
			_shot_z_fit = z
		shot_zoom = _shot_z_fit
	else:
		_shot_z_fit = 0
	if shot_on != _shot_was:
		_shot_was = shot_on
		mark("shot_" + shot_on)


# Where a shot looks.
func _shot_at(what: String) -> Vector2:
	match what:
		"cage":
			return Vector2((cage.x + cage.y) / 2.0, GY - 34.0)
		"two":
			return Vector2((robot.at.x - 34.0 + CAGE_R + 12.0) / 2.0, GY - 52.0)
		"lead":
			return Vector2(tx[0] - 6.0, GY - 30.0) if not tx.is_empty() else Vector2(cage.x, GY - 30.0)
		"head":
			return Vector2(robot.at.x + 10.0, GY - ROBOT_H + 12.0)
		"robot":
			return Vector2(robot.at.x + 14.0, GY - ROBOT_H * 0.5)
		"muzzle":
			return robot.muzzle() + Vector2(-4, 0)
		"huddle":
			var lo: float = INF
			for x: float in tx:
				lo = minf(lo, x)
			return Vector2((lo + CAGE_R) / 2.0, GY - 26.0)
	return Vector2(W - V.x / 2.0, V.y / 2.0)


# --- the reset (#486 notes 3) ------------------------------------------------------------

# The little cleaner: out of its flap, along the floor to each patch of ash
# (right to left), sucks it up, and scurries home. Then the room is as the
# keeper found it: no ash, no smoke, the field and the robot gone.
func _cleanup(t_: float, delta: float) -> void:
	var Q = Quota
	if t_ < Q.PURGE_CLEAN_S:
		return
	if clean.is_empty():
		var xs: Array = scorch.duplicate()
		xs.sort()
		xs.reverse()
		var stops: Array = []
		for x: float in xs:
			if stops.is_empty() or float(stops[-1]["x"]) - x > 12.0:
				stops.append({"x": x, "n": 1})
			else:
				var st_: Dictionary = stops[-1]
				st_["x"] = (float(st_["x"]) * st_["n"] + x) / (st_["n"] + 1)
				st_["n"] += 1
		clean = {"x": FLAP_X + FLAP_W / 2.0, "face": -1.0, "stops": stops, "at": 0, "t": 0.0, "state": "out", "bob": 0.0}
		_Sfx.play("ship_door_open", -16.0, 1.9)
		mark("clean")
	var c: Dictionary = clean
	match c["state"]:
		"out":
			flap = move_toward(flap, 1.0, delta * 3.0)
			if flap >= 1.0:
				c["state"] = "peek"
				c["t"] = 0.0
		"peek":
			# nose out of the flap, a look round, then off to work
			c["t"] += delta
			c["x"] = move_toward(c["x"], FLAP_X - 9.0, 40.0 * delta)
			if _once("peek_beep", Quota.PURGE_CLEAN_S + 0.6):
				_Sfx.play("open", -12.0, 1.9)
			if c["t"] >= Quota.CLEANER_PEEK_S + 0.4:
				c["state"] = "go" if not c["stops"].is_empty() else "home"
		"go":
			var stop: Dictionary = c["stops"][c["at"]]
			var want: float = float(stop["x"]) + 9.0      # its nozzle over the spot
			c["x"] = move_toward(c["x"], want, Q.CLEANER_SPEED * delta)
			c["face"] = -1.0
			if c["x"] == want:
				c["state"] = "work"
				c["t"] = 0.0
				_Sfx.play("q_drone", -16.0, 2.2)
		"work":
			var stop: Dictionary = c["stops"][c["at"]]
			c["t"] += delta
			var k: float = clampf(c["t"] / Q.CLEAN_SUCK_S, 0.0, 1.0)
			var noz := Vector2(c["x"] - 8.0, GY - 2.0)
			for m in scorch.size():
				if absf(scorch[m] - float(stop["x"])) <= 12.0:
					scorch_a[m] = minf(scorch_a[m], 1.0 - k)
			if rng.randf() < delta * 40.0:
				var from := Vector2(float(stop["x"]) + rng.randf_range(-7, 7), GY - rng.randf_range(0, 3))
				air.add(from, (noz - from) / 0.2, 0.2, 1.0, [Color(0.42, 0.4, 0.42, 0.9), Color(0.62, 0.6, 0.6, 0.9)][rng.randi() % 2])
			if k >= 1.0:
				c["at"] += 1
				_Sfx.play("open", -14.0, 2.1)
				c["state"] = "go" if c["at"] < c["stops"].size() else "home"
				if c["state"] == "home":
					_Sfx.play("open", -12.0, 2.6)
		"home":
			c["face"] = 1.0
			var home: float = FLAP_X + FLAP_W + 8.0
			c["x"] = move_toward(c["x"], home, Q.CLEANER_HOME * delta)
			if c["x"] >= home:
				c["state"] = "in"
		"in":
			flap = move_toward(flap, 0.0, delta * 3.0)
			if flap <= 0.0:
				c["state"] = "shut"
				c["t"] = 0.0
				_Sfx.play("clang", -18.0, 1.6)
		"shut":
			# the last wisp gone: the room as it was
			c["t"] += delta
			if air.ps.is_empty() or c["t"] > 2.5:
				air.ps.clear()
				c["state"] = "done"
				reset_t = t_
				_music_back()
				mark("reset")
	c["bob"] = (1.0 if c["state"] in ["go", "home"] and fposmod(clock * 14.0, 1.0) < 0.5 else 0.0)
	cleaner.visible = c["state"] not in ["shut", "done"]
	cleaner.queue_redraw()


# How much ash is left near `x` (0: none).
func _ash_at(x: float) -> float:
	var a: float = 0.0
	for m in scorch.size():
		if absf(scorch[m] - x) <= 12.0:
			a = maxf(a, scorch_a[m])
	return a


# Once the room is clean: the bay's speaker, far off down the station, back on
# its song, as when the keeper came aboard.
func _music_back() -> void:
	var m = j.music
	if not m.has_method("vplay"):
		return
	var o: Dictionary = m.PA_FX.duplicate()
	o.merge({"db": -60.0, "room": 0.55, "damp": 0.4})
	m.vplay("pa", m.PA_SONG, o)
	m.vset("pa", "db", -30.0, 3.0)


# --- the robot ---------------------------------------------------------------------------

func _robot(t_: float, delta: float) -> void:
	var Q = Quota
	# the ceiling opens over the far side of the bridge
	if t_ > Q.PURGE_DROP_S - 0.5 and t_ < Q.PURGE_LEAVE_S:
		robot.lid = move_toward(robot.lid, 1.0 if t_ < Q.PURGE_EYE_S + 1.0 else 0.0, delta * 3.0)
		if _once("hatch", Q.PURGE_DROP_S - 0.5):
			_Sfx.play("ship_door_open", -6.0, 0.6)
			_Sfx.play("q_drone", -8.0, 0.6)
	robot.visible = t_ > Q.PURGE_DROP_S - 0.6
	robot.body = t_ > Q.PURGE_DROP_S and t_ < Q.PURGE_JUMP_S + Q.PURGE_JUMP_T
	# it drops, hits the floor, crouched from the fall; rises
	if t_ < Q.PURGE_LAND_S:
		var u: float = clampf((t_ - Q.PURGE_DROP_S) / (Q.PURGE_LAND_S - Q.PURGE_DROP_S), 0.0, 1.0)
		robot.at.y = lerpf(-30.0, GY, u * u)
		robot.crouch = 0.0
	else:
		robot.at.y = GY
		if t_ < Q.PURGE_WALK_S:
			robot.crouch = 1.0 - soft(clampf((t_ - Q.PURGE_LAND_S - 0.5) / 1.0, 0.0, 1.0))
	if _once("land", Q.PURGE_LAND_S):
		_landed()
	# its visor lights
	robot.visor = clampf((t_ - Q.PURGE_EYE_S) / 0.35, 0.0, 1.0) * (1.0 if t_ < Q.PURGE_FIRE_S + 4.0 else 0.35)
	robot.flare = clampf(1.0 - (t_ - Q.PURGE_EYE_S) / 0.8, 0.0, 1.0) if t_ >= Q.PURGE_EYE_S else 0.0
	if _once("eye", Q.PURGE_EYE_S):
		_Sfx.play("q_charge", -6.0, 0.55)
		_Sfx.play("open", -10.0, 0.7)
		mark("eye")
	# a step a second
	if t_ >= Q.PURGE_WALK_S and t_ < Q.PURGE_AIM_S:
		var n: int = int(Q.PURGE_AIM_S - Q.PURGE_WALK_S)
		var k: float = (t_ - Q.PURGE_WALK_S)
		var i: int = int(k)
		var f: float = k - i
		var stride: float = (robot.stop_x - robot.from_x) / n
		robot.at.x = robot.from_x + stride * (i + soft(clampf(f / 0.6, 0.0, 1.0)))
		robot.lift = sin(clampf(f / 0.6, 0.0, 1.0) * PI)
		robot.leg = i % 2
		robot.crouch = 0.12 * robot.lift
		if _once("step%d" % i, Q.PURGE_WALK_S + i + 0.6):
			_stomp()
		if _once("walk", Q.PURGE_WALK_S):
			mark("walk")
	elif t_ >= Q.PURGE_AIM_S:
		robot.at.x = robot.stop_x - robot.recoil
		robot.lift = 0.0
		# braced, the cannon unfolding, then folding away when it is done
		robot.crouch = move_toward(robot.crouch, 0.35 if t_ < Q.PURGE_FIRE_S + 3.0 else 0.0, delta * 1.2)
		robot.cannon = clampf((t_ - Q.PURGE_AIM_S - 0.2) / 0.8, 0.0, 1.0) if t_ < Q.PURGE_FIRE_S + 3.5 else maxf(0.0, robot.cannon - delta * 1.2)
		if _once("aim", Q.PURGE_AIM_S):
			_Sfx.play("q_servo", -6.0, 0.8)
			_Sfx.play("seal_strain", -10.0, 0.7)
			mark("aim")
		if _once("clunk", Q.PURGE_AIM_S + 1.0):
			_Sfx.play("clang", -6.0, 0.55)
			shake = 1.5
	# the charge
	if t_ >= Q.PURGE_CHARGE_S and t_ < Q.PURGE_FIRE_S:
		robot.charge = clampf((t_ - Q.PURGE_CHARGE_S) / (Q.PURGE_HUSH_S - Q.PURGE_CHARGE_S), 0.0, 1.0)
		if _once("charge", Q.PURGE_CHARGE_S):
			_Sfx.play("q_charge", -4.0, 0.8)
			_Sfx.play("seal_strain", -6.0, 0.9)
		if t_ < Q.PURGE_HUSH_S and rng.randf() < delta * 60.0 * robot.charge:
			# the air pulled into the muzzle
			var a: float = rng.randf() * TAU
			var mz: Vector2 = robot.muzzle()
			var r: float = rng.randf_range(16, 40)
			air.add(mz + Vector2(cos(a), sin(a)) * r, -Vector2(cos(a), sin(a)) * r * 2.2, 0.45, 1.0, [Color("ff5a3c"), Color("ffd0a0"), Color("fff4e0")][rng.randi() % 3])
		if t_ < Q.PURGE_HUSH_S:
			shake = maxf(shake, robot.charge * 1.2)
	elif t_ >= Q.PURGE_FIRE_S:
		robot.charge = beam
	robot.recoil = move_toward(robot.recoil, 0.0, delta * 3.0)
	if t_ > Q.PURGE_FIRE_S + 2.6 and t_ < Q.PURGE_LEAVE_S and rng.randf() < delta * 10.0:
		# it vents
		air.add(robot.muzzle() + Vector2(-2, -2), Vector2(rng.randf_range(-4, 4), -rng.randf_range(10, 22)), rng.randf_range(1.0, 2.0), rng.randf_range(2.0, 3.0), Color(0.7, 0.7, 0.75, 0.35))
	if t_ >= Q.PURGE_LEAVE_S:
		_robot_leave(t_, delta)
	robot.clock = clock


# Done, it goes back the way it came: a crouch, a leap up and back through
# the hatch where it dropped in, which shuts behind it.
func _robot_leave(t_: float, delta: float) -> void:
	var Q = Quota
	robot.cannon = 0.0 if t_ >= Q.PURGE_JUMP_S else robot.cannon
	robot.charge = 0.0
	robot.recoil = 0.0
	robot.lift = 0.0
	robot.lid = move_toward(robot.lid, 1.0 if t_ < Q.PURGE_SHUT_S else 0.0, delta * 3.0)
	if _once("leave", Q.PURGE_LEAVE_S):
		_Sfx.play("ship_door_open", -6.0, 0.6)
		_Sfx.play("q_servo", -6.0, 0.6)
		mark("leave")
	if t_ < Q.PURGE_JUMP_S:
		robot.crouch = move_toward(robot.crouch, 1.0, delta * 2.5)
		robot.at = Vector2(robot.stop_x, GY)
		return
	var u: float = clampf((t_ - Q.PURGE_JUMP_S) / Q.PURGE_JUMP_T, 0.0, 1.0)
	robot.crouch = maxf(0.0, 1.0 - u * 4.0)
	robot.at = Vector2(lerpf(robot.stop_x, robot.from_x, soft(u)), lerpf(GY, -ROBOT_H - 40.0, pow(u, 1.5)))
	if _once("jump", Q.PURGE_JUMP_S):
		shake = 5.0
		_Sfx.play("boom", -4.0, 0.7)
		_Sfx.play("drop", -6.0, 0.6)
		for i in 30:
			var side: float = -1.0 if i % 2 == 0 else 1.0
			air.add(Vector2(robot.stop_x + side * rng.randf_range(4, 16), GY - 1.0), Vector2(side * rng.randf_range(30, 110), -rng.randf_range(2, 30)), rng.randf_range(0.4, 1.0), 1.0, Color(0.5, 0.5, 0.56, 0.6))
	if _once("shut", Q.PURGE_SHUT_S):
		_Sfx.play("clang", -6.0, 0.5)
		shake = maxf(shake, 1.5)


func _landed() -> void:
	shake = 9.0
	flash = 0.25
	_Sfx.play("ship_land", -2.0, 0.6)
	_Sfx.play("boom", -2.0, 0.5)
	_Sfx.play("drop", -4.0, 0.45)
	for i in 70:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		air.add(Vector2(robot.at.x + side * rng.randf_range(6, 20), GY - rng.randf_range(0, 4)), Vector2(side * rng.randf_range(40, 160), -rng.randf_range(4, 50)), rng.randf_range(0.5, 1.4), [1.0, 2.0][rng.randi() % 2], [Color(0.55, 0.55, 0.62, 0.7), Color("ffd08a"), Color(0.4, 0.4, 0.46, 0.6)][rng.randi() % 3])
	# every keeper flinches
	for d: Dictionary in pk:
		d["hop"] = 0.001
	mark("land")


func _stomp() -> void:
	shake = maxf(shake, 3.0)
	_Sfx.play("drop", -6.0, 0.4)
	_Sfx.play("q_servo", -18.0, 1.6)
	var fx_: float = robot.at.x + (8.0 if robot.leg == 1 else -6.0)
	for i in 10:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		air.add(Vector2(fx_ + side * rng.randf_range(2, 8), GY - 1.0), Vector2(side * rng.randf_range(20, 60), -rng.randf_range(2, 14)), rng.randf_range(0.4, 0.9), 1.0, Color(0.55, 0.55, 0.62, 0.6))


func _fire() -> void:
	beam_hit = robot.beam_end()
	flash = 1.0
	shake = 7.0
	field = 0.0
	robot.recoil = 7.0
	_Sfx.play("q_laser", 2.0, 0.6)
	_Sfx.play("q_blast", 0.0, 0.7)
	_Sfx.play("q_laser_hum", -2.0, 0.5)
	_Sfx.play("seal_shatter", -2.0, 0.8)
	# the field's near wall, in pieces
	for i in 60:
		air.add(Vector2(cage.x + rng.randf_range(-2, 2), rng.randf_range(CEIL_Y, GY)), Vector2(rng.randf_range(20, 180), rng.randf_range(-60, 60)), rng.randf_range(0.3, 0.9), 1.0, [Color("7fe0ff"), Color("e8fff6"), Color("3aa8ff")][rng.randi() % 3])
	mark("fire")


# --- the keepers in the cage -------------------------------------------------------------

func _keepers_in_cage(t_: float, delta: float) -> void:
	var Q = Quota
	var lo: float = cage.x + 6.0
	var hi: float = cage.y - 6.0
	var n: int = team.size()
	for i in n:
		var d: Dictionary = pk[i]
		if i < dead.size() and _is_dead(i):
			continue
		var x: float = tx[i]
		var v: float = d["v"]
		var sd: float = d["seed"]
		d["stun"] = maxf(0.0, d["stun"] - delta)
		var want: float = -1.0
		var speed: float = 80.0 + fposmod(sd * 7.3, 20.0)
		var pound: bool = false
		if t_ < Q.PURGE_FIELD_S + 0.25:
			want = x
		elif t_ < Q.PURGE_LAND_S:
			# run for it: a wall, mostly the other one next; the leader beats on the near one
			if i == 0 and t_ > 4.2:
				want = cage.x - 4.0
				pound = true
			else:
				if d["goal"] < 0.0:
					d["n"] += 1
					var near_lo: bool = x < (lo + hi) / 2.0
					var away: bool = (int(sd) + int(d["n"])) % 3 != 0
					d["goal"] = (cage.y + 4.0 if near_lo else cage.x - 4.0) if away else (cage.x - 4.0 if near_lo else cage.y + 4.0)
				want = d["goal"]
		else:
			# back into the corner, the leader in front; then the leader goes at it again
			var rank: int = n - 1 - i
			want = hi - rank * (8.0 if n > 4 else 11.0)
			speed = 40.0
			if i == 0 and t_ > 10.4 and t_ < 13.8:
				want = cage.x - 4.0
				pound = true
				speed = 95.0
			if i == 0 and _once("thrown", 13.8) and tx[0] < lo + 14.0:
				_zap(Vector2(cage.x, GY - 10.0), 1.0)
				d["v"] = 160.0
				v = 160.0
				d["stun"] = 0.6
				d["hop"] = 0.001
		if d["stun"] <= 0.0:
			var dir: float = signf(want - x)
			v = move_toward(v, dir * speed if absf(want - x) > 2.0 else 0.0, 600.0 * delta)
		else:
			v = move_toward(v, 0.0, 300.0 * delta)
		x += v * delta
		# the field throws back whoever touches it
		if field > 0.5 and (x <= lo or x >= hi):
			var wall: float = cage.x if x <= lo else cage.y
			x = clampf(x, lo, hi)
			d["goal"] = -1.0
			if d["hit"] <= 0.0:
				d["hit"] = 0.32 if pound else 0.5
				_zap(Vector2(wall, GY - 9.0 - fposmod(sd * 3.1 + t_ * 13.0, 8.0)), 0.6 if pound else 0.8)
				v = -signf(v) * (70.0 if not pound else 45.0)
				d["stun"] = 0.22 if pound else 0.4
		x = clampf(x, lo, hi)
		d["hit"] = maxf(0.0, d["hit"] - delta)
		d["v"] = v
		tx[i] = x
		# hops: the field coming down, the landing, the throw
		if d["hop"] > 0.0:
			d["hop"] += delta
			d["jy"] = -sin(clampf(d["hop"] / 0.35, 0.0, 1.0) * PI) * 7.0
			if d["hop"] > 0.35:
				d["hop"] = 0.0
				d["jy"] = 0.0
		if _once("flinch%d" % i, Q.PURGE_FIELD_S + 0.05 * i):
			d["hop"] = 0.001


func _is_dead(i: int) -> bool:
	for dd: Dictionary in dead:
		if dd["i"] == i:
			return true
	return false


# Somebody hits the field: it lights where they touched, sparks, a crackle.
func _zap(at: Vector2, k: float) -> void:
	hits.append({"p": at, "t": 0.0})
	for n in int(10 * k) + 4:
		var a: float = rng.randf() * TAU
		air.add(at, Vector2(cos(a), sin(a)) * rng.randf_range(20, 70) * k, rng.randf_range(0.15, 0.4), 1.0, [Color("7fe0ff"), Color("e8fff6")][rng.randi() % 2])
	_Sfx.play("seal_zap", -10.0 + 6.0 * k, rng.randf_range(0.9, 1.2))
	shake = maxf(shake, 1.2 * k)


# The beam's front reaching each keeper: unmade, top to bottom, fast.
func _dead(delta: float) -> void:
	if beam_reach > 0.0:
		var mz: Vector2 = robot.muzzle()
		var front: float = lerpf(mz.x, robot.beam_end().x, beam_reach)
		for i in team.size():
			if not _is_dead(i) and front >= tx[i] - 4.0:
				_unmake(i)
	for d: Dictionary in dead:
		d["t"] += delta
		var k: float = clampf(d["t"] / 0.45, 0.0, 1.0)
		var top: float = GY - float(d["h"]) - 1.0 + float(d["jy"])
		d["cut"] = lerpf(top, GY + 1.0, k * k * (3.0 - 2.0 * k))
		d["m"].set_shader_parameter("cut", round(world.position.y + d["cut"] * world.scale.y))
		d["m"].set_shader_parameter("clock", clock)
		var ghost: float = clampf(1.0 - (d["t"] - 1.2) / 2.2, 0.0, 1.0) * 0.8
		d["m"].set_shader_parameter("ghost", ghost)
		if ghost <= 0.0 and k >= 1.0:
			d["g"].visible = false      # nothing left of them, not even the line's last pixels
		if k < 1.0:
			for n in 3:
				air.add(Vector2(d["x"] + rng.randf_range(-6, 6), d["cut"] + rng.randf_range(-3, 3)), Vector2(rng.randf_range(60, 200), rng.randf_range(-40, 20)), rng.randf_range(0.4, 1.2), 1.0, [Color("ffd08a"), Color("ff7a40"), Color("fff4e0")][rng.randi() % 3])
		if d["t"] > 0.6 and _ash_at(d["x"]) > 0.5 and rng.randf() < delta * 5.0:
			air.add(Vector2(d["x"] + rng.randf_range(-5, 5), GY - 2.0), Vector2(rng.randf_range(-3, 3), -rng.randf_range(6, 14)), rng.randf_range(1.2, 2.2), 1.0, Color(0.55, 0.55, 0.6, 0.5))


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
	m.set_shader_parameter("line_col", Color("fff4e0"))
	m.set_shader_parameter("holo", Color("ff8a5c"))
	m.set_shader_parameter("cut", round(world.position.y + (GY - p.tall - 1.0) * world.scale.y))
	g.material = m
	folk.add_child(g)
	p.reparent(g)
	var jy: float = pk[i]["jy"] if i < pk.size() else 0.0
	dead.append({"i": i, "g": g, "m": m, "t": 0.0, "x": tx[i], "h": p.tall, "jy": jy, "cut": GY - p.tall})
	scorch.append(tx[i])
	scorch_a.append(1.0)
	mark("zap%d" % i)


# The keeper's (player one's) words, over their head, wherever the shot is.
func _mouth(_who: String) -> Vector2:
	if team.is_empty():
		return V / 2.0
	var p: Vector2 = Vector2(tx[0], GY - team[0].tall - 6.0)
	return (world.position + p * world.scale).clamp(Vector2(40, 30), V - Vector2(40, 30))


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
		"purge", "after":
			goal = W - V.x
	var rate: float = 1.8
	cam = goal if delta <= 0.0 else lerpf(cam, goal, 1.0 - exp(-delta * rate))
	shake = maxf(0.0, shake - delta * 5.0)
	var sh := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake if shake > 0.05 else Vector2.ZERO
	if step in ["purge", "after"]:
		# the robot's shots: cut, whole-pixel zooms, kept inside the room
		var z: float = float(shot_zoom)
		var f: Vector2 = _shot_at(shot_on)
		var half: Vector2 = V / (2.0 * z)
		f.x = clampf(f.x, half.x, W - half.x)
		f.y = clampf(f.y, half.y, 240.0 - half.y)
		world.scale = Vector2(z, z)
		world.position = (V / 2.0 - f * z + sh * z).round()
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
	bin.position = Vector2(round(crate_x), BELT_TOP)
	bin_front.position = bin.position
	heap.position = bin.position + Vector2(0, -2)


func _team(delta: float) -> void:
	if step in ["purge", "after"]:
		_team_caged(delta)
		return
	var near_tank: float = 0.0
	for x: float in TANK_X:
		near_tank = maxf(near_tank, clampf(1.0 - absf(kx - x) / 70.0, 0.0, 1.0))
	folk.modulate = Color(0.86, 0.88, 0.94).lerp(Color(0.80, 1.0, 0.95), near_tank * 0.8)
	for i in team.size():
		var p = team[i]
		var x0: float = tx[i]
		var y: float = GY
		if step == "arrive":
			var hx: float = -14.0 + (i % 4) * 9.0 - (i / 4) * 4.0
			var on := Vector2(crate_x + hx, BELT_TOP - 7.0 - (i / 4) * 2.0)
			var off := Vector2(_out_x(i), GY)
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
			tx[i] = maxf(tx[i], HEAP_TO + 30.0)
			p.vel = Vector2(clampf((tx[i] - x0) / maxf(delta, 0.001), -SPEED, SPEED), 0)
		if step == "logs":
			p.vel = Vector2.ZERO
		p.position = Vector2(round(tx[i]), round(y))
		p.tick(delta)


# In the cage: where _keepers_in_cage put them, facing the robot once it is
# down, trembling while it comes.
func _team_caged(delta: float) -> void:
	var t_: float = purge_t
	var landed: bool = t_ >= Quota.PURGE_LAND_S
	var hush: bool = t_ >= Quota.PURGE_HUSH_S
	var near_r: float = robot.charge if t_ >= Quota.PURGE_CHARGE_S else 0.0
	folk.modulate = Color(0.86, 0.88, 0.94).lerp(Color(1.0, 0.55, 0.45), near_r * 0.7)
	for i in team.size():
		var p = team[i]
		var d: Dictionary = pk[i] if i < pk.size() else {"v": 0.0, "jy": 0.0}
		var shiver: float = 0.0
		if landed and not hush and absf(d["v"]) < 5.0:
			shiver = round(sin(clock * 38.0 + i * 2.3) * 0.6)
		p.position = Vector2(round(tx[i] + shiver), round(GY + float(d["jy"])))
		var v: float = d["v"]
		p.vel = Vector2(v, 0) if absf(v) > 6.0 else (Vector2(-7.0 if p.flies else 0.0, 0) if landed else Vector2.ZERO)
		p.tick(delta if not hush else delta * 0.2)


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
	if step in ["purge", "after"]:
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
	# the speaker's song and the tanks' themes go with the room, as the robot
	# would have stopped them (else they play on into the launch)
	var m = j.music
	if m != null and is_instance_valid(m) and m.has_method("vstop"):
		m.vstop("pa", 0.6)
		for i in tanks.size():
			m.vstop("tank%d" % i, 0.6)
	if m != null and is_instance_valid(m) and m.cue == "purge":
		m.play("", 0.0, 0.0, 0.6)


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


# Over everything in the ship: the belt, the dock, the arm, the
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
		# where the robot's beam left the keepers: a burn on the floor
		for c in s.scorch.size():
			var x: float = s.scorch[c]
			var sa: float = s.scorch_a[c] if c < s.scorch_a.size() else 1.0
			if sa <= 0.0:
				continue
			draw_rect(Rect2(round(x) - 7, s.GY - 1, 14, 2), Color(0.04, 0.03, 0.03, 0.75 * sa))
			draw_rect(Rect2(round(x) - 4, s.GY - 2, 8, 1), Color(0.04, 0.03, 0.03, 0.6 * sa))
			# what is left of the keeper: a little heap of ash
			var ah: int = int(round(4.0 * sa))
			for k in ah:
				draw_rect(Rect2(round(x) - 3 + k, s.GY - 2 - k, 7 - k * 2, 1), Color(0.42, 0.4, 0.42, sa).lerp(Color(0.62, 0.6, 0.6, sa), k * 0.4))
			for n in 3:
				if fposmod(s.clock * 1.3 + n * 0.37 + x * 0.01, 1.0) < 0.5:
					draw_rect(Rect2(round(x) - 5 + n * 4, s.GY - 1 - (n % 2), 1, 1), Color(1.0, 0.55, 0.25, 0.95 * sa * sa))
		# the cleaner's flap at the foot of the end wall
		if s.flap > 0.0:
			var fx_: float = s.FLAP_X
			var fy: float = s.GY - s.FLAP_H
			draw_rect(Rect2(fx_ - 1, fy - 2, s.FLAP_W + 2, s.FLAP_H + 2), Color("151a22"))
			draw_rect(Rect2(fx_ - 1, fy - 2, s.FLAP_W + 2, 1), Color("76828f"))
			for k in range(0, int(s.FLAP_W) + 2, 4):
				draw_rect(Rect2(fx_ - 1 + k, fy - 1, 2, 1), Color("f2b632"))
			draw_rect(Rect2(fx_, fy, s.FLAP_W, s.FLAP_H), Color("020306"))
			var shut: float = round(s.FLAP_H * (1.0 - s.flap))
			if shut >= 1.0:
				draw_rect(Rect2(fx_, fy, s.FLAP_W, shut), Color("2a313d"))
				draw_rect(Rect2(fx_, fy + shut - 1, s.FLAP_W, 1), Color("46505e"))
		# the system console's screen: idle lines, or the logs running
		var sr: Rect2 = s.TERM_SCREEN
		var on: bool = s.step == "logs"
		for row in range(4):
			var lw: float = fmod(17.0 + row * 7.0 + (s.clock * 9.0 if on else 0.0) * (row + 1), sr.size.x - 6.0) + 3.0
			draw_rect(Rect2(sr.position.x + 2, sr.position.y + 3 + row * 4, lw, 1), Color(0.37, 0.96, 0.66, 0.55 if on else 0.25))
		if fposmod(s.clock, 1.0) < 0.5:
			draw_rect(Rect2(sr.position.x + 2, sr.position.y + 18, 2, 2), Color(0.62, 0.96, 0.78, 0.9))
		# the end wall where the beam hit
		if s.wall_heat > 0.0:
			var he: Vector2 = s.beam_hit
			for r: Array in [[22.0, 0.10], [13.0, 0.25], [6.0, 0.6]]:
				draw_rect(Rect2(he.x + 2.0 - r[0] * 0.4, he.y - r[0], r[0] * 0.8, r[0] * 2.0), Color(1.0, 0.45, 0.2, r[1] * s.wall_heat))


# The field round the keepers (#486 notes 2): an emitter at the ceiling and
# one on the floor for each wall, a sheet of light between them, lit where a
# keeper hits it.
class _Field extends Node2D:
	var s

	const BOX_H := 46.0                  # the cell's height over the floor

	func _draw() -> void:
		if s.emit <= 0.0:
			return
		var top: float = s.CEIL_Y
		var floor_: float = s.GY
		var lid: float = floor_ - BOX_H
		var x0: float = round(s.cage.x)
		var x1: float = round(s.cage.y)
		var drop: float = round(lerpf(-BOX_H, 0.0, s.soft(s.emit)))
		var lit: float = s.field
		if s.emit >= 1.0 and lit <= 0.0 and s.purge_t < s.Quota.PURGE_FIRE_S:
			lit = 0.25 * (0.5 + 0.5 * sin(s.clock * 40.0))
		var fl: float = lit * (0.85 + 0.15 * sin(s.clock * 23.0))
		var y0: float = lid + drop
		# the cell: a pale sheet over all of it, a honeycomb running over the sheet
		if lit > 0.0:
			draw_rect(Rect2(x0, y0, x1 - x0, floor_ - y0), Color(0.3, 0.75, 1.0, 0.07 * fl))
			var sweep: float = fposmod(s.clock * 60.0, (x1 - x0) + 60.0) - 30.0 + x0
			var row: int = 0
			var y: float = y0 + 3.0
			while y < floor_ - 2.0:
				var x: float = x0 + 3.0 + (3.0 if row % 2 == 0 else 0.0)
				while x < x1 - 3.0:
					var near: float = clampf(1.0 - absf(x - sweep) / 22.0, 0.0, 1.0)
					draw_rect(Rect2(x, y, 3, 1), Color(0.55, 0.9, 1.0, (0.12 + 0.4 * near) * fl))
					x += 6.0
				y += 4.0
				row += 1
			# its edges: a bright core and a glow, the top and both walls
			for e: Array in [[2.0, 0.14], [1.0, 0.3]]:
				var g: float = e[0]
				var c := Color(0.45, 0.85, 1.0, e[1] * fl)
				draw_rect(Rect2(x0 - g, y0 - g, x1 - x0 + g * 2.0 + 1.0, g * 2.0 + 1.0), c)
				draw_rect(Rect2(x0 - g, y0, g * 2.0 + 1.0, floor_ - y0), c)
				draw_rect(Rect2(x1 - g, y0, g * 2.0 + 1.0, floor_ - y0), c)
			var core := Color(0.85, 0.97, 1.0, 0.85 * fl)
			draw_rect(Rect2(x0, y0, x1 - x0 + 1.0, 1), core)
			draw_rect(Rect2(x0, y0, 1, floor_ - y0), core)
			draw_rect(Rect2(x1, y0, 1, floor_ - y0), core)
			var band: float = y0 + fposmod(s.clock * 50.0, (floor_ - y0) + 30.0) - 15.0
			if band > y0 and band < floor_ - 5.0:
				for xx: float in [x0, x1]:
					draw_rect(Rect2(xx - 2, round(band), 5, 5), Color(0.8, 0.97, 1.0, 0.4 * fl))
		# the emitters: rods out of the ceiling to the cell's top corners, plates on the floor
		for xx: float in [x0, x1]:
			draw_rect(Rect2(xx - 1, 0, 3, y0 - 2.0), Color("1d232d"))
			draw_rect(Rect2(xx, 0, 1, y0 - 2.0), Color("2a313d"))
			draw_rect(Rect2(xx - 4, y0 - 5, 9, 4), Color("151a22"))
			draw_rect(Rect2(xx - 4, y0 - 5, 9, 1), Color("76828f"))
			draw_rect(Rect2(xx - 4, floor_ - 3, 9, 3), Color("151a22"))
			draw_rect(Rect2(xx - 4, floor_ - 3, 9, 1), Color("76828f"))
			var on := Color(0.5, 0.9, 1.0, 0.95 * lit)
			draw_rect(Rect2(xx - 2, y0 - 2, 5, 1), on)
			draw_rect(Rect2(xx - 2, floor_ - 4, 5, 1), on)
		# where it was hit
		for h: Dictionary in s.hits:
			var k: float = clampf(h["t"] / 0.4, 0.0, 1.0)
			var p: Vector2 = (h["p"] as Vector2).round()
			var r: float = 2.0 + k * 12.0
			draw_rect(Rect2(p.x - 1, p.y - r, 3, r * 2.0), Color(0.8, 0.97, 1.0, 0.7 * (1.0 - k)))
			for a in 6:
				var ang: float = a * TAU / 6.0
				draw_rect(Rect2((p + Vector2(cos(ang) * r * 0.5, sin(ang) * r)).round(), Vector2(2, 1)), Color(0.6, 0.92, 1.0, 0.8 * (1.0 - k)))


# The cleanup robot (#486 notes 2): a Halcyon machine four keepers tall, on
# two thick legs, a turret head with a red visor slit, a cannon for its near
# arm. Drawn in code in the ship's pixels, facing right; `at` is between its
# feet. Also draws the ceiling's hatch it drops through and its beam.
class _Robot extends Node2D:
	var s
	var at: Vector2 = Vector2.ZERO
	var from_x: float = 0.0
	var stop_x: float = 0.0
	var target: Vector2 = Vector2.ZERO    # where the cannon points once levelled
	var lid: float = 0.0                 # the ceiling's hatch, open 0..1
	var crouch: float = 0.0              # 0 standing .. 1 down from the fall
	var lift: float = 0.0                # the stepping foot's lift 0..1
	var leg: int = 0                     # which foot steps
	var visor: float = 0.0
	var flare: float = 0.0
	var cannon: float = 0.0              # 0 down by its side .. 1 on the keepers
	var body: bool = false               # drawn (the hatch draws without it)
	var charge: float = 0.0
	var recoil: float = 0.0
	var clock: float = 0.0

	const K := 1.35                      # its drawing's scale, over the numbers below
	const OUT := Color("05060a")
	const HULL := Color("2a313d")
	const HULL_D := Color("1d232d")
	const HULL_L := Color("46505e")
	const EDGE := Color("8a96a3")
	const AMBER := Color("f2b632")
	const AMBER_D := Color("a8721c")

	# A point of the drawing: from the feet, the hip's points sink with the crouch.
	func q(x: float, y: float, on_hip: bool = true) -> Vector2:
		var base := Vector2(at.x, at.y + (crouch * 7.0 - 26.0) * K if on_hip else at.y)
		return (base + Vector2(x, y) * K).round()

	func shoulder() -> Vector2:
		return q(9, -15)

	func aim() -> Vector2:
		var down := Vector2(cos(PI * 0.45), sin(PI * 0.45))
		var on: Vector2 = (target - shoulder()).normalized() if target != Vector2.ZERO else Vector2.RIGHT
		var u: float = s.soft(cannon)
		return down.slerp(on, u).normalized()

	func muzzle() -> Vector2:
		return (shoulder() + aim() * (12.0 + 12.0 * s.soft(cannon)) * K).round()

	# Where the beam stops: the end wall, or the floor.
	func beam_end() -> Vector2:
		var m: Vector2 = muzzle()
		var d: Vector2 = aim()
		var tx_: float = (s.CAGE_R + 6.0 - m.x) / maxf(0.001, d.x)
		var ty: float = (s.GY - 2.0 - m.y) / d.y if d.y > 0.001 else INF
		return m + d * minf(tx_, ty)

	func _limb(a: Vector2, b: Vector2, w: float, col: Color, lit: Color) -> void:
		draw_line(a, b, OUT, round(w * K) + 2.0)
		draw_line(a, b, col, round(w * K))
		draw_line(a + Vector2(-1, -1), b + Vector2(-1, -1), lit, 1.0)

	func _box(r: Rect2, col: Color, top: Color) -> void:
		draw_rect(r.grow(1), OUT)
		draw_rect(r, col)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), top)

	func _rq(x: float, y: float, w: float, h: float) -> Rect2:
		var a: Vector2 = q(x, y)
		return Rect2(a, (Vector2(w, h) * K).round())

	func _disc(c: Vector2, r: float, col: Color) -> void:
		for y in range(-int(r), int(r) + 1):
			var hw: float = floor(sqrt(maxf(0.0, r * r - y * y)) + 0.35)
			draw_rect(Rect2(c.x - hw, c.y + y, hw * 2.0 + 1.0, 1), col)

	func _draw() -> void:
		_hatch()
		if not body:
			return
		# the far leg and the far arm, darker
		_leg(0, HULL_D, HULL)
		var fs: Vector2 = q(-7, -19)
		var el: Vector2 = q(-10, -6)
		var hand: Vector2 = q(-9, 4 - crouch * 2.0)
		_limb(fs, el, 4.0, HULL_D, HULL)
		_limb(el, hand, 3.0, HULL_D, HULL)
		draw_rect(Rect2(hand + Vector2(-4, 0), Vector2(2, 6)), EDGE)
		draw_rect(Rect2(hand + Vector2(2, 0), Vector2(2, 6)), EDGE)
		# the pack on its back, an exhaust
		_box(_rq(-21, -26, 6, 18), HULL_D, HULL_L)
		var ex: Vector2 = q(-20, -31)
		draw_rect(Rect2(ex, Vector2(3, 6)), HULL_L)
		var puff: float = 0.5 + 0.5 * sin(clock * 6.0)
		draw_rect(Rect2(ex + Vector2(0, -1), Vector2(3, 1)), Color(1.0, 0.5, 0.25, 0.6 * puff))
		# the hips and the chest
		_box(_rq(-10, -5, 20, 7), HULL_D, HULL_L)
		var c: Rect2 = _rq(-15, -29, 28, 25)
		_box(c, HULL, EDGE)
		draw_rect(Rect2(c.position + Vector2(0, 1), Vector2(c.size.x, 4)), HULL_L)
		draw_rect(Rect2(c.position + Vector2(c.size.x - 3, 1), Vector2(3, c.size.y - 1)), HULL_D)
		# the company's band, striped
		var band: Rect2 = _rq(-15, -13, 28, 4)
		draw_rect(band, AMBER)
		for k in range(0, int(band.size.x) + 6, 5):
			draw_line(Vector2(band.position.x + k, band.end.y - 1), Vector2(band.position.x + k + 4, band.position.y), Color("151a22"), 2.0)
		draw_rect(Rect2(band.position.x, band.end.y, band.size.x, 1), AMBER_D)
		draw_rect(Rect2(band.position.x - 1, band.position.y, 1, band.size.y), OUT)
		draw_rect(Rect2(band.end.x, band.position.y, 1, band.size.y), OUT)
		# its mark, its vents
		var mk: Vector2 = q(-12, -24)
		draw_rect(Rect2(mk, Vector2(11, 7)), Color("151a22"))
		s.pixel_text(self, "HM", mk + Vector2(1, 1), AMBER)
		for k in 3:
			draw_rect(Rect2(q(-12, -6) + Vector2(0, k * 2 - 4), Vector2(round(10 * K), 1)), HULL_D)
		# the head: a turret on the chest's front, the visor a slit across it
		var hd := PackedVector2Array([q(-3, -37), q(9, -37), q(15, -33), q(14, -29), q(-3, -29)])
		var hdo := PackedVector2Array([q(-3, -37) + Vector2(-1, -1), q(9, -37) + Vector2(0, -1), q(15, -33) + Vector2(1, 0), q(14, -29) + Vector2(1, 1), q(-3, -29) + Vector2(-1, 1)])
		draw_colored_polygon(hdo, OUT)
		draw_colored_polygon(hd, HULL)
		draw_rect(Rect2(q(-3, -37), Vector2(round(12 * K), 1)), EDGE)
		draw_rect(Rect2(q(-3, -30), Vector2(round(17 * K), 1)), HULL_D)
		var vr := Rect2(q(3, -34), Vector2(round(11 * K), 2))
		draw_rect(vr.grow(1), OUT)
		draw_rect(vr, Color("1a0606"))
		if visor > 0.0:
			var w: float = round(vr.size.x * minf(1.0, visor * 1.6))
			var pulse: float = 0.85 + 0.15 * sin(clock * 9.0)
			for r: Array in [[12.0, 0.05], [7.0, 0.10], [3.0, 0.2]]:
				draw_rect(Rect2(vr.position.x - r[0], vr.position.y - r[0] * 0.4, w + r[0] * 2.0, 2 + r[0] * 0.8), Color(1.0, 0.15, 0.08, r[1] * visor))
			draw_rect(Rect2(vr.position, Vector2(w, 2)), Color(1.0, 0.16, 0.1, visor * pulse))
			draw_rect(Rect2(vr.position + Vector2(1, 0), Vector2(maxf(0.0, w - 2.0), 1)), Color(1.0, 0.8, 0.65, visor * pulse))
		if flare > 0.0:
			var fc: Vector2 = vr.get_center()
			var fw: float = round(22.0 * flare) + 3.0
			draw_rect(Rect2(fc.x - fw, fc.y - 1, fw * 2.0, 2), Color(1.0, 0.35, 0.25, 0.5 * flare))
			draw_rect(Rect2(fc.x - fw * 0.6, fc.y - 0.5, fw * 1.2, 1), Color(1.0, 0.85, 0.75, 0.9 * flare))
		# the near leg
		_leg(1, HULL, HULL_L)
		# the cannon arm: the barrel from the shoulder, the shoulder over it
		var sh: Vector2 = shoulder()
		var dir: Vector2 = aim()
		var side := Vector2(-dir.y, dir.x)
		var mz: Vector2 = muzzle()
		var back: Vector2 = sh - dir * 4.0 * K
		var r0: float = 4.5 * K
		var r1: float = 3.5 * K
		draw_colored_polygon(PackedVector2Array([back + side * (r0 + 1) - dir, mz + side * (r1 + 1) + dir, mz - side * (r1 + 1) + dir, back - side * (r0 + 1) - dir]), OUT)
		draw_colored_polygon(PackedVector2Array([back + side * r0, mz + side * r1, mz - side * r1, back - side * r0]), HULL_D)
		draw_line(back - side * (r0 - 1), mz - side * (r1 - 1), HULL_L, 1.0)
		for k in [0.45, 0.72]:
			var qq: Vector2 = back.lerp(mz, k)
			draw_line(qq + side * r0, qq - side * r0, AMBER_D, 2.0)
		_disc(mz, round(3.5 * K), OUT)
		_disc(mz, round(2.5 * K), Color("3a0d0a"))
		_disc(sh, round(6.0 * K), OUT)
		_disc(sh, round(6.0 * K) - 1.0, HULL)
		_disc(sh + Vector2(-2, -2), 2.0, HULL_L)
		# the charge at its muzzle
		if charge > 0.0:
			var pulse2: float = 0.8 + 0.2 * sin(clock * (10.0 + charge * 40.0))
			for r: Array in [[30.0, 0.06], [18.0, 0.12], [10.0, 0.3], [6.0, 0.6], [3.0, 1.0]]:
				var rr: float = r[0] * (0.25 + charge)
				var col := Color(1.0, 0.35 + (0.6 if r[1] >= 0.6 else 0.0), 0.25 + (0.6 if r[1] >= 1.0 else 0.0), r[1] * charge * pulse2)
				_disc(mz, round(rr), col)
		# the beam
		if s.beam > 0.0:
			var to: Vector2 = mz.lerp(beam_end(), s.beam_reach)
			var wob: float = 1.0 + 0.12 * sin(clock * 70.0)
			var k2: float = s.beam
			for b: Array in [[46.0, Color(1.0, 0.2, 0.1, 0.12)], [30.0, Color(1.0, 0.3, 0.15, 0.3)], [18.0, Color(1.0, 0.6, 0.35, 0.8)], [9.0, Color(1.0, 0.92, 0.8, 1.0)], [3.0, Color(1, 1, 1, 1)]]:
				var th: float = round(b[0] * k2 * wob)
				if th >= 1.0:
					draw_line(mz, to, b[1], th)
			for r: Array in [[30.0, 0.15], [18.0, 0.4], [9.0, 0.9]]:
				_disc(to.round(), round(r[0] * k2 * wob), Color(1.0, 0.85, 0.6, r[1]))
			_disc(mz, round(12.0 * k2), Color(1.0, 0.95, 0.85, 0.9))

	# A leg: thigh from the hip forward to the knee, shin back down to the foot.
	func _leg(i: int, col: Color, lit: Color) -> void:
		var off: float = -6.0 if i == 0 else 6.0
		var up: float = lift * 8.0 if leg == i else 0.0
		var fwd: float = lift * 5.0 if leg == i else 0.0
		var foot: Vector2 = q(off + fwd, -up, false)
		var hp: Vector2 = q(off * 0.6, 0)
		var knee: Vector2 = ((foot + hp) / 2.0 + Vector2(5.0 + crouch * 4.0, crouch * 2.0) * K).round()
		_limb(hp, knee, 6.0, col, lit)
		_limb(knee, foot + Vector2(0, -3), 5.0, col, lit)
		_disc(knee, round(3.0 * K), OUT)
		_disc(knee, round(3.0 * K) - 1.0, lit)
		# the foot: a wide plate, toes forward
		var f := Rect2(foot + Vector2(-7, -4) * K, (Vector2(16, 4) * K).round())
		f.position = f.position.round()
		draw_rect(f.grow(1), OUT)
		draw_rect(f, col)
		draw_rect(Rect2(f.position, Vector2(f.size.x, 1)), lit)
		draw_rect(Rect2(f.end.x - 4, f.position.y + 1, 4, f.size.y - 1), AMBER_D)

	# The slot in the ceiling it comes through.
	func _hatch() -> void:
		if lid <= 0.0:
			return
		var hx: float = round(from_x)
		var cy: float = s.CEIL_Y
		draw_rect(Rect2(hx - 32, 0, 64, cy + 1), Color("020306"))
		var dw: float = round(32.0 * (1.0 - lid))
		draw_rect(Rect2(hx - 32, cy - 2, dw, 3), Color("2a313d"))
		draw_rect(Rect2(hx + 32 - dw, cy - 2, dw, 3), Color("2a313d"))
		draw_rect(Rect2(hx - 33, cy + 1, 66, 1), Color(1.0, 0.25, 0.15, 0.6 * lid * (0.6 + 0.4 * sin(clock * 5.0))))


# The little cleaner (#486 notes 3): a squat company bot on four wheels, a
# lamp for an eye, a nozzle in front, an aerial with a blinking light. Drawn
# in code, facing `clean.face`; `clean.x` is its middle on the floor. It goes
# in and out of its flap under the end wall's own shadow: past the flap it
# is not drawn.
class _Cleaner extends Node2D:
	var s

	const OUT := Color("05060a")

	func _draw() -> void:
		var c: Dictionary = s.clean
		if c.is_empty():
			return
		var f: float = c["face"]
		var x: float = round(c["x"])
		var y: float = s.GY - c["bob"]
		var clip: float = s.FLAP_X
		# body: 14 wide, a low dome
		var rows: Array = [[-5, 4], [-6, 6], [-7, 7], [-7, 7], [-7, 7], [-7, 7]]
		for k in rows.size():
			var yy: float = y - 8.0 + k
			var a: float = x + rows[k][0]
			var b: float = x + rows[k][1]
			_span(a - 1, b + 1, yy - (1 if k == 0 else 0), OUT, clip)
		for k in rows.size():
			var yy: float = y - 8.0 + k
			var col: Color = Color("c9c2a8") if k < 2 else Color("9e977f")
			if k == 3:
				col = Color("f2b632")
			if k == 4:
				col = Color("151a22")
			_span(x + rows[k][0], x + rows[k][1], yy, col, clip)
		# wheels
		for wx: float in [-5.0, -1.0, 3.0]:
			_span(x + wx, x + wx + 2.0, y - 2.0, Color("2a313d"), clip)
			_span(x + wx, x + wx + 2.0, y - 1.0, OUT, clip)
		# the eye and the nozzle, in front
		_span(x + f * 4.0 - (1.0 if f < 0.0 else 0.0), x + f * 4.0 + (0.0 if f < 0.0 else 1.0), y - 7.0, Color("7fe0ff"), clip)
		var nx: float = x + f * 8.0
		_span(minf(nx, nx - f * 2.0), maxf(nx, nx - f * 2.0), y - 3.0, Color("46505e"), clip)
		_span(nx - (1.0 if f < 0.0 else 0.0), nx + (0.0 if f < 0.0 else 1.0), y - 2.0, Color("2a313d"), clip)
		# aerial
		_span(x - f * 3.0, x - f * 3.0, y - 11.0, Color("46505e"), clip)
		_span(x - f * 3.0, x - f * 3.0, y - 10.0, Color("46505e"), clip)
		if fposmod(s.clock * 2.0, 1.0) < 0.5:
			_span(x - f * 3.0, x - f * 3.0, y - 12.0, Color("ff5a3c"), clip)

	# One row of pixels from a to b (inclusive), left of `clip` only.
	func _span(a: float, b: float, y: float, col: Color, clip: float) -> void:
		var lo: float = minf(a, b)
		var hi: float = minf(maxf(a, b), clip - 1.0)
		if hi < lo:
			return
		draw_rect(Rect2(lo, y, hi - lo + 1.0, 1), col)


# The rooms with their lights off: black over the picture, column by column
# (the keepers walk in front of it). The bridge's window stays clear: space
# has its own light.
class _Dark extends Node2D:
	var s

	func _draw() -> void:
		# what is in view, zoomed or not
		var z: float = maxf(0.01, s.world.scale.x)
		var left: float = -s.world.position.x / z
		var x0: int = int(floor(left / 2.0)) * 2 - 2
		var x1: int = int(left + s.V.x / z) + 4
		var win: Rect2 = s.WIN
		for x in range(x0, x1, 2):
			var a: float = s.darkness(float(x) + 1.0)
			if a <= 0.004:
				continue
			var c := Color(0.0, 0.0, 0.01, a)
			if x + 2 > win.position.x and x < win.end.x:
				draw_rect(Rect2(x, -20, 2, win.position.y + 20), c)
				draw_rect(Rect2(x, win.end.y, 2, 300.0 - win.end.y), c)
			else:
				draw_rect(Rect2(x, -20, 2, 320), c)


# The tanks' lamps: a cold cone from the ceiling down over each tank.
class _LampFx extends Node2D:
	var s

	func _init() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _draw() -> void:
		if s.hall_lit >= 1.0:
			return
		for i in s.lamp.size():
			var p: float = s.lamp[i] * (1.0 - s.hall_lit)
			if p <= 0.01:
				continue
			var x: float = s.TANK_X[i]
			draw_rect(Rect2(x - 4, 15, 8, 2), Color(0.75, 0.95, 1.0, 0.9 * p))
			var y: float = 17.0
			while y < s.GY:
				var u: float = (y - 17.0) / (s.GY - 17.0)
				var half: float = 4.0 + u * 40.0
				var a: float = p * 0.07 * (1.0 - u * 0.6)
				draw_rect(Rect2(round(x - half), y, round(half * 2.0), 2), Color(0.55, 0.9, 1.0, a))
				y += 2.0
			draw_rect(Rect2(x - 46, s.GY - 1, 92, 2), Color(0.55, 0.9, 1.0, 0.12 * p))
