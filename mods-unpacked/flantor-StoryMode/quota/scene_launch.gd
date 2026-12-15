extends "res://mods-unpacked/flantor-StoryMode/pact/scene_orbit.gd"

# The next keeper goes down (#486), after the station: the pact ending's own
# shot from above (pact/scene_orbit.gd, #478), the same planet, stars, relay
# and pod, without its words and with the planet's lamps out (only the pact
# lights them). The relay drifts into view, its lamp blinking, and drops the
# pod, which burns its way in over land. With it the game's own opening comes
# in: the title theme of the next keeper's kind, from its start, playing on
# through the fall (pact/scene_fall.gd) and the landing at the dome.
#
# The planet turns on the orbit's own clock (`ot`), set so the pod comes down
# where the orbit's does (Orbit.LAND, checked by t478_pact against the map).

const RELAY_IN_S := 0.5              # the relay starts into view
const SEND_S := 8.0                  # the pod leaves the relay
# The orbit's time at this scene's start: the orbit drops its pod at about
# 35 s (once the company's lines are read), this one at SEND_S.
const OT0 := 27.0

var _t: float = 0.0


func start() -> void:
	super()
	j.fade(0.0, 2.2)
	gm.set_shader_parameter("wave", 0.0)
	gm.set_shader_parameter("gold", 0.0)
	_place(0.0)
	mark("launch")


func tick(delta: float) -> void:
	clock += delta
	t += delta
	_t += delta
	for l in layers:
		if is_instance_valid(l):
			l.tick(clock)
	_place(delta)
	# the relay
	var c: float = _t - RELAY_IN_S
	if c > 0.0:
		sat.visible = true
		var k: float = ramp(c, 0.0, 6.0)
		sat.position = Vector2(round(lerpf(-210.0, V.x * 0.09, k) + c * 1.2), round(lerpf(40.0, 78.0, k) + sin(clock * 0.4) * 3.0))
		blink += delta
		var on: bool = fposmod(blink, 1.2) < 0.16
		sat.lights("gain", 1.4 if on else 0.12)
		if on and fposmod(blink - delta, 1.2) >= 0.16 or (fposmod(blink, 1.2) < delta):
			_Sfx.play("pact_beep", -24.0, 1.8)
	# and what it sends
	if pod_t < 0.0 and _t >= SEND_S:
		pod_t = t
		was = _pod_from()
		pod.visible = true
		_Sfx.play("pact_beep", -15.0, 0.6)
		_title_in()
		mark("pod")
	var p: float = t - pod_t if pod_t >= 0.0 else 0.0
	if p > 0.0:
		var from: Vector2 = _pod_from()
		var to: Vector2 = globe.position + LAND * GLOBE
		var q: float = clampf(p / Pact.ORBIT_POD_S, 0.0, 1.0)
		var at: Vector2 = from.lerp(to, q * q * 0.6 + q * 0.4) + Vector2(0, -sin(q * PI) * 26.0)
		var sc: float = lerpf(0.75, 0.10, q)
		pod.scale = Vector2(sc, sc)
		pod.position = at.round() - Vector2(20, 20) * sc
		pod.spr.rotation = 0.0
		fire.at = at.round()
		if at != was:
			fire.back = fire.back.lerp((was - at).normalized(), 0.2).normalized()
		was = at
		pod.visible = q < 0.9
		fire.hot = ramp(q, 0.60, 0.85)
		if randf() < delta * 40.0:
			trail.add(at, (from - to).normalized() * randf_range(2, 14), randf_range(0.5, 1.4), 1.0, Color("ffb070") if q > 0.7 else Color("bfe8ff"))
		if q >= 0.9 and not down:
			down = true
			mark("landed")
	fire.queue_redraw()
	trail.tick(delta)
	if p > Pact.ORBIT_POD_S - 0.8:
		j.fade(1.0, 1.3, Color("fff4e0"))
	if p > Pact.ORBIT_POD_S + 0.7:
		over = true


# The planet and the stars where the orbit has them at its time `ot`.
func _place(_delta: float) -> void:
	var ot: float = OT0 + _t
	var u: float = ot / Pact.ORBIT_S
	globe.position = Vector2(round(V.x * lerpf(0.5, 0.60, ramp(ot, 14.0, 26.0)) - GLOBE * 0.5), round(lerpf(V.y * 0.60, V.y * 0.38, ramp(ot, 0.0, 16.0)) - GLOBE * 0.5 + 60.0))
	gm.set_shader_parameter("turn", 0.985 + u * 0.10)
	gm.set_shader_parameter("clock", clock)
	sky.clock = clock
	sky.queue_redraw()


# The next keeper's kind's own title theme, from its start: the game's
# opening, as the new keeper's dome falls.
func _title_in() -> void:
	var m = j.music
	if not m.has_method("vplay"):
		return
	var kind: String = j.next_kind() if j.has_method("next_kind") else "keeper1"
	for id: String in ["tank0", "tank1", "tank2", "tank3", "pa"]:
		m.vstop(id, 2.0)
	m.vplay("title", m.TITLE_INTRO.get(kind, m.TITLE_INTRO["keeper1"]), {"db": 0.0, "fade": 1.2, "loop": false, "then": m.TITLE_LOOP.get(kind, m.TITLE_LOOP["keeper1"])})


func skipped() -> void:
	if pod_t < 0.0:
		_title_in()
