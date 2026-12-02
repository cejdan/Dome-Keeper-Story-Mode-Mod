extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t406_breach.gd"

# #405: the rise's music, to the surface and aboard. Huge map, seed 12345, the
# chains broken quietly, shaft C dug from the dome down, the keeper in the
# dome; the mining music is playing. The rise starts 70 rows down (live): the
# rise cue at once and loud, the mining music taken down; the lava far below:
# the swell layer low. The lava jumps to 12 rows down: the swell comes up. It
# reaches the surface: the breach (the last-seconds layer in), the narrator's
# beat, the window; the keeper boards by real input: the "out" stinger over
# the loop going out, nothing else (no mining music) through the lift-off and
# the doom ending, then at the won run vanilla's ending music. The music is
# sampled every 0.25 s (t405_music_log.gd) and logged ("music samples").
# t405_lair is the other way out: into the lair, the fight's music takes over.

const MusicLog = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t405_music_log.gd")
const BossMusic = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_music.gd")


func boot() -> Dictionary:
	return {"seed": 12345, "free": true}


func run(h) -> void:
	if not await setup(h):
		return
	var k = h.keeper()
	await dig_clean(h, Vector2i(0, 0), Vector2i(1, 40))
	await go_home(h, k)
	unmute_breach_beat()
	var log = MusicLog.new()
	var m = MusicLog.music()
	if not h.check("the boss music node is there", m != null):
		return
	log.run(h)
	h.check("before the rise: no rise music", m.mode == "" and m.rise_phase == "", log.sample(h))
	# The mining music is on: the rise must take it down.
	Audio.startMusic(0)
	await h.wait(1.0)
	var s0: Dictionary = log.sample(h, "mining music on")
	h.check("the mining music plays before the rise", s0["mining_music"], s0)
	rise.dev_start(70.0)
	await h.frames(2)
	var s1: Dictionary = log.sample(h, "rise started")
	h.note("music at the rise's start", s1)
	h.check("the rise starts (live): the rise cue at once, the climb loud", m.mode == "rise" and m.rise_phase == "on" and float(MusicLog.layer(s1, "rise", 0)) >= BossMusic.GAIN_DB - 0.5, s1)
	await h.wait(3.0)
	var s2: Dictionary = log.sample(h, "far")
	h.note("music with the lava far below", s2)
	h.check("the mining music is held off", not s2["mining_music"], s2)
	var far_db: float = float(MusicLog.layer(s2, "rise", 1))
	h.check("the lava far below: the swell layer is low, the last-seconds layer silent", far_db <= BossMusic.RISE_FAR + BossMusic.GAIN_DB + 3.0 and float(MusicLog.layer(s2, "rise", 2)) <= BossMusic.SILENT + 1.0, s2)
	rise.dev_set_row(12.0)
	await h.wait(2.5)
	var s3: Dictionary = log.sample(h, "near")
	h.note("music with the lava close below", s3)
	h.check("the lava closer: the swell layer comes up", float(s3["closeness"]) > float(s2["closeness"]) + 0.4 and float(MusicLog.layer(s3, "rise", 1)) > far_db + 8.0, [s2, s3])
	# The surface.
	var got: bool = await h.until(func(): return _SurfaceBreach.find() != null and _SurfaceBreach.phase_now() == "break", 25.0)
	if not h.check("the lava reaches the surface: the breach", got, _RisingLava.state()):
		return
	await h.wait(1.2)
	var s4: Dictionary = log.sample(h, "breach")
	h.note("music at the breakthrough", s4)
	h.check("the breach: the swell full, the last-seconds layer comes in", float(MusicLog.layer(s4, "rise", 2)) > -20.0 and float(MusicLog.layer(s4, "rise", 1)) >= BossMusic.GAIN_DB - 1.0 and m.mode == "rise", s4)
	var id: String = await h.read_beat("time_to_go", 6.0)
	h.check("the narrator's beat plays", id == BR.BEAT_ID, id)
	await h.until(func(): return _SurfaceBreach.phase_now() == "window", 3.0)
	await h.wait(1.0)
	var s5: Dictionary = log.sample(h, "window")
	h.note("music in the window", s5)
	h.check("in the window all three layers play at full", m.mode == "rise" and [0, 1, 2].all(func(i): return float(MusicLog.layer(s5, "rise", i)) >= BossMusic.GAIN_DB - 1.0), s5)
	# Aboard.
	var ship = _Ship.find()
	var br = _SurfaceBreach.find()
	var sig: Array = []
	br.window_closed.connect(func(w): sig.append(["window_closed", w]))
	await _board_in_window(h, k, ship, br, sig)
	await h.wait(3.0)
	log.on = false
	var end: Dictionary = log.sample(h, "end screen")
	h.note("music at the end screen", end)
	# What the samples say.
	var s_end: Dictionary = log.first(func(s): return s.get("ending", false))
	var tb: float = float(s_end.get("t", -1.0))
	var s_out: Dictionary = log.first(func(s): return s.get("rise_end", "") == "out")
	h.check("boarding: the \"out\" stinger plays, at once", not s_out.is_empty() and float(s_out["t"]) - tb <= 0.5 and s_out["shot"] != null and float(s_out["shot"]) >= BossMusic.GAIN_DB - 1.0, [tb, s_out])
	var gone: Dictionary = log.first(func(s): return tb >= 0.0 and float(s["t"]) > tb and s.get("layers", {}).has("rise") and s["layers"]["rise"].all(func(v): return v == null))
	h.check("the rise's loop is gone soon after (under 2.5 s)", not gone.is_empty() and float(gone["t"]) - tb < 2.5, [tb, gone])
	var t_won: Dictionary = log.first(func(s): return float(s["t"]) > tb and s.get("mode", "") == "")
	var held: Array = log.samples.filter(func(s): return float(s["t"]) > float(s1["t"]) + 2.0 and (t_won.is_empty() or float(s["t"]) < float(t_won["t"])) and s["mining_music"])
	h.check("the mining music stays away from the rise through the lift-off and the doom ending", held.is_empty() and not t_won.is_empty(), held.slice(0, 3))
	var v: Dictionary = end.get("vanilla", {})
	var ending_file: String = Audio.get("m_ending_" + Audio.get_music_keeperId()).resource_path.get_file()
	h.check("the won run: vanilla's ending music plays (%s), the boss music is done" % ending_file, v.get("playing", false) and str(v.get("stream", "")) == ending_file and float(v.get("db", -60.0)) > -10.0 and m.mode == "" and m.rise_phase == "done" and MusicLog.loudest(m) <= -40.0, end)
	h.note("music samples", log.samples)
