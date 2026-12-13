extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# Up the beam (#482, v2 #486): every player's keeper hanging on to one of the
# run's last minerals (#486 notes 2: no crate), from over the dome, through
# the cloud, up through the hatch in the hauler's belly into the bay. The
# hatch shuts under them; they let go, the minerals pile up on the doors with
# the keepers on top, and the belt takes the heap on toward the transfer.
# Art: art/tools/quota/ascent.py (asc_sky, asc_cloud, asc_belly, asc_bay).

const BAY_FLOOR := 340.0             # the bay's floor in the column (bay picture y)
const HULL := 64.0                   # the hull's thickness under it
const DOCK_X := 320.0
const HATCH_W := 90.0
const START_Y := 1800.0              # the minerals they hold, at the start, in the column
const RISE_S := 10.5
const BELT_AT := 2.2                 # after the drop onto the heap
const BELT_S := 4.2

var sky
var cloud_back
var cloud_front
var hauler                           # the whole hauler overhead, before its belly fills the view
var world: Node2D
var bay
var belly
var folk: Node2D
var fx: Node2D
var beam: Node2D
var gems: Gems
var air: Motes
var team: Array = []
var rides: Gems                      # the mineral each keeper holds
var heap: Heap
var crate_y: float = START_Y         # the minerals they hold (the first row's)
var crate_x: float = DOCK_X          # the heap on the belt
var cam := Vector2.ZERO
var step: String = "rise"            # rise, dock, belt, out
var st: float = 0.0
var doors: float = 0.0               # the hatch's doors, 0 open .. 1 shut
var beam_a: float = 1.0
var rng := RandomNumberGenerator.new()
var mix: Array = []
var _gem_t: float = 0.0


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 1.2)
	j.music.play("lift", 0.0, 1.0, 2.0)
	rng.seed = 2031
	mix = run_mix()
	sky = layer("asc_sky")
	cloud_back = layer("asc_cloud", true)
	cloud_back.modulate = Color(0.7, 0.7, 0.8)
	hauler = layer("hauler")
	hauler.lights("wave", 2.0)
	hauler.lights("blink", 1.0)
	world = Node2D.new()
	add_child(world)
	beam = _Beam.new()
	beam.s = self
	world.add_child(beam)
	bay = layer("asc_bay", false, world)
	belly = layer("asc_belly", false, world)
	belly.position.y = BAY_FLOOR
	gems = Gems.new()
	world.add_child(gems)
	folk = Node2D.new()
	world.add_child(folk)
	heap = Heap.new()
	heap.make(mix, 2032, 34)
	heap.fill = 0.0
	folk.add_child(heap)
	team = troupe(folk)
	rides = Gems.new()
	folk.add_child(rides)
	var best: String = mix[-1][0]
	for i in team.size():
		rides.add(Vector2.ZERO, Vector2.ZERO, best)
	fx = _Fx.new()
	fx.s = self
	world.add_child(fx)
	air = motes(world, 400)
	cloud_front = layer("asc_cloud", true)
	for l in [bay, belly]:
		l.lights("wave", 2.0)
		l.lights("blink", 1.0)
	sky.lights("wave", 2.0)
	_place(0.0)


func tick(delta: float) -> void:
	_advance(delta, "")
	st += delta
	match step:
		"rise":
			var u: float = clampf(t / RISE_S, 0.0, 1.0)
			crate_y = lerpf(START_Y, _ride_end(), 1.0 - pow(1.0 - u, 2.2))
			if u >= 1.0:
				_to("dock")
				_Sfx.play("clang", -8.0, 0.6)
				_Sfx.play("ship_door_close", -10.0, 0.8)
		"dock":
			doors = clampf(st / 0.9, 0.0, 1.0)
			heap.fill = clampf((st - 0.5) / 0.7, 0.0, 1.0)
			beam_a = maxf(0.0, beam_a - delta * 2.0)
			if st > BELT_AT:
				_to("belt")
				_Sfx.play("pull", -14.0, 0.6)
		"belt":
			crate_x = DOCK_X + 380.0 * soft(clampf(st / BELT_S, 0.0, 1.0))
			if st > BELT_S - 1.6 and j.veil.color.a < 0.5:
				j.fade(1.0, 1.4)
			if st > BELT_S:
				_to("out")
		"out":
			if st > 0.2:
				over = true
	_rising(delta)
	_place(delta)
	_team(delta)
	air.tick(delta)
	fx.queue_redraw()
	beam.queue_redraw()
	gems.queue_redraw()


func _to(s: String) -> void:
	step = s
	st = 0.0
	mark(s)


func _rising(delta: float) -> void:
	# the last of the minerals and the beam's sparks going up with them
	if step == "rise":
		_gem_t -= delta
		while _gem_t <= 0.0:
			_gem_t += 0.35
			gems.add(Vector2(DOCK_X + rng.randf_range(-26, 26), crate_y + rng.randf_range(120, 260)), Vector2(rng.randf_range(-3, 3), -rng.randf_range(150, 190)), pick(mix, rng))
		if rng.randf() < delta * 30.0:
			air.add(Vector2(DOCK_X + rng.randf_range(-34, 34), cam.y + V.y + 4.0), Vector2(0, -rng.randf_range(160, 260)), rng.randf_range(1.0, 2.4), 1.0, [Color("7fe0ff"), Color("bff4ff"), Color("ffd46a")][rng.randi() % 3])
	var top: float = BAY_FLOOR + HULL
	var i: int = gems.gs.size() - 1
	while i >= 0:
		var g: Dictionary = gems.gs[i]
		g["p"] += (g["v"] as Vector2) * delta
		if (g["p"] as Vector2).y < top:
			gems.gs.remove_at(i)
		i -= 1


func _place(delta: float) -> void:
	var want := Vector2((640.0 - V.x) / 2.0, maxf(0.0, crate_y + 12.0 - V.y * 0.46))
	if step != "rise":
		want.y = 0.0
	cam = want if delta <= 0.0 or step == "rise" else cam.lerp(want, 1.0 - exp(-delta * 2.0))
	world.position = -cam.round()
	# the sky: its ground at the start, high night at the bay
	var p: float = clampf((START_Y - crate_y) / (START_Y - BAY_FLOOR), 0.0, 1.0)
	sky.position = Vector2(-cam.x, round(lerpf(-1040.0, -80.0, p)))
	cloud_back.position.y = round(lerpf(-120.0, 420.0, ramp(p, 0.15, 0.55)))
	cloud_back.scroll_to(clock * 6.0)
	# the hauler overhead, closing in, until its belly is the whole sky
	hauler.position = Vector2(round(V.x / 2.0 - 500.0), round(lerpf(-300.0, -170.0, soft(ramp(p, 0.0, 0.7)))))
	hauler.modulate.a = 1.0 - ramp(p, 0.62, 0.74)
	hauler.visible = hauler.modulate.a > 0.0
	cloud_front.position.y = round(lerpf(V.y + 40.0, -140.0, ramp(p, 0.3, 0.62)))
	cloud_front.scroll_to(clock * 14.0 + 200.0)
	cloud_front.visible = cloud_front.position.y < V.y and cloud_front.position.y > -100.0


# Where the first row holds its minerals once in the bay: their feet just
# over the doors.
func _ride_end() -> float:
	var tall: float = 0.0
	for p in team:
		tall = maxf(tall, p.tall)
	return BAY_FLOOR - 6.0 - 3.0 - tall


func _team(delta: float) -> void:
	heap.position = Vector2(round(crate_x), BAY_FLOOR)
	for i in team.size():
		var p = team[i]
		var g: Dictionary = rides.gs[i]
		var hold := Vector2(DOCK_X - 15.0 + (i % 4) * 10.0, crate_y - (i / 4) * 30.0) + Vector2(sin(clock * 1.3 + i) * 1.0, 0)
		var at: Vector2 = hold + Vector2(0, 3.0 + p.tall)
		if step in ["dock", "belt", "out"]:
			# they let go: the minerals drop onto the doors, the keepers onto the heap
			var k: float = clampf(((st if step == "dock" else 9.0) - 0.3 - i * 0.1) / 0.6, 0.0, 1.0)
			var x: float = crate_x - 12.0 + (i % 4) * 8.0 - (i / 4) * 4.0
			var land := Vector2(x, BAY_FLOOR + heap.top_at(x - crate_x))
			at = at.lerp(land, k * k) + Vector2(0, -sin(k * PI) * 6.0)
			p.hover = 0.0 if k >= 1.0 else 1.0
			g["p"] = hold.lerp(Vector2(hold.x, BAY_FLOOR - 3.0), k * k)
			g["a"] = 1.0 - clampf((k - 0.8) / 0.2, 0.0, 1.0)
		else:
			p.hover = 1.0
			g["p"] = hold
			g["a"] = 1.0
		p.vel = Vector2(30, 0) if step == "belt" else Vector2(0, -20)
		p.position = at.round()
		p.tick(delta)
	rides.queue_redraw()


func _mouth(_who: String) -> Vector2:
	return Vector2(crate_x, crate_y) - cam + Vector2(0, -20)


class _Beam extends Node2D:
	var s

	func _init() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _draw() -> void:
		if s.beam_a <= 0.0:
			return
		var top: float = s.BAY_FLOOR + s.HULL
		var bot: float = s.cam.y + s.V.y + 8.0
		var half: float = s.HATCH_W / 2.0 - 6.0
		var x0: float = s.DOCK_X - half
		var clk: float = s.clock
		for x in range(int(x0), int(x0 + half * 2.0), 2):
			var e: float = absf((x - s.DOCK_X) / half)
			var a: float = (0.16 + 0.1 * (1.0 - e)) * s.beam_a
			draw_rect(Rect2(x, top, 1, bot - top), Color(0.35, 0.7, 0.85, a * (1.0 - e * e)))
		# rings running up
		var y: float = bot - fposmod(clk * 220.0, 26.0)
		while y > top:
			draw_rect(Rect2(x0, round(y), half * 2.0, 1), Color(0.5, 0.9, 1.0, 0.18 * s.beam_a))
			y -= 26.0


class _Fx extends Node2D:
	var s

	func _draw() -> void:
		# the hatch's doors, sliding shut under them
		var half: float = s.HATCH_W / 2.0
		var w: float = half * s.doors
		for side in [-1.0, 1.0]:
			var x: float = s.DOCK_X - half if side < 0.0 else s.DOCK_X + half - w
			if w >= 1.0:
				draw_rect(Rect2(round(x), s.BAY_FLOOR, round(w), 6), Color("2a313d"))
				draw_rect(Rect2(round(x), s.BAY_FLOOR, round(w), 1), Color("76828f"))
				for k in range(0, int(w), 6):
					draw_rect(Rect2(round(x) + k, s.BAY_FLOOR + 2, 3, 3), Color("f2b632") if int(k / 6) % 2 == 0 else Color("151a22"))
