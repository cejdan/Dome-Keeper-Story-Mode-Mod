extends Node2D

# The tentacle maze (#370, End game 2.0 map #363): after Velle's body dies, the
# way out of the lava ocean is a maze of the horror's arms. Values in
# data/maze.gd, the layout in map/maze_gen.gd.
#
# The sequence (the host leads; boss/boss_director.gd starts it when Velle
# falls, with the chase held):
#   beat     the story beat (data/maze.gd BEAT_ID, the user's words) plays.
#   reveal   play freezes (the cutscene's way, endgame/last_chain.gd) and every
#            local camera pulls up over the ocean. The lava goes back down: the
#            rising lava's held line (#369) drains down the shafts, then the
#            ocean sinks to a pool over the chamber's entries. The two great
#            tentacles slump; the maze's tentacles burst out of the floor and
#            the walls, bottom first, with a roar. The cameras come back.
#   up       play resumes; the chase sets off (its head start) and hunts the
#            keepers up through the maze (boss/chase.gd). The maze stays for
#            the rest of the run (only in the lava ocean).
# The lava never rises again.
#
# The tentacles are map/tentacle_rig.gd rigs on the tile layer: floors to
# stand on, walls to wall-jump and slide on, bodies to claw and hook. They
# wave at about wake 1-2 on one clock (the host streams it). The ocean's two
# great tentacles (map/ocean_tentacles.gd) are the maze's tallest stalks.
#
# Saves: Data KEY ("" | beat | rise | up). A run loaded with the maze up
# builds it at once (the drained ocean comes back with the lava's own save,
# the flood line's "drained" with its state); one saved in the beat or the
# reveal plays them again (the director holds the chase meanwhile). A late
# joiner reads the key, then the host's clock.
#
# Every peer works the layout out itself from the map facts and the seed, in
# the background from the map's start (it takes about a second).
#
# API:
#   Maze.find()                 the node (under the map, every peer)
#   Maze.state() -> String      "" | beat | rise | up (Data)
#   Maze.is_up() -> bool
#   Maze.wanted() -> bool       the boss sequence should run it (a scenario's
#                               boot `maze: false` keeps the old straight chase)
#   node.begin(on_up)           host: the beat, the reveal, then on_up.call()
#   node.layout                 map/maze_gen.gd's result
#   node.rigs, node.tents       the maze's rigs and their layout entries
#   node.step                   idle | beat | reveal | up
#   node.maze_up(live)          signal

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const MazeData = preload("res://mods-unpacked/flantor-StoryMode/data/maze.gd")
const MazeGen = preload("res://mods-unpacked/flantor-StoryMode/map/maze_gen.gd")
static var _MazeGen = MazeGen  # calls go through this: lazy_preload makes const-preload calls slow
const Rig = preload("res://mods-unpacked/flantor-StoryMode/map/tentacle_rig.gd")
const OceanTentacles = preload("res://mods-unpacked/flantor-StoryMode/map/ocean_tentacles.gd")
static var _OceanTentacles = OceanTentacles  # calls go through this: lazy_preload makes const-preload calls slow
const RisingLava = preload("res://mods-unpacked/flantor-StoryMode/endgame/rising_lava.gd")
static var _RisingLava = RisingLava  # calls go through this: lazy_preload makes const-preload calls slow
const StoryBeats = preload("res://mods-unpacked/flantor-StoryMode/beats/story_beats.gd")
static var _StoryBeats = StoryBeats  # calls go through this: lazy_preload makes const-preload calls slow
const BeatData = preload("res://mods-unpacked/flantor-StoryMode/data/beats.gd")
static var _BeatData = BeatData  # calls go through this: lazy_preload makes const-preload calls slow
const StoryNet = preload("res://mods-unpacked/flantor-StoryMode/net/story_net.gd")
static var _StoryNet = StoryNet  # calls go through this: lazy_preload makes const-preload calls slow
const Sfx = preload("res://mods-unpacked/flantor-StoryMode/boss/sfx.gd")
static var _Sfx = Sfx  # calls go through this: lazy_preload makes const-preload calls slow

const NAME := "StoryMaze"
const KEY := "team1.story.maze"     # "" | beat | rise | up
const T := 24.0
const NEAR_EVERY := 0.25

signal maze_up(live: bool)
signal step_changed(step: String)

static var enabled: bool = true     # older playtests switch it off
static var events: Array = []       # playtests: {"what", ...}

var layout: Dictionary = {}
var rigs: Array = []                # the maze's own rigs (giants not included)
var tents: Array = []               # the layout entry of each rig
var step: String = "idle"
var rt: float = 0.0                 # seconds into the reveal
var proc_us: int = 0
var skipped: bool = false
var clock: float = 0.0              # the maze's wave clock
var pool_y: float = INF             # the pool's surface, global y

var _map = null
var _lava = null
var _ocean_t = null
var _task: int = -1
var _result: Dictionary = {}
var _origin := Vector2.ZERO         # global centre of cell (0, 0)
var _bounds: Array = []             # per rig: Rect2 it can reach (global)
var _near_acc: float = 0.0
var _on_up: Array = []
var _frozen: bool = false
var _input = null
var _cams: Dictionary = {}
var _shot_c := Vector2.ZERO
var _flood_from: float = INF
var _ocean_from: float = INF
var _ocean_done: bool = false
var _flood_gone_at: float = -1.0
var _grown: Dictionary = {}         # rig index -> true once it burst out
var _giant_ext: Dictionary = {}     # giant rig index -> its maze extend
var _roared: bool = false
var _skip_held: float = 0.0
var _particles: Array = []          # [pos, vel, life, max, colour, size]
var _net_t: float = 0.0
var _net_clock: float = -1.0
var _net_age: float = 0.0
var _reach: Dictionary = {}
var _rng := RandomNumberGenerator.new()


static func find():
	if Level.map == null or not is_instance_valid(Level.map):
		return null
	return Level.map.get_node_or_null(NAME)


static func state() -> String:
	return str(Data.ofOr(KEY, ""))


static func is_up() -> bool:
	var n = find()
	return n != null and n.step == "up"


static func wanted() -> bool:
	if not enabled or find() == null:
		return false
	return _Story.scenario_boot().get("maze", true) != false


# --- setup ------------------------------------------------------------------------

func setup(map) -> bool:
	if not _Story.is_story():
		return false
	var td = map.tileData
	var ocean: Dictionary = td.get_meta("story_ocean", {})
	var ch = td.get_meta("story_boss_chamber", null)
	if ocean.is_empty() or not (ch is Rect2i):
		return false
	_map = map
	_lava = map.get_node_or_null("StoryLavaField")
	name = NAME
	z_index = 7                  # with the ocean's tentacles: over the lava, under the keepers
	process_priority = 100       # after the cameras' own _process
	process_physics_priority = -20   # before the rigs pose
	_rng.seed = hash([Level.levelSeed, "maze-fx"])
	events.clear()
	var giants: Array = td.get_meta("story_tentacles", [])
	var seed: int = int(Level.levelSeed)
	_task = WorkerThreadPool.add_task(func(): _result = _MazeGen.layout(ocean, ch, giants, seed), false, "story maze layout")
	_origin = map.getTilePos(Vector2.ZERO)
	pool_y = map.getTilePos(Vector2(0, int(ocean["bottom"]) - MazeData.POOL_ROWS + 1)).y - T * 0.5
	return true


# The layout, waiting for the background work if it is still going.
func _ensure_layout() -> bool:
	if layout.is_empty():
		if _task >= 0:
			var us0: int = Time.get_ticks_usec()
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			layout = _result
			ModLoaderLog.info("Maze: layout %s (waited %.0f ms): %d tentacles, route %s, %s dead ends, try %s" % ["found" if layout.get("ok", false) else "NOT FOUND", (Time.get_ticks_usec() - us0) / 1000.0,
				layout.get("tentacles", []).size(), str(layout.get("route_len", "-")), str(layout.get("dead_ends", "-")), str(layout.get("try", "-"))], _Story.LOG)
			if not layout.get("ok", false):
				ModLoaderLog.info("Maze: layout failures " + str(layout.get("fails", {})), _Story.LOG)
			for c: Vector2i in layout.get("reach", []):
				_reach[c] = true
	return layout.get("ok", false)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _w(v: Vector2) -> Vector2:
	return _origin + v * T


# --- the host's sequence ---------------------------------------------------------------

# Host: Velle fell. The beat, then the reveal; `on_up` once the maze stands.
func begin(on_up: Callable) -> void:
	if Network.is_client():
		return
	if step == "up":
		on_up.call_deferred()
		return
	_on_up.append(on_up)
	if step != "idle":
		return
	if not _ensure_layout():
		# No maze here (no layout fits): the chase runs as it always did.
		events.append({"what": "no_layout"})
		_finish_up(false)
		return
	_go("beat")
	_set_key("beat")
	var sb = _StoryBeats.instance()
	if sb != null and not _StoryBeats.has_played(MazeData.BEAT_ID) and not _BeatData.by_id(MazeData.BEAT_ID).is_empty():
		events.append({"what": "beat_open"})
		await sb.play_now(MazeData.BEAT_ID)
		events.append({"what": "beat_closed"})
	else:
		events.append({"what": "beat_skipped", "played": _StoryBeats.has_played(MazeData.BEAT_ID)})
	if not is_inside_tree() or step != "beat":
		return
	_set_key("rise")
	_StoryNet.maze_step("rise")
	_start_reveal()


func _set_key(s: String) -> void:
	if not Network.is_client():
		Data.apply(KEY, s)


func _go(s: String) -> void:
	step = s
	events.append({"what": "step", "step": s, "t": snappedf(rt, 0.01)})
	ModLoaderLog.info("Maze: " + s, _Story.LOG)
	step_changed.emit(s)


# The host's word (online).
func host_step(s: String) -> void:
	events.append({"what": "host_step", "step": s, "at": step})
	match s:
		"rise":
			if step == "idle" or step == "beat":
				if _ensure_layout():
					_start_reveal()
		"up", "skip":
			if step == "reveal":
				skipped = s == "skip"
				_finish_reveal()
			elif step != "up":
				_restore_up()


# --- a load, a late join, the dev route ---------------------------------------------------

# The maze at once: built, the lava drained, play goes on.
func _restore_up() -> void:
	if not _ensure_layout():
		return
	_build(1.0)
	_drain_now()
	_go("up")
	_set_key("up")
	events.append({"what": "restored"})
	maze_up.emit(false)
	var cbs: Array = _on_up.duplicate()
	_on_up.clear()
	for cb: Callable in cbs:
		if cb.is_valid():
			cb.call()


# Dev and playtests (host): the maze up now, no beat, no reveal.
func dev_up() -> void:
	if step != "up":
		_restore_up()


func _drain_now() -> void:
	var rise = _RisingLava.find()
	if rise != null:
		rise.drained()
	elif _lava != null and _lava.flood_active():
		_lava.flood_clear()
	if _lava != null and not Network.is_client():
		_lava.ocean_settle(int(layout["pool_row"]))
	elif _lava != null:
		_lava.ocean_drain_to(float(layout["pool_row"]))
	_set_lava_y()


func _set_lava_y() -> void:
	for r in rigs:
		r.lava_y = pool_y
	var ot = _ocean()
	if ot != null:
		ot.lava_y = pool_y
		for r in ot.rigs:
			r.lava_y = pool_y


func _ocean():
	if _ocean_t == null or not is_instance_valid(_ocean_t):
		_ocean_t = _OceanTentacles.find()
	return _ocean_t


# --- building -------------------------------------------------------------------------

func _build(ext: float) -> void:
	if not rigs.is_empty():
		return
	var share: float = _MazeGen.share_now()
	for t: Dictionary in layout["tentacles"]:
		if t["kind"] == "giant":
			continue
		var r = Rig.new()
		r.name = "Maze%s%d" % [String(t["kind"]).capitalize(), rigs.size()]
		r.base = _w(t["root"])
		r.base_angle = float(t["angle"])
		var length: float = float(t["len"]) * T
		var seg: float = MazeData.RIB_SEG if t["kind"] == "rib" else MazeData.SEG
		r.count = maxi(3, int(round((length - MazeData.PAD_HEIGHT) / seg)))
		r.seg_len = (length - MazeData.PAD_HEIGHT) / float(r.count)
		r.width0 = float(t["w0"])
		r.width1 = float(t["w1"])
		r.pad_width = MazeData.PAD_WIDTH
		r.pad_height = MazeData.PAD_HEIGHT
		r.tip_level = 0.0
		r.sweep = float(t["sweep"])
		r.wave_k = MazeData.WAVE_K
		r.tempo = MazeData.TEMPO
		r.phase = float(t["phase"])
		r.lava_y = pool_y
		r.extend = ext
		r.target_share = share
		r.target_speed = 0.0     # the maze sets the clock
		r.snap_to_target()
		r.t = clock
		add_child(r)
		# A stalk out of the ocean's floor gets its foot and lava splash; a wall
		# grown out of a rib (#436) has neither.
		if t["kind"] != "rib" and t.get("on", "rock") == "rock":
			r.add_child(OceanTentacles._Splash.new())
		rigs.append(r)
		tents.append(t)
		var tip: Vector2 = r.base + Vector2.from_angle(r.base_angle) * length
		var reach: float = r.sweep + 30.0
		_bounds.append(Rect2(r.base, Vector2.ZERO).expand(tip).grow(reach))
	# The great tentacles: the maze's tallest stalks.
	var ot = _ocean()
	if ot != null:
		ot.maze_mode(MazeData.GIANT_SHARE, MazeData.GIANT_SPEED, ext >= 1.0)
		for t: Dictionary in layout["tentacles"]:
			if t["kind"] != "giant":
				continue
			var gi: int = int(t["giant"])
			if gi < 0 or gi >= ot.rigs.size():
				continue
			var e: float = clampf(float(t["base_row"] - t["tip_row"]) / maxf(1.0, float(t["full_rows"])), 0.1, 1.0)
			_giant_ext[gi] = e
			if ext >= 1.0:
				ot.rigs[gi].extend = e
				ot.rigs[gi].pose()
		ot.refresh_near()
	for r in rigs:
		r.pose()
	_refresh_near()
	events.append({"what": "built", "rigs": rigs.size(), "bodies": rigs.reduce(func(a, r): return a + r.count + 1, 0)})
	ModLoaderLog.info("Maze: %d tentacles built (%d bodies)" % [rigs.size(), rigs.reduce(func(a, r): return a + r.count + 1, 0)], _Story.LOG)
	queue_redraw()


# --- every frame ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if rigs.is_empty():
		return
	if not GameWorld.paused:
		if Network.is_client() and _net_clock >= 0.0:
			_net_age = minf(_net_age + delta, 1.0)
			var want: float = _net_clock + _net_age * _MazeGen.speed_now() * MazeData.TEMPO
			clock = want if absf(want - clock) > 0.6 else lerpf(clock, want, minf(1.0, delta * 4.0))
		else:
			clock += delta * _MazeGen.speed_now() * MazeData.TEMPO
	for r in rigs:
		r.t = clock


func _process(delta: float) -> void:
	if _map == null or not is_instance_valid(_map):
		return
	var us0: int = Time.get_ticks_usec()
	if step == "idle" or step == "beat":
		# A load or a late join with the maze up (or the host's word lost).
		if state() == "up" and _play_ready():
			_restore_up()
	elif step == "reveal":
		_tick_reveal(delta)
	if step == "up":
		_near_acc += delta
		if _near_acc >= NEAR_EVERY:
			_near_acc = 0.0
			_refresh_near()
		_net_host(delta)
	if not _particles.is_empty() or step == "reveal":
		_tick_particles(delta)
		queue_redraw()
	proc_us += Time.get_ticks_usec() - us0


func _play_ready() -> bool:
	var stage = Level.stage
	if stage == null or not ("keeperInputStarted" in stage) or not stage.keeperInputStarted:
		return false
	if SaveGame.currentLoadingSavegame or _Story.local_keeper() == null:
		return false
	return Network.is_offline_mode() or not Network.is_client() or _StoryNet.map_meta_ready(_map)


# A rig poses (moves its bodies) only while a keeper is near its reach or a
# view shows it; far ones hold still.
#
# A body collides only near a keeper this instance moves (each keeper moves on
# its own instance; a far one still waves and draws): COLLIDE_TILES round each.
const COLLIDE_TILES := 6.0


func _refresh_near() -> void:
	var keepers: Array = _Story.local_keepers()
	var views: Array = _Story.view_rects(T)
	var grow: float = MazeData.NEAR_TILES * T
	var rects: Array = []
	for k in keepers:
		if k != null and is_instance_valid(k):
			rects.append(Rect2(k.global_position, Vector2.ZERO).grow(COLLIDE_TILES * T))
	for i in rigs.size():
		var b: Rect2 = _bounds[i]
		var on: bool = false
		var g: Rect2 = b.grow(grow)
		for k in keepers:
			if k != null and is_instance_valid(k) and g.has_point(k.global_position):
				on = true
				break
		if not on:
			for v: Rect2 in views:
				if v.intersects(b):
					on = true
					break
		rigs[i].active = on
		rigs[i].collide_rects = rects
		rigs[i].collide_filter = true


# How many rigs pose now (playtests and the frame meter).
func active_count() -> int:
	return rigs.filter(func(r): return r.active).size()


func _net_host(delta: float) -> void:
	if Network.is_client() or Network.is_offline_mode() or Network.clients.is_empty():
		return
	_net_t -= delta
	if _net_t > 0.0:
		return
	_net_t = 1.0 / MazeData.NET_HZ
	_StoryNet.maze_clock(PackedFloat32Array([clock]))


# A client: the host's clock.
func net_clock(d: PackedFloat32Array) -> void:
	if d.is_empty():
		return
	_net_clock = d[0]
	_net_age = 0.0


# --- the reveal -----------------------------------------------------------------------------

func _start_reveal() -> void:
	if step == "reveal" or step == "up":
		return
	_build(0.0)
	rt = 0.0
	_roared = false
	_ocean_done = false
	_flood_gone_at = -1.0
	_grown.clear()
	_go("reveal")
	_freeze()
	_block_input()
	var f: Rect2i = layout["region"]
	var cells: Array = []
	for y in range(f.position.y - 1, f.end.y + 1):
		for x in range(f.position.x - 1, f.end.x + 1):
			cells.append(Vector2(x, y))
	_map.tileCoordsToReveal.append_array(cells)
	_map.floodRevealTiles()
	_shot_c = _w(Vector2(float(f.position.x + f.end.x - 1) * 0.5, float(f.position.y + f.end.y - 1) * 0.5 + 1.0))
	var ch = _map.tileData.get_meta("story_boss_chamber", null)
	if ch is Rect2i:
		_shot_c.x = _w(Vector2(float(ch.position.x) + float(ch.size.x - 1) * 0.5, 0.0)).x
	_cams.clear()
	for k in _Story.local_keepers():
		var cam = _cam_of(k)
		if cam != null:
			_cams[k.playerId] = {"cam": cam, "keeper": k, "from": cam.global_position, "z0": cam.zoom.x}
	_flood_from = _lava.fl_row if _lava != null and _lava.flood_active() else INF
	_ocean_from = _lava.ocean_level() if _lava != null else INF
	_Sfx.play("pull", -4.0, 0.6)
	_Sfx.play("eerie", -8.0, 0.8)
	InputSystem.shake(6.0, 0.6, 14.0)
	events.append({"what": "reveal", "flood_from": _flood_from if _flood_from != INF else null, "ocean_from": _ocean_from if _ocean_from != INF else null, "cameras": _cams.size()})


func _tick_reveal(delta: float) -> void:
	var mode = Level.mode
	if mode != null and mode.has_method("is_ending") and mode.is_ending():
		_finish_reveal()
		return
	var stage = Level.stage
	var menu: bool = stage != null and "pauseMenuOpen" in stage and stage.pauseMenuOpen
	if _frozen and not GameWorld.paused and not menu:
		_freeze()
	if menu:
		return
	rt += delta
	clock += delta * _MazeGen.speed_now() * MazeData.TEMPO
	# The lava goes back down: the flood line first, then the ocean.
	if _lava != null:
		if _lava.flood_active():
			var fl: float = _flood_from + maxf(0.0, rt - 0.3) * MazeData.FLOOD_DRAIN_ROWS_PER_S
			_lava.flood_lower(fl)
			if not _lava.flood_active():
				_flood_gone_at = rt
		elif _flood_gone_at < 0.0:
			_flood_gone_at = rt
		if not _ocean_done and _ocean_from != INF:
			var start: float = maxf(0.5, _flood_gone_at)
			var u: float = clampf((rt - start) / MazeData.OCEAN_DRAIN_S, 0.0, 1.0)
			if u > 0.0:
				var level: float = lerpf(_ocean_from, float(layout["pool_row"]), 1.0 - pow(1.0 - u, 2.0))
				_lava.ocean_drain_to(level)
				_set_lava_y_to(_w(Vector2(0, level - 0.5)).y)
			if u >= 1.0:
				_ocean_done = true
				if not Network.is_client():
					_lava.ocean_settle(int(layout["pool_row"]))
				_set_lava_y()
	# The great tentacles slump as the lava sinks.
	var ot = _ocean()
	if ot != null:
		var gu: float = _smoother(clampf((rt - 0.6) / (MazeData.GROW_AT_S + 0.8), 0.0, 1.0))
		for gi in _giant_ext:
			var r = ot.rigs[gi]
			r.extend = lerpf(1.0, float(_giant_ext[gi]), gu)
			r.t += delta * r.speed * r.tempo
			r.pose()
	# The maze bursts out, bottom first.
	for i in rigs.size():
		var r = rigs[i]
		var start: float = MazeData.GROW_AT_S + float(tents[i]["grow"]) * MazeData.GROW_SPREAD_S
		var u: float = clampf((rt - start) / MazeData.GROW_EACH_S, 0.0, 1.0)
		if u > 0.0 and not _grown.has(i):
			_grown[i] = true
			_burst(i)
		r.extend = 1.0 - pow(1.0 - u, 3.0)
		r.t = clock
		r.pose()
	if not _roared and rt >= MazeData.ROAR_AT_S:
		_roared = true
		_Sfx.play("roar", -2.0, 0.75)
		InputSystem.shake(16.0, 1.0, 16.0)
		events.append({"what": "roar", "t": snappedf(rt, 0.01)})
	_cameras()
	_tick_skip(delta)
	if rt >= MazeData.HOLD_END_S + MazeData.RETURN_S:
		if not Network.is_client() or Network.is_offline_mode():
			_StoryNet.maze_step("up")
		_finish_reveal()


func _set_lava_y_to(y: float) -> void:
	for r in rigs:
		r.lava_y = y
	var ot = _ocean()
	if ot != null:
		ot.lava_y = y
		for r in ot.rigs:
			r.lava_y = y


# A tentacle bursts out of its wall or the floor: dust (and lava, out of the
# pool), a thump.
func _burst(i: int) -> void:
	var r = rigs[i]
	var t: Dictionary = tents[i]
	var dir := Vector2.from_angle(r.base_angle)
	var in_lava: bool = r.base.y > pool_y
	var at: Vector2 = r.base
	if in_lava:
		at = Vector2(r.base.x, pool_y)
	for n in 10:
		var col: Color = Color(1.0, 0.55, 0.15) if in_lava and n % 2 == 0 else Color(0.32, 0.25, 0.36)
		var v: Vector2 = (dir.rotated(_rng.randf_range(-0.9, 0.9)) * _rng.randf_range(40.0, 140.0)) + Vector2(0, -30.0)
		_particles.append([to_local(at) + dir * 6.0, v, 0.0, _rng.randf_range(0.5, 1.0), col, _rng.randf_range(1.5, 3.5)])
	if i % 2 == 0:
		_Sfx.play("grow", -10.0 + _rng.randf_range(-2.0, 2.0), _rng.randf_range(0.8, 1.15))
	InputSystem.shake(3.0 + (2.0 if t["kind"] != "rib" else 0.0), 0.25, 18.0)


func _tick_particles(delta: float) -> void:
	for p in _particles:
		p[2] += delta
		p[1].y += 220.0 * delta
		p[0] += p[1] * delta
	_particles = _particles.filter(func(p): return p[2] < p[3])


func _tick_skip(delta: float) -> void:
	var can: bool = (Network.is_offline_mode() or not Network.is_client()) and rt >= MazeData.SKIP_AFTER_S and rt < MazeData.HOLD_END_S
	var held: bool = can and _input != null and is_instance_valid(_input) and _input.holding
	_skip_held = clampf(_skip_held + (delta if held else -delta * 2.0), 0.0, MazeData.SKIP_HOLD_S)
	if held and _skip_held >= MazeData.SKIP_HOLD_S:
		skipped = true
		events.append({"what": "skip", "t": snappedf(rt, 0.01)})
		_StoryNet.maze_step("skip")
		_finish_reveal()


func _finish_reveal() -> void:
	if step != "reveal":
		return
	for r in rigs:
		r.extend = 1.0
		r.t = clock
		r.pose()
	var ot = _ocean()
	if ot != null:
		for gi in _giant_ext:
			ot.rigs[gi].extend = float(_giant_ext[gi])
			ot.rigs[gi].pose()
	_drain_now()
	_cameras_rest()
	_unblock_input()
	if _frozen:
		_unfreeze()
	_nudge_keepers()
	if not _roared:
		_roared = true
		_Sfx.play("roar", -4.0, 0.75)
	_finish_up(true)


func _finish_up(live: bool) -> void:
	_go("up")
	_set_key("up")
	maze_up.emit(live)
	var cbs: Array = _on_up.duplicate()
	_on_up.clear()
	for cb: Callable in cbs:
		if cb.is_valid():
			cb.call()


# A keeper the maze grew round (inside a body, or shut in a pocket with no
# way out) is put in the nearest open cell that has one. Each peer its own.
func _nudge_keepers() -> void:
	if _reach.is_empty():
		return
	var f: Rect2i = layout["region"]
	var space := get_world_2d().direct_space_state
	for k in _Story.local_keepers():
		var c: Vector2i = Vector2i(_map.getTileCoord(k.global_position))
		if not f.has_point(c):
			continue
		var q := PhysicsPointQueryParameters2D.new()
		q.position = k.global_position
		q.collision_mask = 1
		var inside: bool = false
		for hit in space.intersect_point(q, 8):
			var o = hit.get("collider")
			if o != null and o.has_meta(Rig.GRIP_META):
				inside = true
		if not inside and _reach.has(c):
			continue
		var best = null
		for rad in range(0, 14):
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					if maxi(absi(dx), absi(dy)) != rad:
						continue
					var n := c + Vector2i(dx, dy)
					if _reach.has(n) and (best == null or Vector2(n - c).length() < Vector2(best - c).length()):
						best = n
			if best != null:
				break
		if best != null:
			k.teleport(_map.getTilePos(Vector2(best)))
			events.append({"what": "nudged", "pid": k.playerId, "from": c, "to": best, "inside": inside})
			ModLoaderLog.info("Maze: %s was shut in at %s; put at %s" % [k.playerId, str(c), str(best)], _Story.LOG)


# --- freezing play and the cameras (as endgame/last_chain.gd) ------------------------------

func _freeze() -> void:
	_frozen = true
	if GameWorld.paused:
		return
	GameWorld.pause(true)
	var stage = Level.stage
	if stage != null and stage.has_node("Tween"):
		stage.get_node("Tween").stop_all()
	get_tree().call_group("monster", "pause")
	for n in get_tree().get_nodes_in_group("pauseL"):
		if n.name == "PauseLabel" and n.has_method("moveOut"):
			n.moveOut()


func _unfreeze() -> void:
	_frozen = false
	GameWorld.unpause()
	var stage = Level.stage
	if stage != null and stage.has_method("checkForGroupPause"):
		if stage.has_node("Tween"):
			stage.get_node("Tween").resume_all()
		get_tree().call_group("monster", "unpause")
		if not Network.is_offline_mode() and multiplayer.is_server():
			stage.checkForGroupPause()


func _local_keeper():
	return _Story.local_keeper()


func _block_input() -> void:
	var k = _local_keeper()
	if k == null or Level.stage == null:
		return
	_input = load(_Story.MOD_DIR + "endgame/cutscene_input.gd").new()
	_input.deviceId = k.deviceId
	_input.globalInput = true
	_input.cutscene = self
	_input.integrate(Level.stage)


func _unblock_input() -> void:
	if _input != null and is_instance_valid(_input) and not _input.desintegrating:
		_input.desintegrate()
	_input = null


func _cam_of(k):
	if Level.viewports == null or not is_instance_valid(Level.viewports) or k == null:
		return null
	var cam = Level.viewports.getPlayerCam(k.playerId)
	if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		return null
	return cam


func _shot_zoom(cam) -> float:
	var vs: Vector2 = cam.get_viewport_rect().size
	return clampf(vs.y / (MazeData.SHOT_H_ROWS * T), 0.5, MazeData.SHOT_MAX_ZOOM)


func _rest_of(c: Dictionary) -> Vector2:
	var cam = c["cam"]
	var k = c["keeper"]
	if not is_instance_valid(cam) or not is_instance_valid(k):
		return c["from"]
	if k.isInsideDome and "cameraRestPositionInDome" in cam:
		return cam.get_parent().to_global(cam.cameraRestPositionInDome) if cam.get_parent() is Node2D else cam.cameraRestPositionInDome
	return k.global_position + (cam.targetOffset if "targetOffset" in cam else Vector2.ZERO)


func _rest_zoom(c: Dictionary) -> float:
	var cam = c["cam"]
	return float(cam.zoomStagePx) if "zoomStagePx" in cam else float(c["z0"])


static func _smoother(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


func _cameras() -> void:
	for pid in _cams:
		var c: Dictionary = _cams[pid]
		var cam = c["cam"]
		if not is_instance_valid(cam):
			continue
		var zs: float = _shot_zoom(cam)
		var at: Vector2 = _shot_c
		var z: float = zs
		if rt < MazeData.PULL_S:
			var s: float = _smoother(rt / MazeData.PULL_S)
			at = c["from"].lerp(_shot_c, s)
			z = exp(lerpf(log(float(c["z0"])), log(zs), s))
		elif rt > MazeData.HOLD_END_S:
			var s: float = _smoother((rt - MazeData.HOLD_END_S) / MazeData.RETURN_S)
			at = _shot_c.lerp(_rest_of(c), s)
			z = exp(lerpf(log(zs), log(_rest_zoom(c)), s))
		else:
			# A slow drift up the maze while it grows.
			var s: float = _smoother((rt - MazeData.PULL_S) / (MazeData.HOLD_END_S - MazeData.PULL_S))
			at = _shot_c + Vector2(0, lerpf(40.0, -40.0, s))
		cam.global_position = at
		cam.zoom = Vector2(z, z)


func _cameras_rest() -> void:
	for pid in _cams:
		var c: Dictionary = _cams[pid]
		var cam = c["cam"]
		if not is_instance_valid(cam):
			continue
		cam.global_position = _rest_of(c)
		cam.zoom = Vector2.ONE * _rest_zoom(c)
	_cams.clear()


# --- the look ---------------------------------------------------------------------------------

const ROOT_DARK := Color(0.07, 0.03, 0.10)
const ROOT_RIM := Color(0.52, 0.30, 0.72)


func _draw() -> void:
	# Where each rib leaves its wall: a torn, dark socket with a violet rim
	# (not one grown out of a wall stalk, #436).
	for i in rigs.size():
		var r = rigs[i]
		if tents[i]["kind"] != "rib" or r.extend <= 0.02 or tents[i].get("anchor", "wall") != "wall":
			continue
		var p: Vector2 = to_local(r.base) + Vector2.from_angle(r.base_angle) * 4.0
		var hw: float = r.width0 * 0.5 + 4.0
		draw_circle(p, hw + 2.0, ROOT_RIM)
		draw_circle(p, hw, ROOT_DARK)
	for p in _particles:
		var a: float = 1.0 - float(p[2]) / float(p[3])
		var col: Color = p[4]
		col.a = a
		draw_rect(Rect2(p[0] - Vector2.ONE * float(p[5]) * 0.5, Vector2.ONE * float(p[5])), col)
	if step == "reveal":
		_draw_skip_ring()


func _draw_skip_ring() -> void:
	if _skip_held <= 0.0:
		return
	var k = _local_keeper()
	if k == null:
		return
	var c: Vector2 = to_local(k.global_position) + Vector2(0, -26)
	draw_arc(c, 9.0, -PI / 2.0, -PI / 2.0 + TAU * _skip_held / MazeData.SKIP_HOLD_S, 24, Color(1, 1, 1, 0.85), 2.0)
