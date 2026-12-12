extends Node2D

# The bridge's system console (#486), full size over the station's picture,
# in the look of the miners' logs (beats/LogBox.gd): a green terminal with
# scanlines and a faint flicker. The header, the command typed, then the
# logs one line at a time, oldest at the top (Quota.log_lines); an ERROR
# line in red, the border flaring with it. Driven by quota/scene_station.gd
# (tick, hurry, close); the journey's own hint says which key closes it.

const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")
const Sfx = preload("res://mods-unpacked/flantor-StoryMode/boss/sfx.gd")
static var _Sfx = Sfx  # calls go through this: lazy_preload makes const-preload calls slow

const GREEN := Color("2fbf78")
const GREEN_TEXT := Color("9ef5c8")
const GREEN_DIM := Color("1d6b47")
const BG := Color("06120c")
const RED := Color("ff6f5e")
const RED_DIM := Color("6b241d")
const CMD_CPS := 16.0

var j
var lines: Array = []                # [text, level]
var shown: int = 0                   # lines out in full
var chars: float = 0.0               # of the line being typed
var cmd: float = 0.0                 # of the command
var phase: String = "open"           # open, cmd, lines, done, close, gone
var pt: float = 0.0
var a: float = 0.0                   # how far open
var wait: float = 0.0
var idle: float = 0.0                # since the last line stood there
var flare: float = 0.0               # an error just came in
var clock: float = 0.0
var mono: Font
var fs: int = 20
var live: bool = false               # no command: the system writing as it happens (after the drone)


func setup(journey, ls: Array, live_: bool = false) -> void:
	j = journey
	lines = ls
	live = live_
	name = "StoryQuotaLogs"
	mono = load("res://gui/fonts/FontNormalMonospace.tres")
	_Sfx.play("q_term_open", -6.0, 1.0)


func finished() -> bool:
	return phase == "done"


func gone() -> bool:
	return phase == "gone"


# The line being typed comes out at once.
func hurry() -> void:
	if phase == "lines" and shown < lines.size() and chars > 0.0:
		chars = float(String(lines[shown][0]).length())


func close() -> void:
	if phase in ["close", "gone"]:
		return
	phase = "close"
	pt = 0.0
	_Sfx.play("q_term_exit", -6.0, 1.0)


func tick(delta: float) -> void:
	pt += delta
	clock += delta
	flare = maxf(0.0, flare - delta * 1.6)
	match phase:
		"open":
			a = clampf(pt / 0.35, 0.0, 1.0)
			if pt > 0.6:
				phase = "lines" if live else "cmd"
				pt = 0.0
				wait = 0.8 if live else 0.0
		"cmd":
			var n0: int = int(cmd)
			cmd += CMD_CPS * delta
			if int(cmd) != n0 and int(cmd) <= Quota.LOG_COMMAND.length() and Quota.LOG_COMMAND[mini(int(cmd), Quota.LOG_COMMAND.length()) - 1] != " ":
				_Sfx.play("q_type", -22.0, randf_range(1.3, 1.6))
			if cmd >= Quota.LOG_COMMAND.length() + 8.0:
				phase = "lines"
				pt = 0.0
				wait = 0.3
		"lines":
			if wait > 0.0:
				wait -= delta
				return
			var text: String = lines[shown][0]
			var c0: int = int(chars)
			chars += Quota.LOG_CPS * delta
			if int(chars) / 5 != c0 / 5 and int(chars) < text.length():
				_Sfx.play("q_type", -27.0, randf_range(1.4, 1.7))
			if chars >= text.length():
				chars = 0.0
				var err: bool = lines[shown][1] == "ERROR"
				shown += 1
				_Sfx.play("q_type", -12.0 if err else -18.0, 0.7 if err else 1.0)
				if err:
					flare = 1.0
				if shown >= lines.size():
					phase = "done"
					idle = 0.0
				elif shown == lines.size() - 1:
					wait = Quota.LOG_LAST_WAIT_S
				elif err and lines[shown][1] == "ERROR":
					wait = Quota.LOG_ERROR_S
				else:
					wait = Quota.LOG_LINE_S
		"done":
			idle += delta
		"close":
			a = clampf(1.0 - pt / 0.3, 0.0, 1.0)
			if pt > 0.35:
				phase = "gone"
	queue_redraw()


# The font's size to fit the screen: every line on one row, all of them on it.
func _fit(s: Vector2) -> void:
	var longest: String = Quota.LOG_TITLE
	for l: Array in lines:
		if String(l[0]).length() > longest.length():
			longest = l[0]
	fs = clampi(int(s.y / 34.0), 11, 26)
	while fs > 9:
		var w: float = mono.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var h: float = (lines.size() + 4) * fs * 1.32
		if w <= s.x * 0.86 - fs * 3.0 and h <= s.y * 0.8:
			break
		fs -= 1


func _draw() -> void:
	if a <= 0.0 or j == null:
		return
	var s: Vector2 = j.screen()
	_fit(s)
	var lh: float = round(fs * 1.32)
	var pad: float = round(fs * 1.5)
	var tw: float = 0.0
	for l: Array in lines:
		tw = maxf(tw, mono.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	tw = maxf(tw, mono.get_string_size(Quota.LOG_TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var w: float = round(tw + pad * 2.0)
	var h: float = round((lines.size() + (2 if live else 3)) * lh + pad * 2.0)
	var open_k: float = soft(a)
	var r := Rect2(round((s.x - w) / 2.0), round((s.y - h) / 2.0 - s.y * 0.03), w, round(h * (0.08 + 0.92 * open_k)))
	r.position.y += round((h - r.size.y) / 2.0)
	# the room dims behind it
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.0, 0.03, 0.02, 0.55 * a))
	var flick: float = 0.97 + 0.03 * sin(clock * 47.0) + (0.04 * sin(clock * 3.1) if fposmod(clock, 7.0) < 0.2 else 0.0)
	# glow round it, the frame, the screen
	for g in range(4, 0, -1):
		var gc: Color = GREEN.lerp(RED, flare)
		draw_rect(r.grow(g * 4.0), Color(gc.r, gc.g, gc.b, 0.035 * a * (5 - g)))
	draw_rect(r.grow(3.0), GREEN_DIM.lerp(RED_DIM, flare) * Color(1, 1, 1, a))
	draw_rect(r, Color(BG.r, BG.g, BG.b, 0.97 * a))
	if open_k < 0.98:
		return
	var x0: float = r.position.x + pad
	var y: float = r.position.y + pad + fs
	var ca: float = a * flick
	draw_string(mono, Vector2(x0, y), Quota.LOG_TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(GREEN.r, GREEN.g, GREEN.b, ca * 0.8))
	draw_rect(Rect2(x0, y + lh * 0.35, r.size.x - pad * 2.0, 1), Color(GREEN_DIM.r, GREEN_DIM.g, GREEN_DIM.b, ca))
	y += lh * 1.2
	var caret := Vector2(x0, y)
	if not live:
		var c: String = Quota.LOG_COMMAND.substr(0, int(cmd))
		draw_string(mono, Vector2(x0, y), c, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(GREEN_TEXT.r, GREEN_TEXT.g, GREEN_TEXT.b, ca))
		caret = Vector2(x0 + mono.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, y)
		y += lh
	for i in mini(shown + 1, lines.size()):
		var l: Array = lines[i]
		var text: String = l[0]
		if i == shown:
			if phase != "lines" or wait > 0.0:
				break
			text = text.substr(0, int(chars))
		var err: bool = l[1] == "ERROR"
		var col: Color = RED if err else GREEN_TEXT
		# the newest line brighter, the old ones settle
		var age: int = shown - i
		var k: float = 1.0 if age <= 0 else clampf(1.0 - age * 0.035, 0.62, 1.0)
		draw_string(mono, Vector2(x0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.r, col.g, col.b, ca * k))
		caret = Vector2(x0 + mono.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, y)
		y += lh
		if i == shown:
			break
	if phase in ["cmd", "lines", "done"]:
		if phase == "done" or (phase == "lines" and wait > 0.0):
			caret = Vector2(x0, y)
		if fposmod(clock, 1.0) < 0.55:
			draw_rect(Rect2(caret.x + 2.0, caret.y - fs * 0.78, round(fs * 0.55), round(fs * 0.9)), Color(GREEN_TEXT.r, GREEN_TEXT.g, GREEN_TEXT.b, ca * 0.85))
	# scanlines over the screen
	var sy: float = r.position.y
	while sy < r.end.y:
		draw_rect(Rect2(r.position.x, sy, r.size.x, 1), Color(0, 0, 0, 0.18 * a))
		sy += 3.0
	# a band of light rolling down it
	var band: float = fposmod(clock * 60.0, r.size.y + 80.0) - 40.0
	draw_rect(Rect2(r.position.x, r.position.y + clampf(band, 0.0, r.size.y), r.size.x, clampf(minf(40.0, r.size.y - band), 0.0, 40.0)), Color(GREEN.r, GREEN.g, GREEN.b, 0.025 * a))


static func soft(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
