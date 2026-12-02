extends Node2D

# The lava breaks through at the surface (#406, #403; End game 2.0 map #363).
# Values in data/surface_breach.gd.
#
# The rising lava (endgame/rising_lava.gd) reaching the surface no longer ends
# the run at once. Instead, on every peer:
#
#   break   the ground round the dome splits: jagged cracks race out from a
#           few points beside the dome, glowing from below, lava bursts up out
#           of them, a roar and a heave (BREAK_S).
#   beat    the narrator's beat (data/beats.gd surface_breach, [DRAFT]): it's
#           time to go. Beats pause the game, so the breakthrough holds still
#           behind the box and the reading isn't taken from the window.
#   window  WINDOW_S to board the ship at the dome's hatch (endgame/ship.gd):
#           boarding works as ever (the escape ending for the boss state).
#           The cracks run on toward the ship, lava spills over the ground,
#           eruptions come faster; over the last part the ship trembles on its
#           legs and the tremor grows. No HUD timer: the ground says it.
#   wreck   nobody boarded: the host ends the run (Storymode.too_late
#           "surface"). The too-late ending's scene (#434, the same after a
#           suit death; endings/ending_director.gd) has, on every peer, the
#           wreck: the ground under the ship gives way into a lava pool, the
#           ship tilts, burns, breaks in two in an explosion and sinks
#           (ship.wreck()); fire and smoke after. Then the horror bursts out.
#
# The host decides: it plays the beat (StoryBeats.play_now, for the team
# online), opens the window and ends it (RisingLava breach_window() /
# breach_lost(), Data team1.story.floodstate "breach" -> "window" ->
# "surfaced", sent with StoryNet.flood_state). Clients follow those states;
# the wreck comes to them as a step of the ending's scene (ending_director._net_scene).
# A keeper who boards in the window ends the run for everyone (the ship's
# co-op rules), and the window stops.
#
# Saves: a load in "breach" or "window" shows the ground already broken and
# opens a fresh window once play can go on (the beat only if it never closed);
# a load in "surfaced" (the run was being lost) loses it again at once.
#
# Hooks (for the music, #405), every peer:
#   SurfaceBreach.find()            the node, once the lava reached the surface
#   SurfaceBreach.phase_now()       "" | break | beat | window | wreck
#   breach_started(live)            the lava broke through (live: now, not a load)
#   window_opened(seconds)          the boarding window starts
#   window_closed(why)              "boarded" (an ending started), "lost" (time ran out)
#   ship_destroyed()                the blast that breaks the ship
#   ship_gone()                     the wreck is under the lava

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const Ship = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
static var _Ship = Ship  # calls go through this: lazy_preload makes const-preload calls slow
const Sfx = preload("res://mods-unpacked/flantor-StoryMode/boss/sfx.gd")
static var _Sfx = Sfx  # calls go through this: lazy_preload makes const-preload calls slow
const BR = preload("res://mods-unpacked/flantor-StoryMode/data/surface_breach.gd")

const NAME := "StorySurfaceBreach"
# The lava field's colours (lava/lava_field.gd).
const COL_CORE := Color("ffd23e")
const COL_HOT := Color("ff8a1c")
const COL_BODY := Color("e8430e")
const COL_DEEP := Color("9c1d0a")
const COL_CRUST := Color("3a0d0a")
const COL_SPLIT := Color("0a0612")
const COL_SMOKE := Color(0.13, 0.09, 0.12)
const SPAN := 560.0                  # px either side of the dome drawn
const POOL_GROW_S := 7.0             # a pool's reach grows over this long

signal breach_started(live: bool)
signal window_opened(seconds: float)
signal window_closed(why: String)
signal ship_destroyed()
signal ship_gone()

static var events: Array = []       # playtests: {"what", ...}

var phase: String = ""
var t: float = 0.0                   # seconds since the break (unpaused)
var window_t: float = -1.0           # seconds into the window
var wreck_t: float = -1.0
var rise = null                      # endgame/rising_lava.gd (the host ends the run through it)
var ground_y: float = 0.0
var dome_x: float = 0.0

var _origins: Array = []             # {"x", "share" (window share it opens at; 0: at once), "t0", "cracks": [[pts, delay]]}
var _pool: PackedFloat32Array        # per 2 px column: the lava's depth over the ground
var _drops: Array = []               # [pos, vel, life, max, size]
var _embers: Array = []              # [pos, vel, life, max]
var _smoke: Array = []               # [pos, vel, life, max, r]
var _flames: Array = []              # [pos, vel, life, max, size]
var _debris: Array = []              # [pos, vel, life, max, rot, spin, size, col]
var _fire: Array = []                # the blast's fireball: [pos, vel, life, max, r]
var _spouts: Array = []              # lava columns: [x, age, life, height, width, seed]
var _flash: float = 0.0
var _flash_at: Vector2 = Vector2.ZERO
var _erupt_t: float = 0.6
var _ember_acc: float = 0.0
var _smoke_acc: float = 0.0
var _flame_acc: float = 0.0
var _host_beat: bool = false         # host: the beat was asked for
var _resume: String = ""             # host, after a load: "window" or "lost", once play can go on
var _closed: bool = false
var _ship = null
var _wreck_line: float = INF
var _rng := RandomNumberGenerator.new()
var _ground: Node2D
var _glow: Node2D
var _air: Node2D
static var _glow_tex: GradientTexture2D = null


static func find():
	if Level.map == null or not is_instance_valid(Level.map):
		return null
	return Level.map.get_node_or_null(NAME)


static func phase_now() -> String:
	var n = find()
	return n.phase if n != null else ""


# --- setup ---------------------------------------------------------------------------

func setup(rise_node) -> bool:
	var dome = Level.getDome("team1")
	if dome == null or not is_instance_valid(dome):
		return false
	rise = rise_node
	name = NAME
	top_level = true
	position = Vector2.ZERO
	_rng.seed = hash([Level.levelSeed, "breach"])
	dome_x = dome.global_position.x
	ground_y = dome.global_position.y + 2.0
	_ship = _Ship.find()
	if _ship != null:
		var gy: float = _ship.ground_y()
		if gy != INF:
			ground_y = gy
	_pool = PackedFloat32Array()
	_pool.resize(int(SPAN * 2.0 / 2.0) + 1)
	for x in BR.ORIGINS:
		_add_origin(dome_x + float(x), 0.0)
	for o in BR.LATE:
		_add_origin(dome_x + float(o[0]), float(o[1]))
	_ground = _layer("Ground", 3, false)
	_ground.draw.connect(_draw_ground)
	_glow = _layer("Glow", 4, true)
	_glow.draw.connect(_draw_glow)
	_air = _layer("Air", 44, false)
	_air.draw.connect(_draw_air)
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 64
		_glow_tex.height = 64
	return true


func _layer(n: String, z: int, add: bool) -> Node2D:
	var l := Node2D.new()
	l.name = n
	l.z_as_relative = false
	l.z_index = z
	if add:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		l.material = m
	add_child(l)
	return l


# One place the ground splits: its cracks, made now (seeded: every peer the same).
func _add_origin(x: float, share: float) -> void:
	var cracks: Array = []
	var away: float = signf(x - dome_x + 0.01)
	for i in BR.CRACKS_PER:
		# Two along the ground (left, right), the rest down the ground's face,
		# away from the dome (its underground part is in front of the face).
		var along: bool = i < 2
		var dir: float = (-1.0 if i % 2 == 0 else 1.0) if along else away
		var length: float = _rng.randf_range(float(BR.CRACK_LEN[0]), float(BR.CRACK_LEN[1])) * (1.0 if along else 0.6)
		var heading := Vector2(dir, 0.08) if along else Vector2(dir * 0.55, 1.0).normalized()
		var pts := PackedVector2Array([Vector2(x + _rng.randf_range(-3, 3), ground_y + 1.0)])
		var p: Vector2 = pts[0]
		var steps: int = 5 + _rng.randi() % 4
		for j in steps:
			p += heading.rotated(_rng.randf_range(-0.5, 0.5)) * (length / float(steps))
			if along:
				p.y = clampf(p.y, ground_y + 1.0, ground_y + 9.0)
			else:
				p.y = maxf(p.y, ground_y + 2.0)
			if absf(p.x - dome_x) < BR.KEEP_CLEAR - 6.0:
				break
			pts.append(p.round())
		if pts.size() < 2:
			continue
		cracks.append([pts, _rng.randf_range(0.0, 0.35), 3.0 if along else 2.0])
		# A branch or two off it, down into the ground.
		for b in 1 + _rng.randi() % 2:
			var at: int = 1 + _rng.randi() % maxi(1, pts.size() - 2)
			var q: Vector2 = pts[at]
			var bp := PackedVector2Array([q])
			for j in 3:
				q += Vector2(dir * _rng.randf_range(2.0, 7.0), _rng.randf_range(4.0, 9.0))
				if absf(q.x - dome_x) < BR.KEEP_CLEAR - 6.0:
					break
				bp.append(q.round())
			if bp.size() >= 2:
				cracks.append([bp, 0.3 + float(at) / float(pts.size()) * 0.6, 1.0])
	_origins.append({"x": x, "share": share, "t0": -1.0, "cracks": cracks})


# --- the sequence ----------------------------------------------------------------------

# Every peer: the lava broke through (live), or it had already (a load or a
# late join: the ground is broken at once, nothing heaves).
func begin(live: bool) -> void:
	if phase != "":
		return
	phase = "break"
	t = 0.0 if live else BR.BREAK_S + 2.0
	for o in _origins:
		if float(o["share"]) <= 0.0:
			o["t0"] = 0.0
	if _ship != null and is_instance_valid(_ship):
		_ship.prepare_wreck()
	events.append({"what": "begin", "live": live})
	ModLoaderLog.info("Surface breach: %s" % ("the lava breaks through" if live else "restored"), _Story.LOG)
	if live:
		_Sfx.play("roar", -1.0, 0.55)
		_Sfx.play("boom", -3.0, 0.5)
		_Sfx.play("burrow", -4.0, 0.6)
		_shake(BR.BREAK_SHAKE, 1.4, 12.0)
	else:
		_erupt_t = 0.2
	breach_started.emit(live)


# Host, after a load: the ground is broken; once play can go on, a fresh window
# ("window") or the loss again ("lost").
func resume(what: String) -> void:
	begin(false)
	_resume = what


# Every peer: the boarding window opens (the host's word on a client).
func open_window() -> void:
	if phase == "window" or phase == "wreck":
		return
	if phase == "":
		begin(false)
	phase = "window"
	window_t = 0.0
	_closed = false
	events.append({"what": "window", "seconds": BR.WINDOW_S})
	ModLoaderLog.info("Surface breach: the boarding window (%.0f s)" % BR.WINDOW_S, _Story.LOG)
	_Sfx.play("boom", -6.0, 0.55)
	window_opened.emit(BR.WINDOW_S)


func _close_window(why: String) -> void:
	if _closed:
		return
	_closed = true
	if _ship != null and is_instance_valid(_ship):
		_ship.shudder = 0.0
	events.append({"what": "window_closed", "why": why, "at": snappedf(window_t, 0.01)})
	ModLoaderLog.info("Surface breach: the window closes (%s)" % why, _Story.LOG)
	window_closed.emit(why)


# Every peer (the too-late ending's scene, #434): the lava takes the ship. Not
# yet broken through (a load): the ground is broken at once, nothing heaves.
func wreck() -> void:
	if phase == "wreck":
		return
	if phase == "":
		begin(false)
	if phase == "window":
		_close_window("lost")
	phase = "wreck"
	wreck_t = 0.0
	_wreck_line = ground_y - BR.WRECK_POOL_UP
	events.append({"what": "wreck"})
	_Sfx.play("roar", -2.0, 0.5)
	_shake(BR.JOLT_SHAKE * 1.6, 0.8, 10.0)
	if _ship != null and is_instance_valid(_ship) and _Ship.is_landed():
		_ship.wreck(_wreck_line)
		if not _ship.wreck_blast.is_connected(_on_blast):
			_ship.wreck_blast.connect(_on_blast)
			_ship.wrecked.connect(_on_gone)


func _on_blast() -> void:
	var at: Vector2 = _ship.carrier.to_global(Vector2(BR.WRECK_SPLIT_X, -4.0)) if _ship != null and is_instance_valid(_ship) else Vector2(dome_x - 216.0, ground_y - 20.0)
	_flash = 1.0
	_flash_at = at
	_shake(BR.BLAST_SHAKE, 1.2, 9.0)
	for i in 36:
		var v := Vector2.from_angle(_rng.randf_range(-PI, 0.0) + _rng.randf_range(-0.3, 0.3)) * _rng.randf_range(25.0, 130.0)
		var life: float = _rng.randf_range(0.7, 1.7)
		_fire.append([at + Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-10, 6)), v, 0.0, life, _rng.randf_range(6.0, 15.0)])
	# A second, smaller burst further back along the hull (the engines).
	for i in 14:
		var at2: Vector2 = at + Vector2(-80.0, 6.0)
		_fire.append([at2 + Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-6, 6)), Vector2.from_angle(_rng.randf_range(-PI, 0.0)) * _rng.randf_range(20.0, 80.0), -0.25, _rng.randf_range(0.6, 1.3), _rng.randf_range(5.0, 10.0)])
	var hull: Array = [Color("5f6b78"), Color("343c48"), Color("8a96a3"), Color("151a22"), Color("f2b632")]
	for i in BR.BLAST_DEBRIS:
		var v := Vector2.from_angle(_rng.randf_range(-PI * 0.95, -PI * 0.05)) * _rng.randf_range(90.0, 300.0)
		_debris.append([at + Vector2(_rng.randf_range(-40, 20), _rng.randf_range(-12, 8)), v, 0.0, 3.0, _rng.randf_range(0, TAU), _rng.randf_range(-12.0, 12.0), _rng.randf_range(2.5, 7.0), hull[_rng.randi() % hull.size()]])
	_erupt(at.x, 30, 1.2)
	events.append({"what": "blast"})
	ship_destroyed.emit()


func _on_gone() -> void:
	events.append({"what": "ship_gone"})
	ship_gone.emit()


# --- every frame ---------------------------------------------------------------------

func _process(delta: float) -> void:
	if phase == "":
		return
	var ending: bool = Level.mode != null and Level.mode.has_method("is_ending") and Level.mode.is_ending()
	# A beat's pause holds it still, except in an ending: there the lava goes
	# on behind the horror's beat with the horror (#433, endings/horror_rises.gd).
	if GameWorld.paused and not ending:
		return
	t += delta
	if not Network.is_client():
		_host(delta, ending)
	if phase == "window":
		if ending and phase != "wreck":
			_close_window("boarded" if not GameWorld.lost and not bool(Level.mode.get("_lost")) else "lost")
		elif not _closed:
			window_t += delta
	if wreck_t >= 0.0:
		wreck_t += delta
	# Late cracks open as the window runs.
	var share: float = clampf(window_t / BR.WINDOW_S, 0.0, 1.0) if window_t >= 0.0 else 0.0
	for o in _origins:
		if float(o["t0"]) < 0.0 and float(o["share"]) > 0.0 and share >= float(o["share"]):
			o["t0"] = t
			_erupt(float(o["x"]), 10, 0.8)
			_Sfx.play("drop", -6.0, 0.6)
			_shake(BR.JOLT_SHAKE, 0.5, 12.0)
	# The ship trembles over the window's last part.
	if _ship != null and is_instance_valid(_ship) and _Ship.is_landed():
		_ship.shudder = clampf((share - BR.URGENT_FROM) / (1.0 - BR.URGENT_FROM), 0.0, 1.0) if phase == "window" and not _closed else 0.0
		if _ship.shudder > 0.0 and fmod(t, 0.25) < delta:
			_shake(BR.URGENT_SHAKE * _ship.shudder, 0.3, 14.0)
	_tick_eruptions(delta, share)
	_tick_pool()
	_tick_bits(delta)
	_ground.queue_redraw()
	_glow.queue_redraw()
	_air.queue_redraw()


func _host(_delta: float, ending: bool) -> void:
	if _resume != "":
		if not _playable():
			return
		var what: String = _resume
		_resume = ""
		if what == "lost":
			if rise != null:
				rise.breach_lost()
			return
		phase = "break"
		t = maxf(t, BR.BREAK_S)
	if phase == "break" and t >= BR.BREAK_S and not _host_beat:
		_host_beat = true
		_host_beat_then_window()
	elif phase == "window" and not _closed and not ending and window_t >= BR.WINDOW_S:
		_close_window("lost")
		if rise != null:
			rise.breach_lost()


# Host: the narrator's beat (unless it played already), then the window.
func _host_beat_then_window() -> void:
	var sb = _StoryBeats.instance()
	if sb != null and not _StoryBeats.has_played(BR.BEAT_ID) and not _ending():
		phase = "beat"
		events.append({"what": "beat"})
		if sb.open_id == BR.BEAT_ID or _StoryBeats._list(_StoryBeats.QUEUED).has(BR.BEAT_ID):
			# Queued by a save made while it was open: the queue plays it.
			while is_instance_valid(sb) and (sb.open_id == BR.BEAT_ID or _StoryBeats._list(_StoryBeats.QUEUED).has(BR.BEAT_ID)) and not _ending():
				await get_tree().process_frame
		else:
			await sb.play_now(BR.BEAT_ID)
	if not is_instance_valid(self) or _ending() or phase == "wreck":
		return
	open_window()
	if rise != null:
		rise.breach_window()


func _ending() -> bool:
	return Level.mode == null or (Level.mode.has_method("is_ending") and Level.mode.is_ending()) or GameWorld.lost or GameWorld.won


func _playable() -> bool:
	return Level.stage != null and Level.stage.keeperInputStarted and not SaveGame.currentLoadingSavegame and not StageManager.isSwitchingStage() and _Story.local_keeper() != null


func _shake(amount: float, sec: float, period: float) -> void:
	if Level.viewports == null or not is_instance_valid(Level.viewports):
		return
	for k in _Story.local_keepers():
		if k == null or not is_instance_valid(k):
			continue
		var cam = Level.viewports.getPlayerCam(k.playerId)
		if cam != null and is_instance_valid(cam) and cam.is_inside_tree():
			cam.shake(amount, sec, period)


# --- the look ----------------------------------------------------------------------------

func _open_origins() -> Array:
	return _origins.filter(func(o): return float(o["t0"]) >= 0.0)


# Lava spurts out of the splits, more often as the window runs; the first
# heave throws every one of them at once.
func _tick_eruptions(delta: float, share: float) -> void:
	var open: Array = _open_origins()
	if open.is_empty():
		return
	if t - delta < 0.35 and t >= 0.35:
		for o in open:
			_erupt(float(o["x"]), int(BR.ERUPT_DROPS[1]), 1.15)
		return
	_erupt_t -= delta
	if _erupt_t > 0.0:
		return
	var urgent: float = share if phase == "window" else (0.15 if phase != "wreck" else 0.6)
	_erupt_t = lerpf(float(BR.ERUPT_EVERY[0]), float(BR.ERUPT_EVERY[1]), urgent) * _rng.randf_range(0.7, 1.3)
	var o: Dictionary = open[_rng.randi() % open.size()]
	var x: float = float(o["x"])
	# Now and then out of a crack's far end instead of its middle.
	if _rng.randf() < 0.4:
		var c: Array = o["cracks"][_rng.randi() % maxi(1, mini(2, o["cracks"].size()))]
		var pts: PackedVector2Array = c[0]
		x = pts[_rng.randi() % pts.size()].x
	var n: int = int(lerpf(float(BR.ERUPT_DROPS[0]), float(BR.ERUPT_DROPS[1]), _rng.randf()))
	_erupt(x, n, 1.0)
	if _rng.randf() < 0.35:
		_Sfx.play("spit", -10.0, _rng.randf_range(0.5, 0.7))
		_shake(BR.JOLT_SHAKE * 0.5, 0.35, 12.0)


func _erupt(x: float, n: int, power: float) -> void:
	if absf(x - dome_x) < BR.KEEP_CLEAR - 10.0:
		x = dome_x + signf(x - dome_x + 0.01) * (BR.KEEP_CLEAR - 10.0)
	for i in n:
		var sp: float = _rng.randf_range(float(BR.ERUPT_SPEED[0]), float(BR.ERUPT_SPEED[1])) * power
		var ang: float = -PI * 0.5 + _rng.randf_range(-0.38, 0.38)
		var life: float = 3.0
		_drops.append([Vector2(x + _rng.randf_range(-3, 3), ground_y - 1.0), Vector2.from_angle(ang) * sp, 0.0, life, 3.0 if _rng.randf() < 0.3 else 2.0])
	for i in 3:
		_smoke.append([Vector2(x + _rng.randf_range(-6, 6), ground_y - 4.0), Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-30, -14)), 0.0, _rng.randf_range(1.8, 3.0), _rng.randf_range(4.0, 7.0)])
	# A column of lava stands up out of the split for a moment.
	if power >= 0.8 and _spouts.size() < 12:
		_spouts.append([x, 0.0, _rng.randf_range(0.7, 1.1) * power, _rng.randf_range(float(BR.SPOUT_H[0]), float(BR.SPOUT_H[1])) * power, _rng.randf_range(float(BR.SPOUT_W[0]), float(BR.SPOUT_W[1])), _rng.randf_range(0.0, 10.0)])


# The lava spilt over the ground: per 2 px column, how deep it lies.
func _tick_pool() -> void:
	var x0: float = dome_x - SPAN
	for i in _pool.size():
		_pool[i] = 0.0
	for o in _open_origins():
		var e: float = t - float(o["t0"])
		var r: float = BR.POOL_REACH * smoothstep(0.0, POOL_GROW_S, e) + 6.0
		var fill: float = minf(1.0, e / 0.8)
		var ox: float = float(o["x"])
		var i0: int = maxi(0, int((ox - r - x0) / 2.0))
		var i1: int = mini(_pool.size() - 1, int((ox + r - x0) / 2.0) + 1)
		for i in range(i0, i1 + 1):
			var d: float = absf(x0 + float(i) * 2.0 - ox) / r
			if d >= 1.0:
				continue
			var h: float = BR.POOL_H * sqrt(1.0 - d * d) * fill
			if d < 0.12:
				h += 1.5 * fill  # it wells up over the split
			_pool[i] = maxf(_pool[i], h)
	# The pool the ship goes down into.
	if wreck_t >= 0.0:
		var sx: float = _ship_x()
		var grow: float = minf(1.0, wreck_t / 0.35)
		var half: float = BR.WRECK_POOL_HALF * grow
		var i0: int = maxi(0, int((sx - half - x0) / 2.0))
		var i1: int = mini(_pool.size() - 1, int((sx + half - x0) / 2.0) + 1)
		for i in range(i0, i1 + 1):
			var d: float = absf(x0 + float(i) * 2.0 - sx) / maxf(half, 1.0)
			if d >= 1.0:
				continue
			var h: float = (BR.WRECK_POOL_UP + 2.0) * minf(1.0, (1.0 - d) * 6.0)
			_pool[i] = maxf(_pool[i], h)
	# Never over the dome's base.
	for i in _pool.size():
		if absf(x0 + float(i) * 2.0 - dome_x) < BR.KEEP_CLEAR:
			_pool[i] = 0.0


func _ship_x() -> float:
	if _ship != null and is_instance_valid(_ship):
		var s: Vector2 = _Ship.dome_spot()
		if s != Vector2.INF:
			return s.x
	return dome_x - 216.0


func _pool_at(x: float) -> float:
	var i: int = int((x - (dome_x - SPAN)) / 2.0)
	return _pool[i] if i >= 0 and i < _pool.size() else 0.0


func _tick_bits(delta: float) -> void:
	# Droplets fly and fall back; into the lava or onto the ground they go.
	for d in _drops:
		d[2] += delta
		d[1].y += BR.GRAVITY * delta
		d[0] += d[1] * delta
	var splash: Array = []
	_drops = _drops.filter(func(d):
		if d[1].y > 0.0 and d[0].y >= ground_y - _pool_at(d[0].x):
			if _rng.randf() < 0.25:
				splash.append(d[0])
			return false
		return d[2] < d[3])
	for p in splash:
		for i in 2:
			_drops.append([Vector2(p.x, ground_y - _pool_at(p.x) - 1.0), Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-70, -30)), 0.0, 0.6, 1.0])
	# Embers off the lava; smoke off the splits.
	var heat: float = 1.0 if phase != "break" else minf(1.0, t / 0.6)
	_ember_acc += delta * BR.EMBERS_PER_S * heat
	while _ember_acc >= 1.0:
		_ember_acc -= 1.0
		var x: float = dome_x + _rng.randf_range(-SPAN * 0.8, SPAN * 0.8)
		if _pool_at(x) <= 0.5:
			var open: Array = _open_origins()
			if open.is_empty():
				continue
			x = float(open[_rng.randi() % open.size()]["x"]) + _rng.randf_range(-20, 20)
		_embers.append([Vector2(x, ground_y - _pool_at(x) - 1.0), Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-60, -25)), 0.0, _rng.randf_range(0.8, 1.8)])
	_smoke_acc += delta * BR.SMOKE_PER_S * heat
	while _smoke_acc >= 1.0:
		_smoke_acc -= 1.0
		var open2: Array = _open_origins()
		if open2.is_empty():
			break
		var x2: float = float(open2[_rng.randi() % open2.size()]["x"]) + _rng.randf_range(-30, 30)
		_smoke.append([Vector2(x2, ground_y - 3.0), Vector2(_rng.randf_range(-6, 10), _rng.randf_range(-24, -12)), 0.0, _rng.randf_range(2.0, 3.4), _rng.randf_range(3.0, 6.0)])
	# The wreck burns: flames on the hull over the lava and on the lava where it
	# went down, a column of smoke.
	if wreck_t >= 0.0:
		_flame_acc += delta * (80.0 if wreck_t < BR.WRECK_S else 26.0)
		while _flame_acc >= 1.0:
			_flame_acc -= 1.0
			var p: Vector2 = Vector2.INF
			if _ship != null and is_instance_valid(_ship) and wreck_t > 0.25:
				p = _ship.hull_point(_rng)
			if p == Vector2.INF or _rng.randf() < 0.35:
				var sx: float = _ship_x() + _rng.randf_range(-BR.WRECK_POOL_HALF * 0.8, BR.WRECK_POOL_HALF * 0.6)
				p = Vector2(sx, ground_y - _pool_at(sx))
			var big: float = 1.0 + 0.8 * minf(1.0, wreck_t / BR.WRECK_BLAST_T)
			_flames.append([p, Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-50, -24)), 0.0, _rng.randf_range(0.35, 0.85), _rng.randf_range(2.5, 4.5) * big])
		if _rng.randf() < delta * 14.0:
			var c: Vector2 = Vector2(_ship_x() + _rng.randf_range(-90, 70), ground_y - _rng.randf_range(10, 40))
			if _ship != null and is_instance_valid(_ship):
				var hp: Vector2 = _ship.hull_point(_rng)
				if hp != Vector2.INF:
					c = hp
			_smoke.append([c, Vector2(_rng.randf_range(-4, 12), _rng.randf_range(-40, -22)), 0.0, _rng.randf_range(3.0, 4.6), _rng.randf_range(8.0, 14.0)])
	for e in _embers:
		e[2] += delta
		e[0] += e[1] * delta
		e[1].x += sin(e[2] * 6.0 + e[0].y * 0.1) * 20.0 * delta
	_embers = _embers.filter(func(e): return e[2] < e[3])
	for s in _smoke:
		s[2] += delta
		s[0] += s[1] * delta
		s[1].x += 6.0 * delta
	_smoke = _smoke.filter(func(s): return s[2] < s[3])
	for f in _flames:
		f[2] += delta
		f[0] += f[1] * delta
	_flames = _flames.filter(func(f): return f[2] < f[3])
	for sp in _spouts:
		sp[1] += delta
		# Its top throws droplets as it stands.
		if _rng.randf() < delta * 30.0:
			var hh: float = _spout_h(sp)
			_drops.append([Vector2(float(sp[0]) + _rng.randf_range(-2, 2), ground_y - hh), Vector2(_rng.randf_range(-70, 70), _rng.randf_range(-120, -40)), 0.0, 2.0, 2.0])
	_spouts = _spouts.filter(func(sp): return sp[1] < sp[2])
	for f in _fire:
		f[2] += delta
		if f[2] < 0.0:
			continue
		f[0] += f[1] * delta
		f[1] *= 1.0 - delta * 2.2
		f[1].y -= 12.0 * delta
	_fire = _fire.filter(func(f): return f[2] < f[3])
	var sink: Array = []
	for d in _debris:
		d[2] += delta
		d[1].y += BR.GRAVITY * 0.8 * delta
		d[0] += d[1] * delta
		d[4] += d[5] * delta
		if _rng.randf() < delta * 14.0:
			_smoke.append([d[0], Vector2(0, -8), 0.0, 0.7, 1.5])
	_debris = _debris.filter(func(d):
		if d[1].y > 0.0 and d[0].y >= ground_y - _pool_at(d[0].x):
			sink.append(d[0])
			return false
		return d[2] < d[3])
	for p in sink:
		_erupt_small(p)
	_flash = maxf(0.0, _flash - delta * 2.4)
	# Kept in bounds whatever happens.
	if _drops.size() > 600:
		_drops = _drops.slice(_drops.size() - 600)
	if _smoke.size() > 160:
		_smoke = _smoke.slice(_smoke.size() - 160)


func _spout_h(sp: Array) -> float:
	var u: float = float(sp[1]) / float(sp[2])
	return float(sp[3]) * pow(sin(PI * clampf(u, 0.0, 1.0)), 0.6)


func _erupt_small(p: Vector2) -> void:
	for i in 3:
		_drops.append([Vector2(p.x, ground_y - _pool_at(p.x) - 1.0), Vector2(_rng.randf_range(-30, 30), _rng.randf_range(-90, -40)), 0.0, 0.7, 1.0])


# The cracks in the ground's face and the lava spilt over it (under the ship's
# legs, over its sunk part during the wreck).
func _draw_ground() -> void:
	var heat: float = minf(1.0, t / 1.2)
	for o in _origins:
		if float(o["t0"]) < 0.0:
			continue
		var e: float = t - float(o["t0"])
		var widen: float = minf(1.0, e / 4.0)
		for c in o["cracks"]:
			var pts: PackedVector2Array = c[0]
			var grow: float = clampf((e - float(c[1])) / BR.CRACK_GROW_S, 0.0, 1.0)
			if grow <= 0.0:
				continue
			var total: float = float(pts.size() - 1) * grow
			var w0: float = float(c[2])
			for pass_i in 3:
				for j in pts.size() - 1:
					var part: float = clampf(total - j, 0.0, 1.0)
					if part <= 0.0:
						break
					var a: Vector2 = pts[j]
					var b: Vector2 = pts[j].lerp(pts[j + 1], part).round()
					var taper: float = 1.0 - float(j) / float(pts.size())
					var w: float = maxf(1.0, round(w0 * taper + widen * 1.5 * taper))
					match pass_i:
						0:
							_ground.draw_line(a, b, COL_SPLIT, w + 2.0)
						1:
							_ground.draw_line(a, b, COL_DEEP.lerp(COL_BODY, heat * taper), w)
						2:
							if w >= 2.0:
								var flick: float = 0.5 + 0.5 * sin(t * 7.0 + a.x * 0.13 + j)
								_ground.draw_line(a, b, COL_HOT.lerp(COL_CORE, flick * taper), maxf(1.0, w - 2.0))
	# The pools.
	var x0: float = dome_x - SPAN
	for i in _pool.size():
		var h: float = _pool[i]
		if h < 0.75:
			continue
		var x: float = x0 + float(i) * 2.0
		var wob: float = round(sin(t * 3.1 + x * 0.21) * 0.6 + sin(t * 1.7 - x * 0.07) * 0.6)
		var top: float = round(ground_y - h + wob)
		_ground.draw_rect(Rect2(x, top, 2.0, ground_y + 3.0 - top), COL_BODY)
		_ground.draw_rect(Rect2(x, ground_y + 1.0, 2.0, 2.0), COL_DEEP)
		var crust: float = sin(x * 0.37 + t * 0.5) * sin(x * 0.11 - t * 0.33)
		if crust > 0.45 and h > 2.5:
			_ground.draw_rect(Rect2(x, top + 2.0, 2.0, 1.0), COL_DEEP)
		var glint: float = sin(x * 0.9 + t * 5.0)
		_ground.draw_rect(Rect2(x, top, 2.0, 1.0), COL_CORE if glint > 0.6 else COL_HOT)


func _draw_glow() -> void:
	var heat: float = minf(1.0, t / 0.8)
	for o in _origins:
		if float(o["t0"]) < 0.0:
			continue
		var e: float = minf(1.0, (t - float(o["t0"])) / 1.0)
		var flick: float = 0.85 + 0.15 * sin(t * 6.0 + float(o["x"]))
		var r: float = 46.0 + 26.0 * e
		_glow.draw_texture_rect(_glow_tex, Rect2(Vector2(float(o["x"]) - r, ground_y - r * 0.8), Vector2(r, r) * 2.0), false, Color(COL_HOT, 0.30 * heat * e * flick))
	# Along the pools, a low light.
	var x0: float = dome_x - SPAN
	var i: int = 0
	while i < _pool.size():
		var h: float = _pool[i]
		if h > 1.0:
			var x: float = x0 + float(i) * 2.0
			_glow.draw_texture_rect(_glow_tex, Rect2(Vector2(x - 20.0, ground_y - 22.0), Vector2(40.0, 34.0)), false, Color(COL_BODY, 0.10 + 0.03 * h))
		i += 8
	for sp in _spouts:
		var hh: float = _spout_h(sp)
		if hh > 3.0:
			_glow.draw_texture_rect(_glow_tex, Rect2(Vector2(float(sp[0]) - 30.0, ground_y - hh - 20.0), Vector2(60.0, hh + 30.0)), false, Color(COL_HOT, 0.28))
	if _flash > 0.0:
		var r2: float = 70.0 + 120.0 * (1.0 - _flash)
		_glow.draw_texture_rect(_glow_tex, Rect2(_flash_at - Vector2(r2, r2), Vector2(r2, r2) * 2.0), false, Color(1.0, 0.85, 0.55, _flash))
	for f in _fire:
		if float(f[2]) < 0.0:
			continue
		var u: float = float(f[2]) / float(f[3])
		var r3: float = float(f[4]) * (1.0 + u) * 2.2
		_glow.draw_texture_rect(_glow_tex, Rect2(f[0] - Vector2(r3, r3), Vector2(r3, r3) * 2.0), false, Color(COL_HOT, 0.35 * (1.0 - u)))


func _draw_air() -> void:
	for s in _smoke:
		var u: float = float(s[2]) / float(s[3])
		var r: float = round(float(s[4]) * (1.0 + 1.4 * u))
		var a: float = (0.62 if float(s[4]) >= 8.0 else 0.5) * (1.0 - u) * minf(1.0, float(s[2]) * 4.0)
		_air.draw_circle(s[0].round(), r, Color(COL_SMOKE, a))
		if u < 0.35:
			_air.draw_circle((s[0] + Vector2(0, r * 0.4)).round(), round(r * 0.6), Color(COL_BODY, 0.18 * (1.0 - u / 0.35)))
	for f in _fire:
		if float(f[2]) < 0.0:
			continue
		var u: float = float(f[2]) / float(f[3])
		var r: float = round(float(f[4]) * (1.0 + u))
		var col: Color = COL_CORE.lerp(COL_HOT, minf(1.0, u * 2.5)).lerp(COL_SMOKE, smoothstep(0.45, 1.0, u))
		_air.draw_circle(f[0].round(), r, Color(col, 1.0 - u * 0.6))
		if u < 0.4:
			_air.draw_circle(f[0].round(), round(r * 0.5), Color(1, 1, 0.85, 1.0 - u / 0.4))
	for f in _flames:
		var u: float = float(f[2]) / float(f[3])
		var s: float = float(f[4]) * (1.0 - u * 0.7)
		var p: Vector2 = f[0].round()
		_air.draw_rect(Rect2(p + Vector2(-round(s * 0.5), -round(s * 1.6)), Vector2(round(s), round(s * 1.6))), Color(COL_BODY, 1.0 - u))
		_air.draw_rect(Rect2(p + Vector2(-round(s * 0.25), -round(s * 1.1)), Vector2(maxf(1.0, round(s * 0.5)), round(s * 1.1))), Color(COL_HOT.lerp(COL_CORE, 1.0 - u), 1.0 - u * 0.5))
	# The lava columns: pixel rows, wobbling, narrowing to a blob at the top.
	for sp in _spouts:
		var hh: float = round(_spout_h(sp))
		if hh < 3.0:
			continue
		var x: float = float(sp[0])
		var w: float = float(sp[4])
		var sd: float = float(sp[5])
		var y: float = 0.0
		while y < hh:
			var k: float = y / hh
			var ww: float = round(lerpf(w, w * 0.5, k) + sin(t * 18.0 + y * 0.35 + sd) * 1.2)
			var cx: float = round(x + sin(t * 7.0 + y * 0.12 + sd) * 1.5 * k)
			var yy: float = ground_y - y - 2.0
			_air.draw_rect(Rect2(cx - round(ww * 0.5) - 1.0, yy, ww + 2.0, 2.0), COL_DEEP)
			_air.draw_rect(Rect2(cx - round(ww * 0.5), yy, ww, 2.0), COL_BODY)
			_air.draw_rect(Rect2(cx - round(ww * 0.25), yy, maxf(1.0, round(ww * 0.5)), 2.0), COL_HOT)
			if int(y / 2.0 + t * 30.0) % 5 != 0:
				_air.draw_rect(Rect2(cx, yy, 1.0, 2.0), COL_CORE)
			y += 2.0
		var top := Vector2(round(x + sin(t * 7.0 + hh * 0.12 + sd) * 1.5), ground_y - hh - 2.0)
		_air.draw_circle(top, round(w * 0.55) + 1.0, COL_DEEP)
		_air.draw_circle(top, round(w * 0.55), COL_BODY)
		_air.draw_circle(top + Vector2(-1, -1), round(w * 0.3), COL_HOT)
	for d in _debris:
		var sz: float = float(d[6])
		var pts := PackedVector2Array()
		for k in 4:
			pts.append(d[0] + Vector2.from_angle(float(d[4]) + k * PI * 0.5 + (0.3 if k % 2 == 0 else 0.0)) * sz * (0.6 if k % 2 == 0 else 1.0))
		_air.draw_colored_polygon(pts, d[7])
		_air.draw_rect(Rect2(d[0].round(), Vector2(1, 1)), COL_HOT)
	for d in _drops:
		var age: float = float(d[2])
		var col: Color = COL_CORE if age < 0.15 else (COL_HOT if age < 0.5 else (COL_BODY if age < 0.9 else COL_DEEP))
		var sz: float = float(d[4])
		_air.draw_rect(Rect2(d[0].round() - Vector2(sz * 0.5, sz * 0.5).floor(), Vector2(sz, sz)), col)
	for e in _embers:
		var u: float = float(e[2]) / float(e[3])
		_air.draw_rect(Rect2(e[0].round(), Vector2(1, 1)), Color(COL_CORE if sin(e[2] * 20.0) > 0.0 else COL_HOT, 1.0 - u))
