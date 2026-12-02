extends Node2D

# The horror bursts out at the surface (#433, #434; End game 2.0 map #363).
# Values in data/horror_rises.gd.
#
# Look only, a cutscene moment of two endings (endings/ending_director.gd):
# the flee ending (a keeper boarded the ship during the rise: the ship has
# gone, the lava broke through) and the too-late ending (the lava broke
# through and took the ship). On every peer, from the host's word:
#
#   rumble  violet light wells up out of the ground round the dome, the ground
#           heaves and cracks where each tentacle will come (the finale's
#           cracks and light, boss/surface_tentacle.gd, drawn bigger)
#   burst   the tentacles burst out one after another, the near pair first:
#           a column of light, earth and lava thrown up (the breach's lava
#           spouts, endgame/surface_breach.gd), each whipping up past its
#           height and writhing after; the near ones curl over the dome. They
#           wear the end game's tentacle skin (map/tentacle_skin.gd) with a
#           row of open eyes.
#   eye     the great eye (the finale's, boss/great_eye.gd, far bigger) rises
#           shut on a thick stalk behind the dome, high over it, then opens
#           with a roar: it looks down at the dome, then out at the player.
#   risen   it stays, writhing and watching, through the horror's beat, the
#           cards and the end screen; the light over the scene stays violet.
#
# It runs on real time (PROCESS_MODE_ALWAYS), so it goes on behind the beat's
# pause. Every local camera pulls back to show it (the ending director moves
# endings/surface_shot.gd). Seeded from the level: every peer draws the same.
#
#   HorrorRises.find()        the node, once it began
#   HorrorRises.show_here()   this peer: make it and begin (once)
#   risen()                   signal: the eye is open
#   phase                     "" | rumble | burst | eye | risen

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Sfx = preload("res://mods-unpacked/flantor-StoryMode/boss/sfx.gd")
static var _Sfx = Sfx  # calls go through this: lazy_preload makes const-preload calls slow
const Pix = preload("res://mods-unpacked/flantor-StoryMode/boss/pix.gd")
static var _Pix = Pix  # calls go through this: lazy_preload makes const-preload calls slow
const TentSkin = preload("res://mods-unpacked/flantor-StoryMode/map/tentacle_skin.gd")
static var _TentSkin = TentSkin  # calls go through this: lazy_preload makes const-preload calls slow
const HR = preload("res://mods-unpacked/flantor-StoryMode/data/horror_rises.gd")
const TENTACLE := "res://mods-unpacked/flantor-StoryMode/boss/surface_tentacle.gd"
const BREACH := "res://mods-unpacked/flantor-StoryMode/endgame/surface_breach.gd"

const NAME := "StoryHorrorRises"
const EARTH: Array = [Color("2a2130"), Color("3b2f44"), Color("1c1622"), Color("4a3d52")]
const LAVA: Array = [Color("ffd23e"), Color("ff8a1c"), Color("e8430e")]
# Absolute z: behind the dome's back (2) / in front of its glass (32).
const Z_BACK := 1
const Z_GROUND := 5
const Z_FRONT := 33
const Z_HOLES := 34
const Z_LIGHT := 45
const Z_AIR := 46
const GRAVITY := 620.0

signal risen()

static var events: Array = []        # playtests: {"what", "t", ...}

var phase: String = ""
var t: float = 0.0                   # seconds since it began
var dome_x: float = 0.0
var ground_y: float = 0.0
var eye_open: float = 0.0            # 0 shut .. 1 open
var eye_c: Vector2                   # the great eye's middle (global)

var _ST = null                       # boss/surface_tentacle.gd: its cracks and light
var _rng := RandomNumberGenerator.new()
var _tents: Array = []               # see _make_tentacles()
var _stalk = null                    # the eye's stalk (a skin)
var _debris: Array = []              # [pos, vel, life, max, size, col, dust]
var _wash: float = 0.0
var _eye_flash: float = 0.0
var _eye_seed: float = 0.0
var _back: Node2D
var _eye_layer: Node2D
var _front: Node2D
var _ground: Node2D
var _holes: Node2D
var _light: Node2D
var _halo: Node2D                    # the great eye's halo, behind it
var _air: Node2D
static var _glow_tex: GradientTexture2D = null


static func find():
	if Level.map == null or not is_instance_valid(Level.map):
		return null
	return Level.map.get_node_or_null(NAME)


# This peer: the horror bursts out (once; a second call does nothing).
# Returns the node, or null without a dome.
static func show_here():
	var n = find()
	if n != null:
		return n
	if Level.map == null or not is_instance_valid(Level.map):
		return null
	n = load("res://mods-unpacked/flantor-StoryMode/endings/horror_rises.gd").new()
	if not n.setup():
		n.free()
		return null
	Level.map.add_child(n)
	n.begin()
	return n


# --- setup ---------------------------------------------------------------------------

func setup() -> bool:
	var dome = Level.getDome("team1")
	if dome == null or not is_instance_valid(dome):
		return false
	name = NAME
	top_level = true
	position = Vector2.ZERO
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ST = load(TENTACLE)
	_rng.seed = hash([Level.levelSeed, "horror_rises"])
	dome_x = dome.global_position.x
	ground_y = dome.global_position.y + 2.0
	var Ship = load("res://mods-unpacked/flantor-StoryMode/endgame/ship.gd")
	var ship = Ship.find()
	if ship != null and is_instance_valid(ship):
		var gy: float = ship.ground_y()
		if gy != INF:
			ground_y = gy
	_halo = _layer("Halo", Z_BACK, true)
	_halo.draw.connect(_draw_halo)
	_back = _layer("Back", Z_BACK, false)
	_eye_layer = _layer("Eye", Z_BACK, false)
	_eye_layer.draw.connect(_draw_eye)
	_front = _layer("Front", Z_FRONT, false)
	_ground = _layer("Ground", Z_GROUND, false)
	_ground.draw.connect(_draw_ground)
	_holes = _layer("Holes", Z_HOLES, false)
	_holes.draw.connect(_draw_holes)
	_light = _layer("Light", Z_LIGHT, true)
	_light.draw.connect(_draw_light)
	_air = _layer("Air", Z_AIR, false)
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
	_eye_seed = _rng.randf_range(0.0, 10.0)
	_stalk = _make_skin(_back, 2.2, true)
	_make_tentacles()
	eye_c = Vector2(dome_x, ground_y + 24.0)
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


func _make_skin(parent: Node2D, seed_v: float, eyes: bool):
	var sk = _TentSkin.new()
	sk.set_cull(Rect2(dome_x - 1000.0, ground_y - 900.0, 2000.0, 1000.0))
	sk.set_param("swell_len", 200.0)
	sk.set_param("swell_px", 2.0)
	sk.set_param("seed", seed_v)
	sk.set_param("sucker_side", -1.0 if seed_v > 5.0 else 1.0)
	sk.set_param("tone", HR.TONE)
	sk.set_param("lava_y", ground_y - 2.0)
	sk.set_param("soak_px", 6.0)
	if eyes:
		sk.set_param("eye_gap", HR.EYE_GAP)
		sk.set_param("eye_awake", 1.0)
	else:
		sk.set_param("eyes", 0.0)
	sk.visible = false
	parent.add_child(sk)
	return sk


func _make_tentacles() -> void:
	for i in HR.TENTACLES.size():
		var d: Array = HR.TENTACLES[i]
		var front: bool = bool(d[6])
		var cs: int = _rng.randi()
		_tents.append({
			"x": dome_x + float(d[0]), "h": float(d[1]), "hw": float(d[2]), "lean": float(d[3]), "curl": float(d[4]),
			"at": HR.RUMBLE_S + float(d[5]), "front": front, "seed": _rng.randf_range(0.0, TAU),
			"crack_seed": cs, "cracks": _ST.crack_lines(cs, true), "out": false, "flash": 0.0, "emerge": 0.0,
			"skin": _make_skin(_front if front else _back, _rng.randf_range(0.0, 10.0), true),
		})


# --- the sequence ----------------------------------------------------------------------

func begin() -> void:
	if phase != "":
		return
	phase = "rumble"
	t = 0.0
	events.append({"what": "begin", "t": snappedf(GameWorld.runTime, 0.01)})
	ModLoaderLog.info("Horror rises: it bursts out at the surface", _Story.LOG)
	_Sfx.play("burrow", -2.0, 0.45)
	_Sfx.play("eerie", -4.0, 0.45)
	_shake(HR.SHAKE_RUMBLE, HR.RUMBLE_S + 0.6, 18.0)


func _process(delta: float) -> void:
	if phase == "":
		return
	var t0: float = t
	t += delta
	_wash = minf(1.0, t / (HR.RUMBLE_S + 1.5))
	for i in _tents.size():
		var tn: Dictionary = _tents[i]
		if not tn["out"] and t >= float(tn["at"]):
			_burst(i)
		tn["flash"] = maxf(0.0, float(tn["flash"]) - delta * 2.2)
		if tn["out"]:
			var te: float = t - float(tn["at"])
			tn["emerge"] = _back_out(clampf(te / HR.EMERGE_S, 0.0, 1.0))
			_pose(tn, te)
	# The great eye.
	if t0 < HR.EYE_AT and t >= HR.EYE_AT:
		phase = "eye"
		events.append({"what": "eye_rise"})
		_Sfx.play("pull", -3.0, 0.45)
		_Sfx.play("burrow", -4.0, 0.55)
		_shake(HR.SHAKE_EYE_RISE, HR.EYE_RISE_S, 20.0)
	var open_at: float = HR.EYE_AT + HR.EYE_RISE_S
	if t0 < open_at and t >= open_at:
		events.append({"what": "eye_open"})
		_eye_flash = 1.0
		_Sfx.play("roar", 3.0, 0.42)
		_Sfx.play("open", -2.0, 0.5)
		_Sfx.play("boom", -2.0, 0.45)
		_shake(HR.SHAKE_EYE_OPEN, 1.3, 10.0)
	if t0 < open_at + HR.EYE_OPEN_S and t >= open_at + HR.EYE_OPEN_S:
		phase = "risen"
		events.append({"what": "risen"})
		risen.emit()
	_eye_flash = maxf(0.0, _eye_flash - delta * 1.6)
	eye_open = clampf((t - open_at) / HR.EYE_OPEN_S, 0.0, 1.0)
	eye_open = eye_open * eye_open * (3.0 - 2.0 * eye_open)
	_pose_eye()
	_tick_debris(delta)
	_ground.queue_redraw()
	_holes.queue_redraw()
	_light.queue_redraw()
	_halo.queue_redraw()
	_air.queue_redraw()
	_eye_layer.queue_redraw()


static func _back_out(x: float) -> float:
	var c1: float = 1.9
	var c3: float = c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


func _burst(i: int) -> void:
	var tn: Dictionary = _tents[i]
	tn["out"] = true
	tn["flash"] = 1.0
	if phase == "rumble":
		phase = "burst"
	events.append({"what": "burst", "i": i})
	var x: float = float(tn["x"])
	for k in 46:
		var up: float = _rng.randf_range(160.0, 460.0)
		_debris.append([Vector2(x + _rng.randf_range(-14, 14), ground_y - 2.0), Vector2(_rng.randf_range(-190, 190), -up), 0.0,
			_rng.randf_range(2.5, 4.5), float(2 + _rng.randi() % 5), EARTH[_rng.randi() % EARTH.size()], false])
	for k in 16:
		_debris.append([Vector2(x + _rng.randf_range(-10, 10), ground_y - 2.0), Vector2(_rng.randf_range(-150, 150), -_rng.randf_range(180.0, 380.0)), 0.0,
			_rng.randf_range(1.0, 2.2), 2.0, LAVA[_rng.randi() % LAVA.size()], false])
	for k in 14:
		_debris.append([Vector2(x + _rng.randf_range(-20, 20), ground_y - 4.0), Vector2(_rng.randf_range(-50, 50), _rng.randf_range(-110, -30)), 0.0,
			_rng.randf_range(0.8, 1.6), float(4 + _rng.randi() % 4), Color(0.42, 0.36, 0.47, 0.5), true])
	# Lava spouts out of the broken ground with it (the breach's, when the lava is through).
	var br = load(BREACH).find()
	if br != null and is_instance_valid(br) and br.phase != "":
		br._erupt(x, 16, 1.0)
	_Sfx.play("grow", -1.0, _rng.randf_range(0.6, 0.85))
	_Sfx.play("boom", -4.0, _rng.randf_range(0.5, 0.7))
	_shake(HR.SHAKE_BURST, 0.7, 14.0)


# One tentacle's joints this frame: up out of the ground, leaning, a wave
# running up it, the tip curling; it whips harder while it comes out.
func _pose(tn: Dictionary, te: float) -> void:
	var e: float = float(tn["emerge"])
	var full: float = float(tn["h"])
	var hgt: float = full * e
	var sk = tn["skin"]
	if hgt < 4.0:
		sk.visible = false
		return
	var n: int = 26
	var seg: float = hgt / float(n - 1)
	var ph: float = float(tn["seed"])
	var whip: float = 0.55 * maxf(0.0, 1.0 - te / (HR.EMERGE_S * 1.6))
	var p := Vector2(float(tn["x"]), ground_y + 3.0)
	var pts := PackedVector2Array([p])
	var hws := PackedFloat32Array([float(tn["hw"])])
	for j in range(1, n):
		var u: float = float(j) / float(n - 1)
		var ang: float = -PI * 0.5 + float(tn["lean"]) * u
		ang += (HR.SWAY * (0.35 + 0.65 * u) + whip) * sin(u * 3.4 - t * HR.SWAY_SPEED + ph) * u
		ang += float(tn["curl"]) * smoothstep(0.45, 1.0, u) * (0.8 + 0.2 * sin(t * 1.1 + ph)) * clampf(e, 0.0, 1.0)
		p += Vector2.from_angle(ang) * seg
		pts.append(p)
		hws.append(lerpf(float(tn["hw"]), HR.TIP_HW, pow(u, 0.85)))
	var c: Array = _TentSkin.capped(pts, hws)
	sk.set_path(c[0], c[1], full * (1.0 - e))
	tn["tip"] = pts[n - 1]


# The great eye and its stalk: it rises behind the dome, then sways a little.
func _pose_eye() -> void:
	var r: float = clampf((t - HR.EYE_AT) / HR.EYE_RISE_S, 0.0, 1.0)
	if r <= 0.0:
		return
	var rise: float = 1.0 - pow(1.0 - r, 3.0)
	var bob := Vector2(sin(t * 0.55 + _eye_seed) * 7.0, sin(t * 0.9 + _eye_seed) * 4.0) * rise
	var y0: float = ground_y + 24.0
	eye_c = Vector2(dome_x, lerpf(y0, ground_y - HR.EYE_H, rise)) + bob
	var root := Vector2(dome_x, ground_y + 30.0)
	var top: Vector2 = eye_c + Vector2(0, HR.EYE_RY * 0.6)
	var n: int = 18
	var pts := PackedVector2Array()
	var hws := PackedFloat32Array()
	for j in n:
		var u: float = float(j) / float(n - 1)
		var q: Vector2 = root.lerp(top, u)
		# An S-bend that sways: it writhes under the eye's weight.
		q.x += sin(u * TAU) * (14.0 + 8.0 * sin(t * 0.7 + _eye_seed)) * rise * sin(u * PI)
		pts.append(q)
		hws.append(lerpf(HR.STALK_HW, HR.STALK_TOP_HW, u))
	_stalk.set_path(pts, hws, 0.0)


func _tick_debris(delta: float) -> void:
	for d in _debris:
		d[2] += delta
		if d[6]:
			d[1] *= 1.0 - delta * 1.5
			d[0] += d[1] * delta
			continue
		d[1].y += GRAVITY * delta
		d[0] += d[1] * delta
		if d[0].y >= ground_y and d[1].y > 0.0:
			d[0].y = ground_y
			d[1] = Vector2(d[1].x * 0.45, -d[1].y * 0.28) if d[1].y > 140.0 else Vector2.ZERO
	_debris = _debris.filter(func(d): return d[2] < d[3])
	if _debris.size() > 700:
		_debris = _debris.slice(_debris.size() - 700)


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

# How far the ground has broken where tentacle `tn` comes (0..1), and how
# brightly it is lit from below.
func _crack_of(tn: Dictionary) -> Vector2:
	var grow: float = clampf(t / float(tn["at"]), 0.0, 1.0)
	var glow: float = grow if not tn["out"] else lerpf(0.35, 1.0, float(tn["flash"]))
	return Vector2(grow, glow)


func _draw_ground() -> void:
	for tn in _tents:
		var cg: Vector2 = _crack_of(tn)
		var at := Vector2(float(tn["x"]), ground_y)
		_ground.draw_set_transform(at, 0.0, Vector2(1.9, 1.3))
		_ST.draw_cracks(_ground, Vector2.ZERO, tn["cracks"], cg.x, cg.y)
	_ground.draw_set_transform(Vector2.ZERO)


# The ground heaving before each breaks, and the hole and rubble round each root.
func _draw_holes() -> void:
	for tn in _tents:
		var x: float = float(tn["x"])
		var at := Vector2(x, ground_y)
		var hw: float = float(tn["hw"])
		if not tn["out"]:
			var g: float = clampf(t / float(tn["at"]), 0.0, 1.0)
			var hh: float = 9.0 * g * (0.8 + 0.2 * sin(t * 23.0 + x))
			if hh >= 1.0:
				_Pix.ellipse(_holes, at + Vector2(0, 2), hw * 2.2 + 3.0, hh + 1.0, Pix.EDGE, -1.0, 0.0)
				_Pix.ellipse(_holes, at + Vector2(0, 2), hw * 2.2 + 1.0, hh, EARTH[1], -1.0, 0.0)
			continue
		_Pix.ellipse(_holes, at + Vector2(0, 1), hw * 1.5 + 6.0, 5.0, Pix.EDGE, -1.0, 0.4)
		var s: float = float(tn["seed"])
		for i in 9:
			var rx: float = (float(i) - 4.0) / 4.0 * (hw * 1.4 + 6.0) + sin(s + i) * 2.0
			var r: float = 3.0 + float(i % 3)
			_Pix.disc(_holes, at + Vector2(rx, -1.0 - absf(sin(s * 3.0 + i)) * 3.0), r, EARTH[i % EARTH.size()])


func _draw_light() -> void:
	var cx: float = dome_x
	# A violet light over the whole scene.
	_light.draw_texture_rect(_glow_tex, Rect2(Vector2(cx - 900.0, ground_y - 700.0), Vector2(1800.0, 1100.0)), false,
		Color(Pix.VIOLET, HR.WASH_ALPHA * _wash * (0.9 + 0.1 * sin(t * 1.3))))
	for tn in _tents:
		var cg: Vector2 = _crack_of(tn)
		var at := Vector2(float(tn["x"]), ground_y)
		var r: float = 40.0 + 50.0 * cg.x
		_light.draw_texture_rect(_glow_tex, Rect2(at - Vector2(r, r * 0.8), Vector2(r, r) * 2.0), false, Color(Pix.VIOLET, 0.30 * cg.y))
		_light.draw_set_transform(at, 0.0, Vector2(1.8, 1.7))
		_ST.draw_light(_light, Vector2.ZERO, int(tn["crack_seed"]), cg.x, cg.y * cg.y, true)
		_light.draw_set_transform(Vector2.ZERO)
		var f: float = float(tn["flash"])
		if f > 0.0:
			var cw: float = (float(tn["hw"]) + 16.0) * f
			var chh: float = 900.0
			_light.draw_rect(Rect2(at + Vector2(-cw, -chh), Vector2(cw * 2.0, chh)), Color(Pix.VIOLET_LIGHT, f * 0.45))
			_light.draw_rect(Rect2(at + Vector2(-cw * 0.4, -chh), Vector2(cw * 0.8, chh)), Color(1, 1, 1, f * 0.55))
			var run: float = (1.0 - f) * 150.0
			_light.draw_rect(Rect2((at + Vector2(-run - 14.0, -1)).round(), Vector2(14, 2)), Color(Pix.SCLERA, f))
			_light.draw_rect(Rect2((at + Vector2(run, -1)).round(), Vector2(14, 2)), Color(Pix.SCLERA, f))
	# The great eye's iris glows, and it flashes as it opens.
	if t >= HR.EYE_AT:
		if eye_open > 0.0:
			_light.draw_texture_rect(_glow_tex, Rect2(eye_c - Vector2(40, 40), Vector2(80, 80)), false, Color(Pix.IRIS, 0.22 * eye_open))
		if _eye_flash > 0.0:
			var r3: float = 90.0 + 260.0 * (1.0 - _eye_flash)
			_light.draw_texture_rect(_glow_tex, Rect2(eye_c - Vector2(r3, r3), Vector2(r3, r3) * 2.0), false, Color(1.0, 0.85, 0.6, 0.7 * _eye_flash))


# Behind the great eye: a violet halo, brighter once it is open.
func _draw_halo() -> void:
	if t < HR.EYE_AT:
		return
	var r2: float = HR.EYE_RX * 2.8
	var k: float = 0.22 + 0.3 * eye_open
	_halo.draw_texture_rect(_glow_tex, Rect2(eye_c - Vector2(r2, r2), Vector2(r2, r2) * 2.0), false, Color(Pix.VIOLET, k))


func _draw_air() -> void:
	for d in _debris:
		var a: float = clampf((float(d[3]) - float(d[2])) * 1.5, 0.0, 1.0) * (d[5] as Color).a
		var sz: float = float(d[4])
		_air.draw_rect(Rect2((d[0] - Vector2(sz, sz) * 0.5).round(), Vector2(sz, sz)), Color(d[5], a))


# The great eye: the finale's look, at this size: a dark rim, flesh lids, a
# veined white, an orange iris with a slit pupil and a glint. Shut while it
# rises; it opens wide, looks down at the dome, then out at the player.
func _draw_eye() -> void:
	if t < HR.EYE_AT:
		return
	var l: Node2D = _eye_layer
	var c: Vector2 = eye_c.round()
	var rx: float = HR.EYE_RX
	var ry: float = HR.EYE_RY
	# The lids: dark flesh, lit along the top, a sucker or two of light on them.
	_Pix.ellipse(l, c, rx + 3.0, ry + 3.0, Pix.EDGE)
	_Pix.ellipse(l, c, rx, ry, Pix.FLESH_MID)
	_Pix.ellipse(l, c + Vector2(0, -2), rx - 5.0, ry - 4.0, Pix.FLESH_LIGHT, -1.0, -0.62)
	_Pix.ellipse(l, c + Vector2(0, 3), rx - 3.0, ry - 3.0, Pix.FLESH, 0.7, 1.0)
	for i in 6:
		var a: float = PI * (1.12 + 0.15 * float(i))
		_Pix.disc(l, c + Vector2(cos(a) * (rx - 4.0), sin(a) * (ry - 4.0)), 1.0, Pix.SUCKER)
	var oy: float = (ry - 7.0) * eye_open
	if oy < 1.5:
		# Shut: the lids' seam, a few lashes of shadow.
		l.draw_rect(Rect2(c + Vector2(-rx + 6.0, 0.0), Vector2(rx * 2.0 - 12.0, 2.0)), Pix.EDGE)
		for i in 7:
			var x: float = -rx * 0.75 + float(i) * rx * 0.25
			l.draw_rect(Rect2((c + Vector2(x, 2.0)).round(), Vector2(1, 4)), Pix.EDGE)
		return
	var sx: float = rx - 7.0
	_Pix.ellipse(l, c, sx + 2.0, oy + 2.0, Pix.EDGE)
	_Pix.ellipse(l, c, sx, oy, Pix.SCLERA)
	# Veins from the rim in.
	var vr := RandomNumberGenerator.new()
	vr.seed = int(_eye_seed * 1000.0)
	for i in 11:
		var a: float = vr.randf_range(0.0, TAU)
		var p0: Vector2 = c + Vector2(cos(a) * (sx - 1.0), sin(a) * (oy - 1.0))
		var p1: Vector2 = c + (p0 - c) * vr.randf_range(0.55, 0.7) + Vector2(vr.randf_range(-4, 4), vr.randf_range(-3, 3)) * eye_open
		var p2: Vector2 = c + (p0 - c) * vr.randf_range(0.42, 0.5)
		l.draw_line(p0.round(), p1.round(), Color(Pix.RED, 0.85), 1.0)
		l.draw_line(p1.round(), p2.round(), Color(Pix.RED, 0.55), 1.0)
	# Where it looks: down at the dome first, then out at the player, wandering a little.
	var opened_t: float = t - (HR.EYE_AT + HR.EYE_RISE_S)
	var to_player: float = smoothstep(1.2, 2.6, opened_t)
	var look := Vector2(0.0, 0.75).lerp(Vector2(sin(t * 0.7) * 0.25, sin(t * 0.43) * 0.15), to_player)
	var ir: float = 24.0
	var ic: Vector2 = (c + Vector2(look.x * (sx - ir - 2.0), look.y * maxf(0.0, oy - ir * 0.8))).round()
	var iry: float = minf(ir, oy)
	_Pix.ellipse(l, ic, ir + 1.0, iry + 1.0, Pix.EDGE)
	_Pix.ellipse(l, ic, ir, iry, Pix.IRIS_DEEP)
	_Pix.ellipse(l, ic, ir - 3.0, maxf(1.0, iry - 3.0), Pix.IRIS)
	_Pix.ellipse(l, ic, ir * 0.55, maxf(1.0, iry * 0.55), Color("ffc35a"))
	_Pix.ellipse(l, ic, ir * 0.4, maxf(1.0, iry * 0.4), Pix.IRIS)
	# The slit: narrow while it looks down, wide on the player.
	var pw: float = round(lerpf(4.0, 8.0, to_player))
	var ph: float = round(minf(iry * 1.7, oy * 1.6))
	l.draw_rect(Rect2((ic + Vector2(-pw * 0.5, -ph * 0.5)).round(), Vector2(pw, ph)), Pix.PUPIL)
	l.draw_rect(Rect2((ic + Vector2(-pw * 0.5 - 1.0, -ph * 0.3)).round(), Vector2(1, ph * 0.6)), Pix.PUPIL)
	l.draw_rect(Rect2((ic + Vector2(pw * 0.5, -ph * 0.3)).round(), Vector2(1, ph * 0.6)), Pix.PUPIL)
	if oy > 8.0:
		l.draw_rect(Rect2((ic + Vector2(-12, -iry * 0.55)).round(), Vector2(5, 5)), Color.WHITE)
		l.draw_rect(Rect2((ic + Vector2(8, iry * 0.3)).round(), Vector2(2, 2)), Color(1, 1, 1, 0.8))
	# The lids close in over the white's top and bottom edge.
	_Pix.ellipse(l, c, sx + 2.0, oy + 2.0, Pix.FLESH_MID, -1.0, -0.9)
	_Pix.ellipse(l, c, sx + 2.0, oy + 2.0, Pix.FLESH, 0.9, 1.0)
