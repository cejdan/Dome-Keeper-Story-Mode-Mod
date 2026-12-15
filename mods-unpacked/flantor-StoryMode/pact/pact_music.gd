extends Node

# The pact's music (#478; art/music/pact_score.py), read from the OGGs' bytes
# like the boss score. One cue at a time, crossfaded; notes and bells on top.

const DIR := "res://mods-unpacked/flantor-StoryMode/music/pact_"
const LOOPS := ["call", "city", "well"]
const GAIN_DB := 4.0

static var _streams: Dictionary = {}

var dir: String = DIR                # another ending's music (#482: quota/)
var loops: Array = LOOPS
var cue: String = ""
var log_: Array = []                 # cues and notes played (playtests)
var _on: Dictionary = {}             # cue -> [player, goal dB, dB per second]
var _paused: bool = false


static func stream(n: String, loop: bool, dir_: String = DIR) -> AudioStreamOggVorbis:
	var key: String = dir_ + n
	if not _streams.has(key):
		var b: PackedByteArray = FileAccess.get_file_as_bytes(key + ".ogg") if FileAccess.file_exists(key + ".ogg") else PackedByteArray()
		var s = AudioStreamOggVorbis.load_from_buffer(b) if not b.is_empty() else null
		if s != null:
			s.loop = loop
		_streams[key] = s
	return _streams[key]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func play(n: String, db: float = 0.0, fade_in: float = 0.0, fade_out: float = 1.5) -> void:
	for c: String in _on:
		if c != n:
			_on[c][1] = -70.0
			_on[c][2] = 60.0 / maxf(0.05, fade_out)
	cue = n
	log_.append(n)
	if n == "":
		return
	if _on.has(n) and is_instance_valid(_on[n][0]):
		_on[n][1] = db + GAIN_DB
		return
	var st = stream(n, n in loops, dir)
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.bus = "Music"
	p.volume_db = db + GAIN_DB if fade_in <= 0.0 else -40.0
	add_child(p)
	p.play()
	_on[n] = [p, db + GAIN_DB, 40.0 / maxf(0.05, fade_in) if fade_in > 0.0 else 200.0]


func volume(db: float, secs: float) -> void:
	if _on.has(cue):
		_on[cue][1] = db + GAIN_DB
		_on[cue][2] = absf(_on[cue][0].volume_db - db - GAIN_DB) / maxf(0.05, secs)


# Where the cue playing now is, in seconds (-1 without one). The scenes keep
# their time by it, so picture and music can't drift apart.
func at() -> float:
	if cue == "" or not _on.has(cue) or not is_instance_valid(_on[cue][0]) or not _on[cue][0].playing:
		return -1.0
	var p: AudioStreamPlayer = _on[cue][0]
	return p.get_playback_position() + (AudioServer.get_time_since_last_mix() if not p.stream_paused else 0.0)


# One note, `semis` over D5.
func note(n: String, semis: float, db: float = 0.0) -> void:
	var st = stream(n, false, dir)
	if st == null and dir != DIR:
		st = stream(n, false)
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.bus = "Music"
	p.volume_db = db + GAIN_DB
	p.pitch_scale = pow(2.0, semis / 12.0)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	log_.append("%s%d" % [n, int(semis)])


# A cue on top of the one playing (the city's answers).
func play_over(n: String, db: float = 0.0) -> void:
	note(n, 0.0, db)


func pause(on: bool) -> void:
	if on == _paused:
		return
	_paused = on
	for c in get_children():
		if c is AudioStreamPlayer:
			c.stream_paused = on


func _process(delta: float) -> void:
	if _paused:
		return
	for c: String in _on.keys():
		var e: Array = _on[c]
		var p = e[0]
		if not is_instance_valid(p):
			_on.erase(c)
			continue
		p.volume_db = move_toward(p.volume_db, e[1], e[2] * delta)
		if e[1] <= -60.0 and p.volume_db <= -55.0:
			p.queue_free()
			_on.erase(c)
