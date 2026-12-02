extends RefCounted

# #405: samples the music for the rise's scenarios (t405_rise_music,
# t405_lair): the boss music node's cues and layers (dB, null when a player
# is stopped), its stinger, the rise's state and closeness, and vanilla's
# music player (the mining music, the ending's music).

const RisingLava = preload("res://mods-unpacked/flantor-StoryMode/endgame/rising_lava.gd")
static var _RisingLava = RisingLava  # calls go through this: lazy_preload makes const-preload calls slow

var samples: Array = []
var on: bool = true


static func music():
	var boss = Level.mode.get_node_or_null("StoryBoss") if Level.mode != null else null
	return boss.music if boss != null else null


func sample(h, label: String = "") -> Dictionary:
	var d: Dictionary = {"t": snappedf(h.now(), 0.01)}
	if label != "":
		d["label"] = label
	var m = music()
	if m == null:
		return d
	d["mode"] = m.mode
	d["rise_phase"] = m.rise_phase
	if m.rise_end != "":
		d["rise_end"] = m.rise_end
	var layers: Dictionary = {}
	for cue: String in m.cues:
		var arr: Array = []
		for p: AudioStreamPlayer in m.cues[cue]:
			arr.append(snappedf(p.volume_db, 0.1) if p.playing else null)
		layers[cue] = arr
	d["layers"] = layers
	d["shot"] = snappedf(m.shot.volume_db, 0.1) if m.shot != null and m.shot.playing else null
	d["closeness"] = snappedf(m.rise_closeness(), 0.001)
	d["rise"] = _RisingLava.state()
	d["boss"] = str(Data.ofOr("team1.story.boss", ""))
	var mp = Audio.get_node_or_null("Music")  # vanilla's own music player node, not an AudioStreamPlayer
	if mp != null:
		d["vanilla"] = {"playing": mp.playing, "db": snappedf(mp.volume_db, 0.1), "stream": mp.stream.resource_path.get_file() if mp.stream != null else ""}
	d["mining_music"] = Audio.isMusicPlaying()
	d["ending"] = Level.mode != null and Level.mode.has_method("is_ending") and Level.mode.is_ending()
	d["loudest"] = loudest(m)
	return d


# The loudest of the boss music's players now (dB as played), -80 for none.
static func loudest(m) -> float:
	var out: float = -80.0
	var all: Array = []
	for cue: String in m.cues:
		all.append_array(m.cues[cue])
	all.append(m.shot)
	all.append(m.intro)
	for p in all:
		if p != null and p.playing:
			out = maxf(out, p.volume_db)
	return snappedf(out, 0.1)


# Samples every `every` seconds until `on` goes false (not awaited).
func run(h, every: float = 0.25) -> void:
	while on:
		samples.append(sample(h))
		await h.wait(every)


func between(t0: float, t1: float) -> Array:
	return samples.filter(func(s): return float(s["t"]) >= t0 and float(s["t"]) <= t1)


func first(pred: Callable) -> Dictionary:
	for s in samples:
		if pred.call(s):
			return s
	return {}


static func layer(s: Dictionary, cue: String, i: int):
	var l: Dictionary = s.get("layers", {})
	return l[cue][i] if l.has(cue) and l[cue].size() > i else null
