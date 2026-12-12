extends CanvasLayer

# The pact's journey (#478): the scenes after the parley, on one layer over the
# game and under the menus and the end screen. Each plays in a small viewport
# drawn up in whole pixels; the words go on top at full size.
#
#   flight  over the clouds to the hidden city
#   city    the walk through it, and the song's first lines at the well
#   song    the Long Song, all of it, down to the great eye
#   orbit   "Several Months Later"; the planet alight, and the company
#   home    the village: another light is falling
#   fall    the next digger's dome, coming down
#
# Every player's keeper is in it (`cast`). Player one (the host online) leads:
# walks, sings, hurries a line, skips a scene. Everyone else's game follows
# (`follow()`, sent by pact_director.gd): the same scene, the same steps, the
# same notes. A follower whose scene is over waits for the leader's next one.
# `finished` comes
# after the last scene; the landing then plays in the level itself
# (play_world, pact/landing.gd), which stays in view behind the end screen.

const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
const Line = preload("res://mods-unpacked/flantor-StoryMode/pact/line.gd")
const ShipArt = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship_art.gd")
static var _ShipArt = ShipArt  # calls go through this: lazy_preload makes const-preload calls slow
const SurfaceShot = preload("res://mods-unpacked/flantor-StoryMode/endings/surface_shot.gd")
static var _SurfaceShot = SurfaceShot  # calls go through this: lazy_preload makes const-preload calls slow

signal finished
signal scene_started(name: String)
signal led(what: String, data: Array)   # the leader's moves, for the other games

const SCENES := ["flight", "city", "song", "orbit", "home", "fall"]
const STAGES := ["parley", "flight", "city", "song", "orbit", "home", "fall", "landing"]
const MAX_W := 960.0

var music                             # pact_music.gd
var input = null                      # pact_input.gd
var note: String = ""                # a line under the picture (waiting for teammates)
var chains: int = 0                   # broken this run (scene_song.gd)
var cast: Array = []                  # every player's keeper (keeper_puppet.gd specs), player one first
var leader: bool = true               # this game leads
var led_at: int = -1                  # follower: the stage the leader is at (STAGES) ...
var led_x: float = -1.0               # ... and where they walk (scene_city.gd)
var came_in: bool = false             # splitscreen: the picture was cut to one view on black
var vp: SubViewport
var pic: TextureRect
var back: ColorRect
var veil: ColorRect                   # fades, any colour
var words: Node2D
var hud: Node2D
var view_h: float = 360.0
var scene = null
var scene_name: String = ""
var done: bool = false
var shown: Array = []                 # every line shown: [scene, who, text]
var _line = null
var _line_at: Callable
var _lines: Array = []                # waiting: [who, text, at, extra hold]
var _veil_goal: float = 0.0
var _veil_rate: float = 1.0
var _held: float = 0.0
var _skip: bool = false
var rate: float = 1.0                 # playtests run it faster
var world = null                      # the parley (pact/parley.gd): played in the level itself
var hint: String = ""                 # what the keys do now ("" none)
var arrow_hints: Array = [Pact.WALK_HINT]   # hints shown with the left and right keys
var _hint_a: float = 0.0


func _ready() -> void:
	layer = 1
	name = "StoryPactJourney"
	process_mode = Node.PROCESS_MODE_ALWAYS
	back = ColorRect.new()
	back.color = Color.BLACK
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	add_child(vp)
	pic = TextureRect.new()
	pic.texture = vp.get_texture()
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	veil = ColorRect.new()
	veil.color = Color(0, 0, 0, 1)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	words = Node2D.new()
	add_child(words)
	hud = _Hud.new()
	hud.j = self
	add_child(hud)
	set_view(360.0)


func screen() -> Vector2:
	return get_viewport().get_visible_rect().size


# The view's height in scene pixels; its width follows the window (to MAX_W).
func set_view(h: float) -> void:
	view_h = h
	var s: Vector2 = screen()
	var w: float = ceilf(h * s.x / s.y)
	if w > MAX_W:
		w = MAX_W
		h = ceilf(w * s.y / s.x)
		view_h = h
	w = maxf(w, 480.0)
	vp.size = Vector2i(int(w), int(h))
	_fit()


func view() -> Vector2:
	return Vector2(vp.size)


func _fit() -> void:
	var s: Vector2 = screen()
	var v: Vector2 = view()
	var k: float = minf(s.x / v.x, s.y / v.y)
	if absf(k - round(k)) < 0.02:
		k = maxf(1.0, round(k))
	pic.size = v * k
	pic.position = ((s - pic.size) / 2.0).round()
	back.size = s
	veil.size = s


# A point of the scene on the screen.
func to_screen(p: Vector2) -> Vector2:
	return pic.position + p * pic.size / view()


# The parley and the landing, at the dome: the same words, keys and fades,
# over the level.
func play_world(p, n: String = "parley") -> void:
	world = p
	scene_name = n
	scene = p
	hud.title = ""
	_skip = false
	pic.visible = false
	back.visible = false
	veil.color = Color(0, 0, 0, 1.0 if came_in else 0.0)
	fade(0.0, 1.0)
	came_in = false
	p.j = self
	p.start()
	lead("scene", [n])
	scene_started.emit(n)
	while not p.over and not _skip and not _past(n):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	clear_lines()
	hint = ""
	if not p.over:
		fade(1.0, 0.5)
		await wait(0.55)
	if n == "parley":
		await _leader_goes(n)
	world = null
	scene = null
	if not is_inside_tree() or p.get("stays") == true:
		return
	pic.visible = true
	back.visible = true
	veil.color = Color.BLACK
	p.leave()


# Plays the scenes from `from` on. Await it.
func play(from: String = "flight") -> void:
	var i0: int = maxi(0, SCENES.find(from))
	for i in range(i0, SCENES.size()):
		await _play_scene(SCENES[i])
		if not is_inside_tree() or done:
			return
	done = true
	finished.emit()


func _play_scene(n: String) -> void:
	scene_name = n
	_skip = false
	_held = 0.0
	clear_lines()
	hint = ""
	set_view(360.0)
	hud.title = Pact.LATER if n == "orbit" else ""
	hud.title_t = 0.0
	scene = load(Story.MOD_DIR + "pact/scene_%s.gd" % n).new()
	scene.j = self
	scene.V = view()
	vp.add_child(scene)
	scene.start()
	lead("scene", [n])
	ModLoaderLog.info("Pact: %s" % n, Story.LOG)
	scene_started.emit(n)
	while not scene.over and not _skip and not done and not _past(n):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if done:
		return
	if not scene.over:
		clear_lines()
		hud.title = ""
		fade(1.0, 0.5)
		await wait(0.55)
	await _leader_goes(n)
	if not is_inside_tree():
		return
	var old = scene
	scene = null
	old.queue_free()


# --- together -----------------------------------------------------------------------

func lead(what: String, data: Array = []) -> void:
	if leader:
		led.emit(what, data)


# What the leader did, on everyone else's game.
func follow(what: String, data: Array) -> void:
	match what:
		"scene":
			led_at = maxi(led_at, STAGES.find(data[0]))
		"walk":
			led_x = data[0]
		"hurry":
			if _line != null:
				_line.hurry()
		"skip":
			if data[0] == scene_name and scene != null and not _skip:
				_skip = true
				scene.mark("skipped")
		_:
			if scene != null and scene.has_method("follow"):
				scene.follow(what, data)


# The leader has moved on from stage `n`.
func _past(n: String) -> bool:
	return not leader and led_at > STAGES.find(n)


func _leader_goes(n: String) -> void:
	while not leader and not done and not _past(n):
		await get_tree().process_frame
		if not is_inside_tree():
			return


# The run's end screen comes: no more words or scenes, the picture stays.
func close() -> void:
	clear_lines()
	hint = ""
	if not done and world == null:
		done = true


# Real seconds, standing still while the game is paused.
func wait(secs: float) -> void:
	var left: float = secs
	while left > 0.0 and is_inside_tree():
		await get_tree().process_frame
		left -= _delta()


func _delta() -> float:
	if _stopped():
		return 0.0
	return minf(get_process_delta_time(), 0.1) * rate


# The pause menu is open (online the menu doesn't stop the team's game, and
# the pact goes on).
func _stopped() -> bool:
	return GameWorld.paused or (Network.is_offline_mode() and Level.stage != null and is_instance_valid(Level.stage) and Level.stage.pauseMenuOpen)


func fade(to: float, secs: float, col = null) -> void:
	if col != null:
		var a: float = veil.color.a
		veil.color = col
		veil.color.a = a
	_veil_goal = to
	_veil_rate = 1.0 / maxf(0.01, secs)


# --- words ------------------------------------------------------------------------

# Queues lines; `at` gives where each stands, in scene pixels (its middle,
# the text grows up from there). With more players in it, the team's words.
func say(lines: Array, at: Callable, extra: float = 0.0) -> void:
	for l: Array in lines:
		_lines.append([l[0], Pact.TEAM_LINES.get(l[1], l[1]) if cast.size() > 1 else l[1], at, extra])


func speaking() -> bool:
	return _line != null or not _lines.is_empty()


# The last line queued stands there in full (or is gone again).
func read_out() -> bool:
	return _lines.is_empty() and (_line == null or _line.phase != "in")


func clear_lines() -> void:
	_lines.clear()
	if _line != null:
		_line.queue_free()
		_line = null


func _tick_words(delta: float) -> void:
	if _line == null and not _lines.is_empty():
		var n: Array = _lines.pop_front()
		_line = Line.new()
		_line.hold_extra = n[3]
		if n[0] == "runes":
			_line.rune_wait = 3.2
		(world.words if world != null else words).add_child(_line)
		_line_at = n[2]
		_line.setup(n[0], n[1], 36, minf(1180.0, screen().x * 0.72) if world == null else minf(screen().x * 0.56, world.word_width(n[0])))
		shown.append([scene_name, n[0], n[1]])
	if _line != null and world != null:
		# over who says it, in the level, so every split view has it
		_line.tick(delta)
		var k: float = world.word_scale()
		_line.scale = Vector2(k, k)
		var wp: Vector2 = _line_at.call(_line.who)
		_line.position = Vector2(world.keep_in(wp.x, _line.wide() * k), wp.y - _line.height() * k)
		if _line.phase == "over":
			_line.queue_free()
			_line = null
	elif _line != null:
		_line.tick(delta)
		var p: Vector2 = to_screen(_line_at.call(_line.who))
		var half: float = _line.text.length() * 11.0
		p.x = clampf(p.x, minf(half + 30.0, screen().x / 2.0), maxf(screen().x - half - 30.0, screen().x / 2.0))
		p.y = clampf(p.y - _line.height(), 24.0, screen().y - _line.height() - 24.0)
		_line.position = p.round()
		if _line.phase == "over":
			_line.queue_free()
			_line = null


# --- input ------------------------------------------------------------------------

func tapped() -> void:
	if _stopped() or done or not leader:
		return
	if scene != null and scene.has_method("wants_tap") and scene.wants_tap():
		scene.tap()
		return
	if _line != null:
		_line.hurry()
		lead("hurry")
	if scene != null:
		scene.tap()


func walk_dir() -> float:
	return input.dir if leader and input != null and is_instance_valid(input) else 0.0


# --- every frame --------------------------------------------------------------------

func _process(_d: float) -> void:
	if _SurfaceShot.mine_view_open():
		if visible:
			ModLoaderLog.info("Pact: the mine view opens, the picture steps aside", Story.LOG)
		visible = false
		return
	visible = true
	_fit()
	var delta: float = _delta()
	if music != null:
		music.pause(delta <= 0.0 and _stopped())
	if delta <= 0.0:
		return
	if scene != null:
		scene.tick(delta)
	_tick_words(delta)
	veil.color.a = move_toward(veil.color.a, _veil_goal, _veil_rate * delta)
	# hold to skip a scene
	var held: bool = leader and input != null and is_instance_valid(input) and input.held and not done
	_held = clampf(_held + (delta / rate if held else -delta * 2.0), 0.0, Pact.SKIP_HOLD_S)
	if held and _held >= Pact.SKIP_HOLD_S and scene != null and not _skip:
		_skip = true
		_held = 0.0
		lead("skip", [scene_name])
		scene.mark("skipped")
	_hint_a = move_toward(_hint_a, 1.0 if hint != "" and leader else 0.0, delta * 2.0)
	hud.hint_a = _hint_a
	if hint != "":
		hud.hint = hint
	hud.note = note
	hud.held = _held / Pact.SKIP_HOLD_S
	hud.title_t += delta
	hud.queue_redraw()


# The keys' hint and the skip ring, full size.
class _Hud extends Node2D:
	static var _A = ShipArt
	var j
	var hint: String = ""
	var hint_a: float = 0.0
	var held: float = 0.0
	var clock: float = 0.0
	var title: String = ""            # "Several Months Later"
	var note: String = ""
	var title_t: float = 0.0

	func _draw() -> void:
		clock += get_process_delta_time()
		var s: Vector2 = j.screen()
		if title != "" and title_t < Pact.LATER_S:
			var ta: float = clampf((title_t - 0.5) / 0.9, 0.0, 1.0) * clampf((Pact.LATER_S - title_t) / 0.9, 0.0, 1.0)
			var tf: Font = load("res://gui/fonts/FontLarge.tres")
			# a long one (#482's cards) comes down in size to fit
			var fs: int = 60
			var tt: float = tf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if tt > s.x * 0.9:
				fs = int(floor(fs * s.x * 0.9 / tt))
				tt = tf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tp := Vector2(round((s.x - tt) / 2.0), round(s.y * 0.5 + fs / 3.0))
			draw_string_outline(tf, tp, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(0.16, 0.08, 0.22, ta * 0.8))
			draw_string(tf, tp, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.95, 0.84, ta))
		if note != "":
			var nf: FontFile = _A._font_small()
			var nx: float = round((s.x - nf.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x) / 2.0)
			draw_string_outline(nf, Vector2(nx, round(s.y * 0.925)), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 12, Color(0.04, 0.03, 0.07, 0.9))
			draw_string(nf, Vector2(nx, round(s.y * 0.925)), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.96, 0.93, 0.85, 0.7 + 0.2 * sin(clock * 2.0)))
		if held > 0.12:
			var c: Vector2 = Vector2(s.x - 70, s.y - 70)
			draw_arc(c, 22.0, 0, TAU, 40, Color(0, 0, 0, 0.55), 9.0)
			draw_arc(c, 22.0, -PI / 2.0, -PI / 2.0 + TAU * held, 40, Color("f4ecd8"), 5.0)
		if hint_a <= 0.0:
			return
		var f: FontFile = _A._font_small()
		var sz: int = 32
		var keys: Array = ["<", ">"] if hint in j.arrow_hints else [_key()]
		var tw: float = f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var w: float = tw + 16.0
		for k: String in keys:
			w += _cap_w(f, k, sz) + 8.0
		var x: float = round((s.x - w) / 2.0)
		var y: float = round(s.y * 0.925)
		var a: float = hint_a * (0.8 + 0.2 * sin(clock * 3.0))
		for k: String in keys:
			var cw: float = _cap_w(f, k, sz)
			var r := Rect2(x, y - 30, cw, 40)
			draw_rect(r.grow(4.0), Color(0.04, 0.05, 0.07, a))
			draw_rect(r, Color(0.91, 0.88, 0.80, a))
			draw_rect(Rect2(r.position + Vector2(0, 34), Vector2(cw, 6)), Color(0.60, 0.57, 0.49, a))
			if k in ["<", ">"]:
				var d: float = 1.0 if k == ">" else -1.0
				var m: Vector2 = r.get_center() + Vector2(0, -3)
				draw_colored_polygon(PackedVector2Array([m + Vector2(8 * d, 0), m + Vector2(-6 * d, -9), m + Vector2(-6 * d, 9)]), Color(0.1, 0.09, 0.07, a))
			else:
				draw_string(f, Vector2(x + 10, y), k, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0.1, 0.09, 0.07, a))
			x += cw + 8.0
		x += 12.0
		draw_string_outline(f, Vector2(x, y), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 12, Color(0.04, 0.03, 0.07, a))
		draw_string(f, Vector2(x, y), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0.96, 0.93, 0.85, a))

	func _cap_w(f: FontFile, k: String, sz: int) -> float:
		return 40.0 if k in ["<", ">"] else maxf(40.0, f.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 20.0)

	func _key() -> String:
		return j.key_name()


# The use key's name, as the ship's hatch shows it (endgame/ship.gd).
func key_name() -> String:
	var dev: int = input.deviceId if input != null and is_instance_valid(input) else 0
	if Options.useGamepad(dev):
		return "A"
	for ev in InputMap.action_get_events("ui_select"):
		if ev is InputEventKey:
			var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			var n: String = OS.get_keycode_string(code)
			if n != "":
				return n.to_upper().substr(0, 5)
	return "E"
