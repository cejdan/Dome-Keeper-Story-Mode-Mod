extends Node

# Music for the boss sequence: the mod's own score (#172), written by
# art/music/score.py into music/boss_<cue>_<layer>.ogg. Each cue is a loop in
# layers that start together and stay in step; the director turns layers up
# and down with the fight:
#
#   fight    1 the pulse alone in phase 1; 2 war drums and brass join in
#            phase 2; 3 Velle's theme, choir and crashes on top in phase 3.
#   chase    1 the run; 2 what is behind you, louder the closer the
#            tentacles are.
#   breath   no cue: silence before the finale's bells (hush()).
#   finale   "Toll": music/boss_finale_intro.ogg once (bells while the ground
#            cracks), then both loop layers at full, starting exactly at the
#            intro's end so the drop lands. boss/finale.gd times the cracking
#            to intro_time(). The intro pauses with the game (the console's
#            menu, the shop), so its clock and the cracking stay together.
#   rise     the rising lava (#405, End game 2.0): 1 the climb; 2 the swell,
#            louder the closer the lava's surface is below the most threatened
#            local keeper (RisingLava.closeness); 3 the last seconds, in from
#            the breakthrough at the surface through the boarding window
#            (#406). Played from the rise's own state, on every peer: it
#            starts with the last chain's beat, at the cutscene's start
#            (rise_early(), #424: loud, and on through the cutscene while the
#            state is "armed"), or when the rise does if it hasn't (faded in on
#            a load or a late join). Its endings:
#              the lair    the lava stops: the swell goes, the climb plays on
#                          (a little down) until the fight's music takes over,
#                          crossfading (the rise fades slower, so they overlap
#                          instead of leaving a hole); RISE_LAIR_HOLD_S of play
#                          with no fight and it fades on its own.
#              boarded     a stinger (music/boss_rise_out.ogg: a hit and an
#                          open fifth on D) over the loop going out fast.
#              too late    (a suit death, or nobody boarded in the window) the
#                          lost stinger (boss_rise_lost.ogg: a tam-tam, a braam
#                          and the motif tolled low) over the loop going out.
#            After a stinger nothing plays and the mining music stays away
#            until the run is won or lost (GameWorld.won / lost), when the
#            ending's own music (Audio.startEnding / startGameOver) comes.
#
# The mining music is held off while any of this plays, and everything fades
# when the sequence ends (the endings bring their own music). The OGGs are
# read from their bytes, like the mod's PNGs, so they need no import step.

const Boss = preload("res://mods-unpacked/flantor-StoryMode/data/boss.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const RisingLava = preload("res://mods-unpacked/flantor-StoryMode/endgame/rising_lava.gd")
static var _RisingLava = RisingLava  # calls go through this: lazy_preload makes const-preload calls slow
const DIR := "res://mods-unpacked/flantor-StoryMode/music/"
const CUES := {"fight": 3, "chase": 2, "finale": 2, "rise": 3}
const SILENT := -60.0
const FADE_DB_PER_S := 30.0
# Layer volumes (dB) per state.
const FIGHT := [[2.0, SILENT, SILENT], [0.0, 0.0, SILENT], [0.0, 0.0, 0.0]]
const CHASE_FAR := -16.0
const FINALE := [0.0, 0.0]
# The rise (#405): the swell layer with the lava far below (0 dB once it is at
# the screen's edge), the climb once the lava stopped for the lair, how long it
# waits there for the fight, and how fast it goes when another cue takes over
# (the lair) or an ending's stinger comes.
const RISE_FAR := -18.0
const RISE_LAIR_DB := -3.0
const RISE_LAIR_HOLD_S := 30.0
const RISE_HANDOFF_DB_PER_S := 18.0
const RISE_HANDOFF_IN_DB := -24.0      # ... and the cue taking over comes in from here, not from silence
const RISE_END_DB_PER_S := 40.0
const RISE_BREACH_IN_DB := -12.0      # the last-seconds layer jumps to this at the breakthrough, then fades up
const RISE_LIVE := ["rising", "breach", "window"]
# All boss music sits this far above the layer volumes. The files are mastered
# to the game's own music loudness, but the boss fights are busier with sound
# than a wave, so the music is lifted to carry over them (playtest 2026-11-15).
# The Music bus is ~10 dB down and the master bus has a limiter: no clipping.
const GAIN_DB := 3.0

static var _streams: Dictionary = {}   # path -> AudioStreamOggVorbis

var cues: Dictionary = {}    # cue -> [AudioStreamPlayer, ...]
var goals: Dictionary = {}   # cue -> [dB, ...]
var mode: String = ""        # "", fight, chase, breath, finale
var intro: AudioStreamPlayer = null   # the finale's bell intro
var _intro_pending: bool = false      # the intro plays; the loop has not started yet
var _paused_at: float = 0.0           # where the intro was paused with the game
var _hold_t: float = 0.0
var _rates: Dictionary = {}           # cue -> dB a second it fades down at (default FADE_DB_PER_S)
var _lift: Dictionary = {}            # cue -> dB its rising layers start from (a hand-off from the rise)
# The rise (#405).
var rise_phase: String = ""           # "" | on | lair | end | done
var rise_end: String = ""             # the stinger played: "out" | "lost"
var shot: AudioStreamPlayer = null    # the rise's ending stinger
var _rise_node = null
var _lair_t: float = 0.0


func _ready() -> void:
	name = "BossMusic"


static func intro_length() -> float:
	return Boss.FINALE_BEAT * Boss.FINALE_INTRO_BEATS


static func stream(cue: String, layer: int, loop: bool = true) -> AudioStream:
	return _load(DIR + ("boss_%s_%d.ogg" % [cue, layer] if layer > 0 else "boss_%s_intro.ogg" % cue), loop)


# A one-shot of `cue` (the rise's stingers: boss_rise_out.ogg, boss_rise_lost.ogg).
static func shot_stream(cue: String, part: String) -> AudioStream:
	return _load(DIR + "boss_%s_%s.ogg" % [cue, part], false)


static func _load(path: String, loop: bool) -> AudioStream:
	if not _streams.has(path):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		var s: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_buffer(bytes) if not bytes.is_empty() else null
		if s == null:
			push_error("StoryMode: missing or bad music file " + path)
		else:
			s.loop = loop
			s.resource_name = path.get_file()
		_streams[path] = s
	return _streams[path]


# Starts every layer of `cue` together, silent; the goals bring them in.
func _start(cue: String) -> void:
	if mode == cue:
		return
	if CUES.has(mode):
		goals[mode] = _silence(mode)
		# The rise hands over to the boss (the lair): it goes slower than the
		# new cue comes in, so the two overlap instead of leaving a hole.
		if mode == "rise":
			_rates["rise"] = RISE_HANDOFF_DB_PER_S
			_lift[cue] = RISE_HANDOFF_IN_DB
	_rates.erase(cue)
	mode = cue
	_ensure(cue)
	_play_cue(cue, 0.0)
	goals[cue] = _silence(cue)


func _ensure(cue: String) -> void:
	if not cues.has(cue):
		var list: Array = []
		for i in CUES[cue]:
			var p := AudioStreamPlayer.new()
			p.bus = &"Music"
			p.volume_db = SILENT
			p.stream = stream(cue, i + 1)
			add_child(p)
			list.append(p)
		cues[cue] = list


# Plays every layer of `cue` from `from` seconds, silent, or straight at its
# goal volume when `loud` (the finale's drop must land, not fade in).
func _play_cue(cue: String, from: float, loud: bool = false) -> void:
	var g: Array = goals.get(cue, _silence(cue))
	for i in cues[cue].size():
		var p: AudioStreamPlayer = cues[cue][i]
		if p.stream != null:
			p.volume_db = _out_db(float(g[i])) if loud else SILENT
			p.play(maxf(0.0, from))


# A layer volume as played: lifted by GAIN_DB unless it is silent.
static func _out_db(layer_db: float) -> float:
	return layer_db if layer_db <= SILENT else layer_db + GAIN_DB


func _silence(cue: String) -> Array:
	var out: Array = []
	for i in CUES[cue]:
		out.append(SILENT)
	return out


# The chamber fight; `phase` 0..2.
func fight(phase: int) -> void:
	_start("fight")
	goals["fight"] = FIGHT[clampi(phase, 0, 2)].duplicate()


# The chase; `closeness` 0 (far behind) .. 1 (on the keeper).
func chase(closeness: float) -> void:
	_start("chase")
	goals["chase"] = [0.0, lerpf(CHASE_FAR, 0.0, clampf(closeness, 0.0, 1.0))]


# Silence: whatever plays fades out, and the mining music stays away.
func hush() -> void:
	if mode == "breath":
		return
	if CUES.has(mode):
		goals[mode] = _silence(mode)
	mode = "breath"


func finale() -> void:
	if mode == "finale":
		return
	if CUES.has(mode):
		goals[mode] = _silence(mode)
	mode = "finale"
	_ensure("finale")
	goals["finale"] = FINALE.duplicate()
	var s = stream("finale", 0, false)
	if s == null:
		_play_cue("finale", 0.0)
		return
	if intro == null:
		intro = AudioStreamPlayer.new()
		intro.bus = &"Music"
		add_child(intro)
	intro.stream = s
	intro.volume_db = GAIN_DB
	intro.play()
	_intro_pending = true


# Seconds into the finale's bell intro, from the audio clock, or -1 when no
# intro is playing (no file, or the loop has taken over).
func intro_time() -> float:
	if not _intro_pending or intro == null:
		return -1.0
	if intro.stream_paused:
		return _paused_at
	if not intro.playing:
		return -1.0
	return intro.get_playback_position() + AudioServer.get_time_since_last_mix()


func stop() -> void:
	if CUES.has(mode):
		goals[mode] = _silence(mode)
	mode = ""
	_intro_pending = false


# What is audible now, for playtests: file names, volumes and play positions.
func playing() -> Array:
	var out: Array = []
	if shot != null and shot.playing and shot.volume_db > -40.0:
		out.append({"file": shot.stream.resource_name, "db": snappedf(shot.volume_db, 0.1), "pitch": 1.0, "pos": snappedf(shot.get_playback_position(), 0.01)})
	if intro != null and intro.playing and intro.volume_db > -40.0:
		out.append({"file": intro.stream.resource_name, "db": snappedf(intro.volume_db, 0.1), "pitch": 1.0, "pos": snappedf(intro.get_playback_position(), 0.01)})
	for cue: String in cues:
		for p: AudioStreamPlayer in cues[cue]:
			if p.playing and p.volume_db > -40.0 and p.stream != null:
				out.append({"file": p.stream.resource_name, "db": snappedf(p.volume_db, 0.1), "pitch": p.pitch_scale, "pos": snappedf(p.get_playback_position(), 0.01)})
	return out


func _process(delta: float) -> void:
	_rise_tick(delta)
	# The finale's drop: the loop starts where the intro's bars end, from the
	# overshoot, so it lands on the beat; the intro's bells ring on over it.
	if _intro_pending and intro != null and intro.stream_paused != GameWorld.paused:
		if GameWorld.paused:
			_paused_at = intro.get_playback_position()
		intro.stream_paused = GameWorld.paused
	if _intro_pending and not (intro != null and intro.stream_paused):
		var at: float = intro_time()
		if at < 0.0 or at >= intro_length():
			_intro_pending = false
			_play_cue("finale", at - intro_length() if at >= 0.0 else 0.0, true)
	if intro != null and intro.playing and mode != "finale":
		intro.volume_db = move_toward(intro.volume_db, SILENT, FADE_DB_PER_S * delta)
		if intro.volume_db <= SILENT + 0.5:
			intro.stop()
	# The rise's stinger rings out; once the ending's own music comes, it goes.
	if shot != null and shot.playing and mode != "rise_end":
		shot.volume_db = move_toward(shot.volume_db, SILENT, FADE_DB_PER_S * delta)
		if shot.volume_db <= SILENT + 0.5:
			shot.stop()
	for cue: String in cues:
		var g: Array = goals.get(cue, _silence(cue))
		var all_out: bool = true
		var lift: float = float(_lift.get(cue, SILENT))
		_lift.erase(cue)
		for i in cues[cue].size():
			var p: AudioStreamPlayer = cues[cue][i]
			if not p.playing:
				continue
			var to: float = _out_db(g[i])
			# Taking over from the rise: the layers that come in skip the
			# inaudible start of the fade (the rise is still there under them).
			if to > lift and p.volume_db < lift:
				p.volume_db = lift
			var rate: float = FADE_DB_PER_S if to >= p.volume_db else float(_rates.get(cue, FADE_DB_PER_S))
			p.volume_db = move_toward(p.volume_db, to, rate * delta)
			all_out = all_out and g[i] <= SILENT and p.volume_db <= SILENT + 0.5
		# A cue that has faded right out stops.
		if all_out:
			for p: AudioStreamPlayer in cues[cue]:
				p.stop()
	if mode == "":
		return
	# The mining music steps aside.
	_hold_t -= delta
	if _hold_t <= 0.0:
		_hold_t = 0.5
		if Audio.isMusicPlaying():
			Audio.stopMusic(0.0, 1.5)


# --- the rise (#405) ---------------------------------------------------------------

# Every frame, every peer: follows the rising lava's state (replicated: Data
# and StoryNet.flood_state) and this instance's own keepers' closeness.
func _rise_tick(delta: float) -> void:
	var rise = _RisingLava.find()
	if rise == null:
		return
	if not rise.started.is_connected(_on_rise_started):
		rise.started.connect(_on_rise_started)
	var st: String = _RisingLava.state()
	match rise_phase:
		"", "done":
			if st in RISE_LIVE and mode == "" and _rise_can_start():
				_rise_begin(false)
		"on", "lair":
			# An ending first: the boss director's stop() (a keeper boarding)
			# may already have taken the cue down.
			if _run_ending():
				_rise_finish(_run_lost())
				return
			if mode != "rise":
				# The fight's music took over (the lair), or something stopped it.
				rise_phase = "done"
				return
			if rise_phase == "on" and not (st in RISE_LIVE or st in ["surfaced", "armed", ""]):
				rise_phase = "lair"
				_lair_t = 0.0
			if rise_phase == "lair":
				if not GameWorld.paused:
					_lair_t += delta
				goals["rise"] = [RISE_LAIR_DB, SILENT, SILENT]
				if _lair_t >= RISE_LAIR_HOLD_S or st == "drained" or st == "":
					stop()
					rise_phase = "done"
				return
			# At the surface (the breach, the window): everything at full, the
			# last seconds in with the breakthrough (fast: its roar covers it).
			if st in ["breach", "window", "surfaced"]:
				goals["rise"] = [0.0, 0.0, 0.0]
				var last: AudioStreamPlayer = cues["rise"][2]
				if last.playing and last.volume_db < RISE_BREACH_IN_DB:
					last.volume_db = RISE_BREACH_IN_DB
				return
			# A pause (a beat, the menu) holds the swell where it was: the lava's
			# warning reads 0 while play is halted.
			if GameWorld.paused:
				return
			goals["rise"] = [0.0, lerpf(RISE_FAR, 0.0, rise_closeness()), SILENT]
		"end":
			# The ending's own music comes with the end of the run: let it play.
			if GameWorld.won or GameWorld.lost:
				if mode == "rise_end":
					mode = ""
				rise_phase = "done"


# The rise started live (the end of the last-chain cutscene, on every peer): in
# at once, with its roar.
func _on_rise_started(live: bool) -> void:
	if live and rise_phase in ["", "done"] and mode == "" and _rise_can_start():
		_rise_begin(true)


# Every peer (endgame/last_chain.gd, the last chain's beat, #424): the rise's
# music comes in now, loud, ahead of the rise itself; it plays on through the
# cutscene (the state is "armed") into the rise.
func rise_early() -> void:
	if rise_phase in ["", "done"] and mode == "" and not (_run_ending() or GameWorld.won or GameWorld.lost):
		_rise_begin(true)


func _rise_can_start() -> bool:
	if _run_ending() or GameWorld.won or GameWorld.lost:
		return false
	if str(Data.ofOr(Story.BOSS_STATE, "")) != "":
		return false
	var stage = Level.stage
	return stage != null and is_instance_valid(stage) and "keeperInputStarted" in stage and stage.keeperInputStarted


func _rise_begin(loud: bool) -> void:
	rise_phase = "on"
	rise_end = ""
	_start("rise")
	goals["rise"] = [0.0, RISE_FAR, SILENT]
	if loud:
		for i in cues["rise"].size():
			cues["rise"][i].volume_db = _out_db(goals["rise"][i])
	ModLoaderLog.info("Music: the rise (%s)" % ("live" if loud else "resumed"), Story.LOG)


# The run ends while the rise plays: the loop goes out fast under a stinger,
# and nothing else plays (the mining music stays away) until the ending's own
# music.
func _rise_finish(lost: bool) -> void:
	rise_phase = "end"
	rise_end = "lost" if lost else "out"
	if CUES.has(mode):
		goals[mode] = _silence(mode)
	goals["rise"] = _silence("rise")
	_rates["rise"] = RISE_END_DB_PER_S
	mode = "rise_end"
	var s = shot_stream("rise", rise_end)
	if s != null:
		if shot == null:
			shot = AudioStreamPlayer.new()
			shot.bus = &"Music"
			add_child(shot)
		shot.stream = s
		shot.volume_db = GAIN_DB
		shot.play()
	ModLoaderLog.info("Music: the rise ends (%s)" % rise_end, Story.LOG)


# The closest the lava is to any of this instance's keepers (splitscreen: the
# most threatened one), 0..1.
func rise_closeness() -> float:
	var rise = _RisingLava.find()
	if rise == null:
		return 0.0
	var c: float = 0.0
	for k in _Story.local_keepers():
		if k != null and is_instance_valid(k):
			c = maxf(c, float(rise.closeness.get(k.playerId, 0.0)))
	return c


func _run_ending() -> bool:
	return Level.mode != null and Level.mode.has_method("is_ending") and Level.mode.is_ending()


func _run_lost() -> bool:
	return GameWorld.lost or (Level.mode != null and bool(Level.mode.get("_lost")))
