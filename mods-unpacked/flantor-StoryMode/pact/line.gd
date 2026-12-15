extends Node2D

# One spoken line of the pact (#478). The keeper's are blue and typed; as they
# fade they turn to runes, on their way out. The creatures' are red: they
# arrive in runes and the translators turn them to English, letter by letter.
# "company": the beacon's amber type. "runes": blue runes that stay runes for a
# while, then read in English for the player alone (the last line).
# "you": the keeper in Fill Quota's ending (#482): blue and typed, and it
# fades out as it is, no runes (no translators sing it).
# The owner places the node; the text is centred on it and grows downward.

const Pact = preload("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
const Runes = preload("res://mods-unpacked/flantor-StoryMode/pleas/runes.gd")
static var _Runes = Runes  # calls go through this: lazy_preload makes const-preload calls slow
const Sfx = preload("res://mods-unpacked/flantor-StoryMode/boss/sfx.gd")
static var _Sfx = Sfx  # calls go through this: lazy_preload makes const-preload calls slow

signal finished

const TYPE_CPS := 30.0
const DECODE_CPS := 26.0
const RUNE_HOLD_S := 0.55
const OUT_S := 0.45

var who: String = "keeper"
var text: String = ""
var phase: String = "in"         # in (typed or decoded), hold, out, over
var _t: float = 0.0
var _chars: float = 0.0
var _hold: float = 1.6
var _label: RichTextLabel
var _last: String = ""
var hold_extra: float = 0.0
var rune_wait: float = 0.0       # "runes": how long they stay unread


func setup(w: String, line: String, font_size: int, width: float) -> void:
	who = w
	text = line
	_hold = 1.1 + 0.045 * line.length() + hold_extra
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f: Font = _Runes.font()
	_label.add_theme_font_override("normal_font", f if f != null else load("res://gui/fonts/FontLarge.tres"))
	_label.add_theme_font_size_override("normal_font_size", font_size)
	_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var col: Color = {"creature": Pact.RED, "company": Pact.COMPANY}.get(who, Pact.BLUE)
	_label.add_theme_color_override("default_color", col)
	_label.add_theme_color_override("font_outline_color", Color("080510"))
	_label.add_theme_constant_override("outline_size", maxi(4, font_size / 3))
	_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.05, 0.9))
	var sh: int = maxi(1, font_size / 12)
	_label.add_theme_constant_override("shadow_offset_x", sh)
	_label.add_theme_constant_override("shadow_offset_y", sh)
	_label.custom_minimum_size = Vector2(width, 0)
	_label.size = Vector2(width, 0)
	_label.position = Vector2(-width / 2.0, 0)
	add_child(_label)
	modulate.a = 0.0
	_show(0)


# A key press: the rest of the line at once, then on.
func hurry() -> void:
	match phase:
		"in":
			if who != "runes":
				_chars = text.length()
		"hold":
			if who != "runes":
				_to("out")


func _to(p: String) -> void:
	phase = p
	_t = 0.0


func tick(delta: float) -> void:
	_t += delta
	match phase:
		"in":
			modulate.a = minf(1.0, modulate.a + delta * 5.0)
			var wait: float = RUNE_HOLD_S if who == "creature" else rune_wait if who == "runes" else 0.0
			if _t > wait:
				var before: int = int(_chars)
				var cps: float = DECODE_CPS if who in ["creature", "runes"] else TYPE_CPS
				# a short breath at each full stop
				if before > 0 and before < text.length() and text[before - 1] in [".", "?", "!", ":"]:
					cps *= 0.12
				_chars = minf(text.length(), _chars + delta * cps)
				if int(_chars) != before and int(_chars) % 3 == 0:
					if who == "creature":
						_Sfx.play("pact_tick", -20.0, randf_range(0.7, 0.85))
					elif who != "runes":
						_Sfx.play("pact_tick", -22.0, randf_range(1.25, 1.45))
			_show(int(_chars))
			if int(_chars) >= text.length():
				_to("hold")
		"hold":
			modulate.a = 1.0
			_show(text.length())
			if _t >= _hold:
				_to("out")
		"out":
			modulate.a = clampf(1.0 - _t / OUT_S, 0.0, 1.0)
			_show(text.length())
			if _t >= OUT_S:
				_to("over")
				finished.emit()
		"over":
			modulate.a = 0.0


func _show(n: int) -> void:
	var s: String
	match who:
		"creature", "runes":
			s = text.substr(0, n) + _Runes.runify(text.substr(n))
		"company":
			s = text.substr(0, n) + ("_" if phase == "in" else "")
		"you":
			s = text.substr(0, n)
		_:
			if phase == "out":
				# it leaves as runes, left to right
				var k: int = int(text.length() * clampf(_t / (OUT_S * 0.6), 0.0, 1.0))
				s = _Runes.runify(text.substr(0, k)) + text.substr(k)
			else:
				s = text.substr(0, n)
	if s == _last:
		return
	_last = s
	s = s.replace("[", "[lb]")
	if who in ["creature", "runes"]:
		s = "[wave amp=14 freq=2.4 connected=1]%s[/wave]" % s
	_label.text = "[center]%s[/center]" % s


# About how wide it is at its widest (the runes run wider than the words).
func wide() -> float:
	if _label == null:
		return 0.0
	var per: float = _label.get_theme_font_size("normal_font_size") * (0.62 if who in ["creature", "runes"] else 0.42)
	return minf(_label.size.x, text.length() * per)


func height() -> float:
	return _label.get_content_height() if _label != null else 0.0
