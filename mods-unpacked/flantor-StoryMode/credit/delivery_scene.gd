extends Node2D

# The Suit Blaster on credit (#489): the company's delivery, drawn on every
# peer (credit/credit.gd plays it; the host acts on its signals). Under the
# map, in world px. Time stops while the game is paused (a beat, the shop).
#
#   fly in     the drone comes down from the sky with the crate in its claws
#   hover      over the spot beside the dome
#   drop       the claws open, the crate falls
#   landed     it hits the ground and cracks open (signal: the host gives the
#              keeper the Blaster), bursts, stands a moment, fades away
#   to dome    the drone moves over the dome
#   paid       its beam takes minerals up out of the dome (signal: the host
#              takes the fee), "-$300" over the dome
#   fly out    up and away; finished
#
# Art: art/credit/courier.png (3 rotor frames x claws shut / open) and
# crate.png (shut, cracked, burst), painted by art/tools/quota/courier.py.
# Timings and distances: data/credit.gd.

signal landed
signal paid
signal finished

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow
const CreditData = preload("res://mods-unpacked/flantor-StoryMode/data/credit.gd")
const Sfx = preload("res://mods-unpacked/flantor-StoryMode/boss/sfx.gd")
static var _Sfx = Sfx  # calls go through this: lazy_preload makes const-preload calls slow

const ART := "res://mods-unpacked/flantor-StoryMode/art/credit/"
const CRATE_HANG := 12.0          # the crate's middle under the drone's
const CRATE_FOOT := 10.0          # the crate's middle over the ground it stands on (its box is the frame's bottom 13 rows)
const AERIAL := Vector2(5.0, -13.0)
const PIECES := ["bronze", "iron", "iron", "gold", "bronze", "iron"]

var pid: String = ""
var ground: Vector2
var side: int = 1
var t: float = 0.0
var phase: String = "fly_in"      # fly_in, hover, drop, to_dome, suck, fly_out, done
var events: Array = []            # [phase, t] as they happen (playtests)

var drone: Sprite2D
var crate: Sprite2D
var _hover: Vector2
var _start: Vector2
var _over_dome: Vector2
var _out: Vector2
var _dome_top: Vector2
var _t_drop: float
var _t_land: float
var _t_dome: float
var _t_suck: float
var _t_out: float
var _t_end: float
var _landed := false
var _burst := false
var _paid := false
var _dust: Array = []             # [pos, vel, life]
var _pieces: Array = []           # [sprite, from, start t]
var _beam: float = 0.0
var _from_dome: Vector2


func setup(p: String, g: Vector2, s: int) -> void:
	pid = p
	ground = g
	side = s


func _ready() -> void:
	name = "StoryCreditDelivery"
	z_index = 40
	z_as_relative = false
	var dome = Level.getDome("team1")
	var dpos: Vector2 = dome.global_position if dome != null and is_instance_valid(dome) else ground - Vector2(side * 100.0, 0)
	# The beam ends on the dome's roof (its border shape's top; every dome).
	var top: float = -44.0
	var shape = dome.get_node_or_null("DomeBorder/DomeShape") if dome != null and is_instance_valid(dome) else null
	if shape is CollisionPolygon2D:
		for p: Vector2 in shape.polygon:
			top = minf(top, p.y + shape.position.y)
	_dome_top = dpos + Vector2(0, top + 4.0)
	_hover = ground + Vector2(0, -CreditData.HOVER_UP)
	_start = _hover + Vector2(CreditData.FROM.x * side, CreditData.FROM.y)
	_over_dome = _dome_top + Vector2(0, -CreditData.DOME_UP)
	_out = _over_dome + Vector2(CreditData.OUT_TO.x * side, CreditData.OUT_TO.y)
	_t_drop = CreditData.FLY_IN_S + CreditData.HOVER_S
	_t_land = _t_drop + CreditData.FALL_S
	_t_dome = _t_land + 0.6
	_t_suck = _t_dome + CreditData.TO_DOME_S
	_t_out = _t_suck + CreditData.SUCK_S
	_t_end = _t_out + CreditData.FLY_OUT_S
	crate = Sprite2D.new()
	crate.texture = _Assets.tex(ART + "crate.png")
	crate.hframes = 3
	crate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(crate)
	drone = Sprite2D.new()
	drone.texture = _Assets.tex(ART + "courier.png")
	drone.hframes = 3
	drone.vframes = 2
	drone.flip_h = side < 0
	drone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(drone)
	drone.position = to_local(_start)
	crate.position = drone.position + Vector2(0, CRATE_HANG)
	_note("fly_in")
	ModLoaderLog.info("Credit: the drone comes (for %s), the crate lands at %s" % [pid, str(ground)], Story.LOG)


func _note(p: String) -> void:
	phase = p
	events.append([p, snappedf(t, 0.01)])


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _process(delta: float) -> void:
	if GameWorld.paused:
		return
	t += delta
	var bob := Vector2(0, round(sin(t * 5.0) * 1.5))
	var spin: int = int(t * 24.0) % 3
	var open: bool = t >= _t_drop
	drone.frame = spin + (3 if open else 0)
	var dp: Vector2
	if t < CreditData.FLY_IN_S:
		var u: float = t / CreditData.FLY_IN_S
		var e: float = 1.0 - pow(1.0 - u, 3.0)
		dp = _start.lerp(_hover, e)
		drone.rotation = -0.22 * side * (1.0 - e)
	elif t < _t_dome:
		if phase == "fly_in":
			_note("hover")
		dp = _hover
		drone.rotation = 0.0
		if open:
			# lighter by a crate: a little hop up
			dp += Vector2(0, -3.0 * _ease((t - _t_drop) / 0.3))
	elif t < _t_suck:
		if phase != "to_dome":
			_note("to_dome")
		var u2: float = (t - _t_dome) / CreditData.TO_DOME_S
		dp = (_hover + Vector2(0, -3)).lerp(_over_dome, _ease(u2))
		drone.rotation = 0.12 * side * sin(PI * clampf(u2, 0.0, 1.0))
	elif t < _t_out:
		if phase != "suck":
			_note("suck")
		dp = _over_dome
		drone.rotation = 0.0
	else:
		if phase != "fly_out":
			_note("fly_out")
		var u3: float = (t - _t_out) / CreditData.FLY_OUT_S
		dp = _over_dome.lerp(_out, u3 * u3)
		drone.rotation = 0.2 * side * minf(1.0, u3 * 3.0)
		drone.modulate.a = 1.0 - _ease((u3 - 0.7) / 0.3)
	drone.position = to_local(dp + bob).round()
	_crate(delta)
	_suck(delta)
	if t >= _t_end and phase != "done":
		_note("done")
		finished.emit()
		queue_free()
		return
	queue_redraw()


func _crate(delta: float) -> void:
	var land_y: float = ground.y - CRATE_FOOT
	if t < _t_drop:
		crate.position = drone.position + Vector2(0, CRATE_HANG)
		crate.rotation = drone.rotation
		return
	if t < _t_land:
		if phase == "hover" and events.back()[0] != "drop":
			_note("drop")
			_Sfx.play("ship_door_open", -8.0, 1.5)
		var u: float = (t - _t_drop) / CreditData.FALL_S
		var from: Vector2 = to_local(_hover) + Vector2(0, CRATE_HANG)
		crate.position = Vector2(from.x, lerpf(from.y, to_local(Vector2(0, land_y)).y, u * u)).round()
		crate.rotation = 0.0
		return
	crate.position = Vector2(to_local(_hover).x, to_local(Vector2(0, land_y)).y).round()
	if not _landed:
		_landed = true
		crate.frame = 1
		_note("landed")
		_Sfx.play("drop", -2.0, 0.9)
		_Sfx.play("clang", -10.0, 0.7)
		if _Story.on_any_view(ground, 64.0):
			InputSystem.shake(3.0, 0.25, 20.0)
		for i in 14:
			var a: float = PI + PI * (i + 0.5) / 14.0
			_dust.append([to_local(ground) + Vector2((i - 7) * 1.2, -1), Vector2(cos(a), sin(a) * 0.45) * randf_range(18.0, 46.0), randf_range(0.4, 0.8)])
		landed.emit()
	if not _burst and t >= _t_land + 0.3:
		_burst = true
		crate.frame = 2
		_note("burst")
		_Sfx.play("ship_ready", -6.0, 1.2)
	var gone: float = t - (_t_land + CreditData.CRACK_HOLD_S)
	if gone > 0.0:
		crate.modulate.a = 1.0 - clampf(gone / CreditData.FADE_S, 0.0, 1.0)
		if crate.modulate.a <= 0.0 and crate.visible:
			crate.visible = false
			_note("crate_gone")
	for d: Array in _dust:
		d[0] += d[1] * delta
		d[1] *= 0.9
		d[2] -= delta


func _suck(_delta: float) -> void:
	if t < _t_suck or t >= _t_out + 0.3:
		_beam = maxf(0.0, _beam - _delta * 4.0)
		for p: Array in _pieces:
			if is_instance_valid(p[0]):
				p[0].queue_free()
		_pieces.clear()
		return
	_beam = minf(1.0, _beam + _delta * 5.0)
	if not _paid:
		_paid = true
		_Sfx.play("beam", -8.0, 1.3)
		_float_loss()
		paid.emit()
	# minerals rise up the beam from the dome into the drone
	var n_due: int = mini(CreditData.SUCK_PIECES, int((t - _t_suck) / (CreditData.SUCK_S * 0.8) * CreditData.SUCK_PIECES) + 1)
	while _pieces.size() < n_due and t < _t_out:
		var s := Sprite2D.new()
		var m: String = PIECES[_pieces.size() % PIECES.size()]
		s.texture = _Assets.tex(Story.MOD_DIR + "art/minerals/drop_%s.png" % m)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
		Style.init(s)
		_pieces.append([s, to_local(_dome_top) + Vector2(randf_range(-14, 14), 0), t])
	var top: Vector2 = drone.position + Vector2(0, 10)
	for p: Array in _pieces:
		var s: Sprite2D = p[0]
		if not is_instance_valid(s):
			continue
		var u: float = (t - float(p[2])) / 0.7
		var from: Vector2 = p[1]
		s.position = from.lerp(top, _ease(u)) + Vector2(sin(u * 9.0 + from.x) * 3.0 * (1.0 - u), 0)
		s.scale = Vector2.ONE * (1.0 - 0.5 * clampf(u, 0, 1))
		s.visible = u < 1.0


func _float_loss() -> void:
	var label := Label.new()
	label.text = "-$%d" % CreditData.CHARGE
	label.add_theme_font_override("font", load("res://gui/fonts/FontHudPixelartMonospaced.tres"))
	label.add_theme_color_override("font_color", Color("ff4a3a"))
	label.add_theme_color_override("font_outline_color", Color("12121a"))
	label.add_theme_constant_override("outline_size", 6)
	label.scale = Vector2(1.25, 1.25)
	label.position = to_local(_dome_top) + Vector2(-44, -18)
	add_child(label)
	var tw := label.create_tween()
	tw.tween_property(label, "position:y", label.position.y - 34.0, 3.0)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 3.0).set_delay(1.5)
	tw.tween_callback(label.queue_free)


func _draw() -> void:
	# the aerial's light, blinking
	if drone != null and fposmod(t * 1.6, 1.0) < 0.45 and drone.modulate.a > 0.2:
		var a := Vector2(AERIAL.x * (-1.0 if drone.flip_h else 1.0), AERIAL.y).rotated(drone.rotation)
		var p: Vector2 = (drone.position + a).round()
		draw_rect(Rect2(p + Vector2(-1, -1), Vector2(3, 3)), Color(1.0, 0.25, 0.15, 0.35 * drone.modulate.a))
		draw_rect(Rect2(p, Vector2(1, 1)), Color(1.0, 0.45, 0.3, drone.modulate.a))
	# dust where the crate came down
	for d: Array in _dust:
		if d[2] > 0.0:
			var s: float = 1.0 + (0.8 - d[2]) * 3.0
			draw_rect(Rect2((d[0] as Vector2).round(), Vector2(s, s).round()), Color(0.62, 0.55, 0.46, clampf(d[2] * 1.4, 0.0, 0.8)))
	# the burst crate's light, while it stands
	if _burst and crate.visible:
		var c: Vector2 = crate.position + Vector2(0, -2)
		var k: float = crate.modulate.a * (0.75 + 0.25 * sin(t * 8.0))
		draw_circle(c, 9.0, Color(0.5, 0.88, 1.0, 0.12 * k))
		draw_circle(c, 5.0, Color(0.5, 0.88, 1.0, 0.18 * k))
	# the beam: from the drone's belly down to the dome
	if _beam > 0.0 and drone != null:
		var a2: Vector2 = drone.position + Vector2(0, 9)
		var b: Vector2 = to_local(_dome_top)
		var flick: float = 0.85 + 0.15 * sin(t * 40.0)
		for w: Array in [[18.0, 0.10], [10.0, 0.18], [5.0, 0.35], [2.0, 0.7]]:
			var wa: float = w[0] * 0.5 * _beam
			var wb: float = w[0] * 1.3 * _beam
			draw_colored_polygon(PackedVector2Array([a2 + Vector2(-wa, 0), a2 + Vector2(wa, 0), b + Vector2(wb, 0), b + Vector2(-wb, 0)]), Color(1.0, 0.78, 0.3, w[1] * _beam * flick))
