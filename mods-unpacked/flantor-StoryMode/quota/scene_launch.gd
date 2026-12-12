extends "res://mods-unpacked/flantor-StoryMode/quota/scene_sat.gd"

# The next keeper goes down (#486), after the station: the dock's shot again,
# the hauler moored at the drum. The tube's lamp turns green, the pod drops
# out of the satellite's belly and burns its way in to the planet, as the pact
# ending's did (pact/scene_orbit.gd). With it the game's own opening comes
# in: the title theme of the next keeper's kind, from its start, playing on
# through the fall (pact/scene_fall.gd) and the landing at the dome.

const GREEN_S := 2.2
const OUT_S := 2.9                   # the pod out of the tube
const DROP_S := 0.7                  # down out of the tube, before it lights
const POD_S := 7.6                   # from lit to the ground

var st: float = 0.0
var green: bool = false
var was := Vector2.ZERO
var down: bool = false
var lamp: Node2D


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 1.4)
	set_up()
	haul.position = haul_docked().round()
	lamp = _Lamp.new()
	lamp.s = self
	add_child(lamp)
	mark("launch")


func tick(delta: float) -> void:
	_advance(delta, "")
	st += delta
	place(delta)
	haul.position = haul_docked().round()
	if st > GREEN_S and not green:
		green = true
		_Sfx.play("pact_beep", -12.0, 1.4)
	if st > OUT_S and not pod.visible and not down:
		pod.visible = true
		was = tube()
		_Sfx.play("ship_door_open", -16.0, 1.2)
		_title_in()
		mark("pod")
	var p: float = st - OUT_S
	if p > 0.0 and not down:
		var from: Vector2 = tube() + Vector2(0, 4)
		var at: Vector2
		var sc: float = 0.4
		if p < DROP_S:
			at = from + Vector2(0, 14.0 * soft(p / DROP_S))
		else:
			var q: float = clampf((p - DROP_S) / POD_S, 0.0, 1.0)
			var a: Vector2 = from + Vector2(0, 14)
			var to: Vector2 = land()
			at = a.lerp(to, q * q * 0.55 + q * 0.45) + Vector2(sin(q * PI) * 30.0, 0)
			sc = lerpf(0.4, 0.08, q)
			fire.hot = ramp(q, 0.05, 0.4)
			if at != was:
				fire.back = fire.back.lerp((was - at).normalized(), 0.2).normalized()
			if q > 0.02 and randf() < delta * 40.0:
				trail.add(at, (was - at).normalized() * randf_range(8, 30) + Vector2(randf_range(-3, 3), randf_range(-3, 3)), randf_range(0.5, 1.4), 1.0, Color("ffb070") if q > 0.4 else Color("bfe8ff"))
			if q >= 1.0:
				down = true
				pod.visible = false
				fire.hot = 0.0
				mark("landed")
			if q > 0.88 and j.veil.color.a < 0.5:
				j.fade(1.0, 1.1, Color("fff4e0"))
		fire.at = at.round()
		was = at
		pod.scale = Vector2(sc, sc)
		pod.position = (at - POD_HALF * sc).round()
	lamp.queue_redraw()
	if down and st > OUT_S + DROP_S + POD_S + 0.6:
		over = true


const POD_HALF := Vector2(20, 20)


# The next keeper's kind's own title theme, from its start: the game's
# opening, as the new keeper's dome falls. The tank's theme gives way to it.
func _title_in() -> void:
	var m = j.music
	if not m.has_method("vplay"):
		return
	var kind: String = j.next_kind() if j.has_method("next_kind") else "keeper1"
	for id: String in ["tank0", "tank1", "tank2", "tank3", "pa"]:
		m.vstop(id, 3.5)
	m.vplay("title", m.TITLE_INTRO.get(kind, m.TITLE_INTRO["keeper1"]), {"db": 0.0, "fade": 1.2, "loop": false, "then": m.TITLE_LOOP.get(kind, m.TITLE_LOOP["keeper1"])})


func skipped() -> void:
	if not pod.visible and not down:
		_title_in()


class _Lamp extends Node2D:
	var s

	func _draw() -> void:
		if not s.green:
			return
		var at: Vector2 = s.sat.position + Vector2(118, 113)
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(8, 7)), Color(0.42, 1.0, 0.54, 0.25))
		draw_rect(Rect2(at, Vector2(4, 3)), Color("6aff8a"))
