extends "res://mods-unpacked/flantor-StoryMode/pact/pact_music.gd"

# Fill Quota's music (#482, v2 #486). The pact's player for our own cues
# (music/quota_*.ogg, art/music/quota_score.py), and on top of it the game's
# own soundtrack played live through effects: the company's sound is vanilla's
# mining music. A track (`vplay`) gets a bus of its own, made here and sent to
# Music (so the player's music volume holds), with a high pass, a low pass, a
# chorus and a reverb; its speed, level, filters and wet follow `vset` over
# time. Nothing of vanilla's music is copied into the mod: it is read from the
# game's own files and changed as it plays.
#
#   the hauler   the title theme slowed to half speed, filtered, huge
#   recycling    the tape stops (vtape)
#   the dock     the mining music heard faint through the satellite's hull
#   the station  the same song from a broken speaker in the bay; in the
#                cloning room each tank hums its keeper's own theme under the
#                liquid, louder as the keeper passes
#   the drone    the speaker's song runs down like a tape (vtape), the tanks
#                go quiet
#   the launch   the game's own opening: the next keeper's title theme as
#                the relay drops the pod and the new dome falls

const FX_HP := 0
const FX_LP := 1
const FX_CHORUS := 2
const FX_REVERB := 3

# The keepers' own themes and the titles, by kind (systems/audio/Audio.gd).
const TITLE_INTRO: Dictionary = {
	"keeper1": "res://content/music/keeper1_title_intro.ogg",
	"keeper2": "res://content/music/keeper2_title_intro.ogg",
	"keeper3": "res://content/music/keeper3/keeper3_title_intro.ogg",
	"keeper4": "res://content/music/keeper4/keeper4_title_intro.ogg",
}
const TITLE_LOOP: Dictionary = {
	"keeper1": "res://content/music/keeper1_title_loop.ogg",
	"keeper2": "res://content/music/keeper2_title_loop.ogg",
	"keeper3": "res://content/music/keeper3/keeper3_title_loop.ogg",
	"keeper4": "res://content/music/keeper4/keeper4_title_loop.ogg",
}
const THEME: Dictionary = {
	"keeper1": "res://content/music/ENGINEER The Engineer.ogg",
	"keeper2": "res://content/music/ASSESSOR The Assessor.ogg",
	"keeper3": "res://content/music/keeper3/keeper3_mining01.ogg",
	"keeper4": "res://content/music/keeper4/keeper4_mining01.ogg",
}
# The station's speaker: The Engineer, the first keeper's mining theme, in D
# like the title themes, so it sits with the tanks' themes.
const PA_SONG := "res://content/music/ENGINEER The Engineer.ogg"
# The speaker's sound, and the same song heard from outside the satellite.
const PA_FX: Dictionary = {"hp": 700.0, "lp": 3200.0, "chorus": 0.3, "wet": 0.3}
const HULL_FX: Dictionary = {"hp": 20.0, "lp": 420.0, "chorus": 0.0, "wet": 0.75}

static var _bus_n: int = 0

var _v: Dictionary = {}              # id -> {"p", "bus", "go": {key: [goal, per second]}, "then"}
var vlog: Array = []                 # vanilla tracks started (playtests)


# Plays the game's track `path` as `id`. opts: db, pitch, from (s), fade (s
# in), loop, hp, lp (Hz), chorus (0..1 wet), wet (reverb 0..1), room (0..1),
# damp (0..1), then (a track to loop once this one ends: an intro's loop).
func vplay(id: String, path: String, opts: Dictionary = {}) -> void:
	vstop(id, 0.0)
	var src = load(path) if ResourceLoader.exists(path) else null
	if src == null:
		ModLoaderLog.warning("Quota music: no %s" % path, "flantor-StoryMode")
		return
	var st: AudioStream = src.duplicate()
	if st is AudioStreamOggVorbis:
		st.loop = bool(opts.get("loop", true))
	var bus: String = _make_bus(opts)
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.bus = bus
	var db: float = float(opts.get("db", 0.0))
	var fade: float = float(opts.get("fade", 0.0))
	p.volume_db = -50.0 if fade > 0.0 else db
	p.pitch_scale = float(opts.get("pitch", 1.0))
	p.stream_paused = _paused
	add_child(p)
	p.play(float(opts.get("from", 0.0)))
	_v[id] = {"p": p, "bus": bus, "go": {}, "then": "", "next": str(opts.get("then", ""))}
	if fade > 0.0:
		vset(id, "db", db, fade)
	vlog.append(id)
	log_.append("v:" + id)


func vhas(id: String) -> bool:
	return _v.has(id) and is_instance_valid(_v[id]["p"])


# Eases `key` (db, pitch, lp, hp, wet, chorus) to `v` over `secs`.
func vset(id: String, key: String, v: float, secs: float = 0.0) -> void:
	if not vhas(id):
		return
	var now: float = _vget(id, key)
	if secs <= 0.0:
		_vput(id, key, v)
		_v[id]["go"].erase(key)
		return
	if key in ["lp", "hp"]:
		# frequencies ease on a log scale, so a sweep sounds even
		_v[id]["go"][key] = [v, absf(log(maxf(v, 1.0)) - log(maxf(now, 1.0))) / secs]
	else:
		_v[id]["go"][key] = [v, absf(v - now) / secs]


func vstop(id: String, fade: float = 1.5) -> void:
	if not _v.has(id):
		return
	if fade <= 0.0 or not vhas(id):
		_free(id)
		return
	vset(id, "db", -60.0, fade)
	_v[id]["then"] = "stop"


# The tape running down: slower and lower until it stops.
func vtape(id: String, secs: float = 1.4) -> void:
	if not vhas(id):
		return
	vset(id, "pitch", 0.04, secs)
	vset(id, "lp", 400.0, secs)
	vset(id, "db", -30.0, secs * 1.1)
	_v[id]["then"] = "stop_at_floor"
	log_.append("tape:" + id)


func vpos(id: String) -> float:
	return _v[id]["p"].get_playback_position() if vhas(id) else -1.0


func _make_bus(o: Dictionary) -> String:
	_bus_n += 1
	var name_: String = "StoryQuota%d" % _bus_n
	var i: int = AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, name_)
	AudioServer.set_bus_send(i, "Music")
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = float(o.get("hp", 20.0))
	AudioServer.add_bus_effect(i, hp, FX_HP)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = float(o.get("lp", 20000.0))
	lp.resonance = 0.6
	AudioServer.add_bus_effect(i, lp, FX_LP)
	var ch := AudioEffectChorus.new()
	ch.wet = float(o.get("chorus", 0.0))
	ch.dry = 1.0
	AudioServer.add_bus_effect(i, ch, FX_CHORUS)
	var rv := AudioEffectReverb.new()
	rv.room_size = float(o.get("room", 0.8))
	rv.damping = float(o.get("damp", 0.5))
	rv.wet = float(o.get("wet", 0.0))
	rv.dry = 1.0
	rv.spread = 1.0
	AudioServer.add_bus_effect(i, rv, FX_REVERB)
	return name_


func _bus_i(id: String) -> int:
	return AudioServer.get_bus_index(_v[id]["bus"])


func _vget(id: String, key: String) -> float:
	var p: AudioStreamPlayer = _v[id]["p"]
	var b: int = _bus_i(id)
	match key:
		"db":
			return p.volume_db
		"pitch":
			return p.pitch_scale
		"lp":
			return AudioServer.get_bus_effect(b, FX_LP).cutoff_hz
		"hp":
			return AudioServer.get_bus_effect(b, FX_HP).cutoff_hz
		"wet":
			return AudioServer.get_bus_effect(b, FX_REVERB).wet
		"chorus":
			return AudioServer.get_bus_effect(b, FX_CHORUS).wet
	return 0.0


func _vput(id: String, key: String, v: float) -> void:
	var p: AudioStreamPlayer = _v[id]["p"]
	var b: int = _bus_i(id)
	match key:
		"db":
			p.volume_db = v
		"pitch":
			p.pitch_scale = maxf(0.01, v)
		"lp":
			AudioServer.get_bus_effect(b, FX_LP).cutoff_hz = v
		"hp":
			AudioServer.get_bus_effect(b, FX_HP).cutoff_hz = v
		"wet":
			AudioServer.get_bus_effect(b, FX_REVERB).wet = v
		"chorus":
			AudioServer.get_bus_effect(b, FX_CHORUS).wet = v


func _free(id: String) -> void:
	var e: Dictionary = _v[id]
	_v.erase(id)
	if is_instance_valid(e["p"]):
		e["p"].stop()
		e["p"].queue_free()
	var b: int = AudioServer.get_bus_index(e["bus"])
	if b > 0:
		AudioServer.remove_bus(b)


func _process(delta: float) -> void:
	super(delta)
	if _paused:
		return
	for id: String in _v.keys():
		if not vhas(id):
			_free(id)
			continue
		var e: Dictionary = _v[id]
		if e["next"] != "" and not e["p"].playing:
			var nx = load(e["next"]) if ResourceLoader.exists(e["next"]) else null
			e["next"] = ""
			if nx != null:
				var ls: AudioStream = nx.duplicate()
				if ls is AudioStreamOggVorbis:
					ls.loop = true
				e["p"].stream = ls
				e["p"].play()
				log_.append("v:" + id + ":loop")
		for key: String in e["go"].keys():
			var g: Array = e["go"][key]
			var now: float = _vget(id, key)
			if key in ["lp", "hp"]:
				var lg: float = log(maxf(g[0], 1.0))
				var nl: float = move_toward(log(maxf(now, 1.0)), lg, g[1] * delta)
				_vput(id, key, exp(nl))
				if is_equal_approx(nl, lg):
					e["go"].erase(key)
			else:
				var nv: float = move_toward(now, g[0], g[1] * delta)
				_vput(id, key, nv)
				if is_equal_approx(nv, g[0]):
					e["go"].erase(key)
		if e["then"] == "stop" and not e["go"].has("db"):
			_free(id)
		elif e["then"] == "stop_at_floor" and not e["go"].has("pitch"):
			_free(id)


func _exit_tree() -> void:
	for id: String in _v.keys():
		_free(id)
