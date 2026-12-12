extends "res://mods-unpacked/flantor-StoryMode/quota/scene_sat.gd"

# The hauler goes home (#486), between the ascent and the station: up from
# the planet, the keeper in its hold, to Deployment Satellite HS-01, where it
# noses into the dock on the drum's side. The same shot as the launch at the
# end (quota/scene_launch.gd).

const RISE_S := 7.5
const NOSE_IN_S := 1.2
const HOLD_S := 2.8

var flame: Node2D
var st: float = 0.0
var docked: bool = false


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 1.6)
	j.music.play("dock", 0.0, 1.5, 2.0)
	# the company's mining music, faint through the hull; the station's
	# speaker plays it on (quota/scene_station.gd)
	if j.music.has_method("vplay"):
		var o: Dictionary = j.music.HULL_FX.duplicate()
		o.merge({"db": -14.0, "fade": 4.0, "room": 0.95, "damp": 0.5})
		j.music.vplay("pa", j.music.PA_SONG, o)
	set_up()
	flame = _Flame.new()
	flame.s = self
	add_child(flame)
	move_child(flame, haul.get_index())
	mark("dock")


func tick(delta: float) -> void:
	_advance(delta, "dock")
	st += delta
	place(delta)
	var dock_at: Vector2 = haul_docked()
	var wait_at: Vector2 = dock_at + Vector2(-26, 0)
	var from := Vector2(V.x * 0.18, V.y + 30.0)
	var at: Vector2
	if st < RISE_S:
		var u: float = soft(clampf(st / RISE_S, 0.0, 1.0))
		# up from the planet in a long curve, slowing under the wing
		var mid := Vector2(lerpf(from.x, wait_at.x, 0.3), lerpf(from.y, wait_at.y, 0.8))
		at = from.lerp(mid, u).lerp(mid.lerp(wait_at, u), u)
		flame.power = 1.0 - u * 0.6
	else:
		var v: float = soft(clampf((st - RISE_S) / NOSE_IN_S, 0.0, 1.0))
		at = wait_at.lerp(dock_at, v)
		flame.power = 0.25 * (1.0 - v)
		if v >= 1.0 and not docked:
			docked = true
			_Sfx.play("clang", -14.0, 0.5)
			_Sfx.play("ship_door_close", -18.0, 0.7)
			mark("docked")
	haul.position = at.round()
	if randf() < delta * 30.0 * flame.power:
		trail.add(at + Vector2(1, 8), Vector2(-randf_range(4, 14), randf_range(2, 10)), randf_range(0.4, 1.0), 1.0, [Color("ffd08a"), Color("ff8a4a"), Color("bfe8ff")][randi() % 3])
	flame.queue_redraw()
	if st > RISE_S + NOSE_IN_S + HOLD_S - 1.4 and j.veil.color.a < 0.5:
		j.fade(1.0, 1.4)
	if st > RISE_S + NOSE_IN_S + HOLD_S:
		over = true


# The hauler's drive, at its tail.
class _Flame extends Node2D:
	var s
	var power: float = 1.0

	func _draw() -> void:
		if power <= 0.02:
			return
		var at: Vector2 = s.haul.position + Vector2(2, 8)
		var n: int = int(round(3.0 + power * 6.0 + sin(s.clock * 31.0) * 1.5))
		for i in n:
			var u: float = float(i) / maxf(1.0, n)
			var c: Color = Color("fff4d8").lerp(Color("ff6a3a"), u)
			c.a = power * (1.0 - u)
			draw_rect(Rect2(at.x - 1 - i, at.y - (1 if i < n / 2 else 0), 1, 2 if i < n / 2 else 1), c)
		draw_rect(Rect2(at.x - 3, at.y - 2, 4, 4), Color(1.0, 0.6, 0.3, 0.18 * power))
