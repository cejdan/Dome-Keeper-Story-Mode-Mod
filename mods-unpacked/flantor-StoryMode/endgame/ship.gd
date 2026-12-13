extends Node2D

# The ship (#368, End game 2.0 map #363): a Halcyon Minerals pickup vessel.
# Values in data/ship.gd, its art in endgame/ship_art.gd; the coil is the
# horror's own skin (map/tentacle_skin.gd, #371).
#
#   In the ocean (before the last chain): far back, in the deep-cave backdrop
#   (#391, endgame/cave_backdrop.gd), small (ShipData.FAR_SCALE) and hazy,
#   behind the lava and the play area, between the backdrop's back and front
#   layers: a giant tentacle rises out of the far lava sea over the chamber's
#   middle and is coiled twice round the ship, holding it up with its tip
#   curled over the bridge. It holds still there (#400: nothing in the
#   background moves outside the cutscenes; its coil's skin is pinned on
#   COIL_CLOCK, its sway clock stopped). Nothing collides with it, and
#   nothing of it is in the foreground. The ship is baked once into a texture
#   at that size (ShipArt.draw_far; endgame/ship_ocean.gdshader hazes it and
#   sinks it into the far sea); the coil round it is live tentacle skin at the
#   same size, in runs behind and in front of the hull. Hidden until the
#   player has seen the ocean round it; drawn only while a view shows it.
#
#   At the last chain the cutscene takes it over (take_over()) and, once its
#   cameras are on it, has the far coil pull it under (pull_under(), #415):
#   all far back, at far size: the ship shudders, the coil tugs it down, then
#   hauls it under the far sea's horizon, lava splashing where it goes in
#   (PULL_*). Nothing of it comes into the foreground.
#
#   At the last chain (EndGame.when_free): the last-chain cutscene (#367,
#   endgame/last_chain.gd) takes the ship over and sets it down by the dome.
#   Without it (no cutscene node), a placeholder: the coil pulls the ship under
#   far back, the ground beside the dome cracks and the ship is pushed up out
#   of it, legs out. After a load or a late join it is simply at the dome.
#
#   At the dome: it stands on the ground on the dome's left (the station is on
#   every dome's right), nose to the dome, no collision, behind the monsters.
#   A boarding tube runs from its nose door to a hatch in the dome's glass.
#   A keeper in the dome at the hatch gets its focus (vanilla's highlight) and
#   a prompt, and boards by holding the use key (vanilla's hold). Boarding:
#     before the horror's body is dead ("" or "fight"): the escape, the doom
#       ending (Storymode.board_ship -> EndingDirector.play_doom);
#     its body dead, the chase and the final dome battle on ("chase",
#       "finale"): locked. The tube folds away, the hatch is red, and trying
#       it buzzes and the keeper says the locked line;
#     the final dome battle won ("won"): the way home, the saved ending. Since
#       #435 nobody has to board: once the monsters' thanks are over the
#       hatch opens and every keeper is taken aboard on its own
#       (Storymode.ship_home, lift_off(ALL_ABOARD)); a keeper who reaches the
#       hatch first boards the same way, the whole team with it.
#   Boarding plays a lift-off before the ending: the keeper goes through the
#   tube (all aboard: the keepers in the dome walk to the hatch one after
#   another, the rest fade where they are), the nose shuts, the engines light
#   and the ship climbs out of sight, with every nearby camera leaning after it.
#
# Online: every peer builds its own from the map facts and the end-game state
# (Data), so the ship's place and phase agree everywhere. Boarding is the
# host's: a client's keeper that holds the use key asks it
# (StoryNet.ship_board); the host checks the phase, stops play for everyone
# and sends the lift-off (Storymode._net_ship_lift), then plays the ending.
# The escape waits for the whole team (#479): a keeper who boards before the
# rest is held aboard (hold_aboard, on every peer) and the ship lifts off once
# every player's keeper is in (a player who leaves isn't waited for). The way
# home takes every keeper at once, whoever reached the hatch.
#
# The API for #367 (the last-chain cutscene sets the ship down by the dome):
#   Ship.find()                        the node (under the map, every peer)
#   Ship.is_landed() -> bool           it stands at the dome (boardable or locked)
#   Ship.dome_spot() -> Vector2        where it stands at the dome (global; its
#                                      centre, ship space origin), once the dome is up
#   ship.take_over()                   from your own EndGame.when_free(live) callback,
#                                      in the same frame: the placeholder move does
#                                      not run; the ship stays in the far coil
#   ship.far_at() -> Vector2           the far ship's centre (global), for the cameras
#   ship.pull_under()                  the far coil pulls it under (PULL_S, then the
#                                      splash's last SPLASH_S); is_pulled() once gone
#   ship.carrier                       a Node2D you move (global_position, rotation)
#                                      during the cutscene; ship.set_legs(0..1),
#                                      ship.set_visor(0..1), ship.set_scorched(bool)
#   ship.release_ocean(animated)       the far coil pulls it under (or it just goes)
#   ship.clip_to_ground(on)            hides what of the carrier is under the
#                                      ground beside the dome (#367's break-out)
#   ship.ground_y() -> float           the ground's height there (global)
#   ship.set_lights(on)                its windows and running lights
#   ship.land_now(live)                ends it where the cutscene set it down:
#                                      clean, lit, standing at the dome
#   ship.place_at_dome(animated)       ends it: the ship stands at the dome
#                                      (animated: the placeholder rise from the
#                                      ground; false: at once). Any peer, local.
#   ship.landed(live)                  signal, when it stands at the dome
#   ship.lifted_off(player_id)         signal, after the lift-off
#
# The lava at the surface (#406, #403, endgame/surface_breach.gd drives these,
# every peer):
#   ship.shudder = 0..1                it trembles on its legs (the window's end)
#   ship.prepare_wreck()               bakes the burnt hull ahead of the wreck
#   ship.wreck(line_y)                 the lava takes it: the ground under it gives
#                                      way at global y `line_y`, it tilts, burns,
#                                      breaks in two and sinks (data/surface_breach.gd
#                                      WRECK_*); mode "wreck", then "wrecked"
#   ship.wreck_t                       seconds into the wreck (-1: none)
#   ship.hull_point(rng) -> Vector2    a global point on what is left of the hull
#                                      over the lava (INF: none), for flames
#   ship.wreck_blast()                 signal, the explosion that breaks it
#   ship.wrecked()                     signal, it is gone under the lava

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const EndGame = preload("res://mods-unpacked/flantor-StoryMode/endgame/end_game.gd")
static var _EndGame = EndGame  # calls go through this: lazy_preload makes const-preload calls slow
const ShipData = preload("res://mods-unpacked/flantor-StoryMode/data/ship.gd")
const ShipArt = preload("res://mods-unpacked/flantor-StoryMode/endgame/ship_art.gd")
static var _ShipArt = ShipArt  # calls go through this: lazy_preload makes const-preload calls slow
const Sfx = preload("res://mods-unpacked/flantor-StoryMode/boss/sfx.gd")
static var _Sfx = Sfx  # calls go through this: lazy_preload makes const-preload calls slow
const StoryNet = preload("res://mods-unpacked/flantor-StoryMode/net/story_net.gd")
static var _StoryNet = StoryNet  # calls go through this: lazy_preload makes const-preload calls slow
const TentSkin = preload("res://mods-unpacked/flantor-StoryMode/map/tentacle_skin.gd")
static var _TentSkin = TentSkin  # calls go through this: lazy_preload makes const-preload calls slow
const Endings = preload("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
const BD = preload("res://mods-unpacked/flantor-StoryMode/data/cave_backdrop.gd")
const Breach = preload("res://mods-unpacked/flantor-StoryMode/data/surface_breach.gd")

const NAME := "StoryShip"
const ALL_ABOARD := "*"            # lift_off(pid): every keeper is taken aboard (#435)
const T := 24.0
const SHADER := "res://mods-unpacked/flantor-StoryMode/endgame/ship_ocean.gdshader"
const AWAKE_KEY := "team1.story.awake"   # beats/awakening.gd AWAKE
const SEEN_EVERY := 0.5
const VIEW_EVERY := 0.2
# The coil's path is sampled about every this many px (ship space).
const COIL_STEP := 8.0
# Its skin: the climbable tentacles' (map/tentacle_skin.gd), pushed back a
# little into the lava's haze, and its swells longer and slower: it's bigger.
const COIL_DEPTH := 0.55
const COIL_SWELL_LEN := 260.0
const COIL_SWELL_PX := 2.0
const COIL_CLOCK := 0.0           # far back the coil's skin is pinned at this time (#400)

signal landed(live: bool)
signal lifted_off(player_id: String)
signal _lift_done
signal wreck_blast()
signal wrecked()

# Every moment so far, for playtests: [{"what", ...}].
static var events: Array = []

# ocean: in the coil; sinking: the placeholder's pull under; carried: #367 has
# it; rising: the placeholder's rise beside the dome; dome: standing there;
# lifting: lift-off; gone: flown; wreck: the lava takes it (#403); wrecked:
# sunk.
var mode: String = "ocean"
var ocean: Node2D = null          # the coil and the ship it holds (sways)
var carrier: Node2D = null        # the ship anywhere but the ocean (#367 moves it)
var ocean_home: Vector2           # over the near lava, over the chamber's middle (this node's space)
var far_home: Vector2             # the held ship's centre at rest, far back in the backdrop (#391)
var spot: Vector2                # its centre standing at the dome (this node's space)
var hatch_at: Vector2             # the hatch in the dome's glass (this node's space)
var seen: bool = false
var on_view: bool = false
var tube_ext: float = 0.0         # 0 folded .. 1 out to the dome
var hold_share: float = 0.0       # the local keeper's hold, 0..1 (the prompt's ring)
var proc_us: int = 0              # time in _process so far (playtests' frame cost)

var _map = null
var _lava_y: float = 0.0
var _holder: Node2D = null        # inside `ocean`: ship space, tilted, bobbing
var _ocean_ship: Node2D = null    # where the held ship is, at its size (ship space inside)
var _far_sprite: Sprite2D = null    # the ship at FAR_SCALE (far back, #391)
var _runs: Array = []               # the coil's runs at full size (ship space)
var _horizon_y: float = 0.0         # the far sea's horizon (this node's space)
var _k: float = ShipData.FAR_SCALE  # the size it is drawn at
var _depth_k: float = -1.0          # the depth the looks were last set for
var _pull_t: float = -1.0           # seconds into the far pull under (#415; -1: not)
var _pulled: bool = false           # gone under (or put away): the far coil is hidden for good
var _splash = null                  # the far sea's splash where it goes under (_FarSplash)
var _baking: bool = false
var _body_tex: Dictionary = {}     # "clean" / "scorched" -> the ship's body, baked
var _body_baking: Dictionary = {}
var _coil: Array = []              # the coil's skins (map/tentacle_skin.gd), behind and in front
var _tip = null                    # its free tip's skin (live)
var _tip_s0: float = 0.0
var _tip_ghost: Vector2 = Vector2.ZERO
var _tip_ghost_w: float = 0.0
var _coil_lava_y: float = INF
var _probe: Array = []
var _seen_acc: float = 0.0
var _view_acc: float = 0.0
var _t: float = 0.0
var _mt: float = 0.0              # the coil's motion clock: runs only once it leaves the far back (#400)
var _skin_clock: float = -2.0     # the clock last sent to the coil's skins
var _mat: ShaderMaterial = null
var _taken: bool = false
var _want_land: int = 0           # 1: snap to the dome once it is up, 2: animated
var _check_acc: float = 0.0
var _dome = null
var _ground_y: float = 0.0
var _wall_x: float = 0.0
var _hull: Node2D = null          # the carrier's drawing
var _lights: Node2D = null
var _plume: Node2D = null
var _clip: Control = null
var _tube: Node2D = null
var _hatch: Node2D = null
var _usable: Area2D = null
var _prompt: Node2D = null
var _fx: Node2D = null
var _legs: float = 1.0
var _visor: float = 0.0
var _scorched: bool = false
var _lights_on: bool = true
var _engine: float = 0.0
var _rise_t: float = -1.0
var _rise_live: bool = false
var _lift_t: float = -1.0
var _boarder: String = ""
var _boarder_fade: Array = []     # [{"k", "from", "walk", "delay"}]
var _walk_s: float = ShipData.WALK_S
var _cams: Dictionary = {}        # playerId -> lean applied
var _holds: Dictionary = {}       # playerId -> {"p": seconds held, "last": msec}
var _asked: Dictionary = {}      # playerId -> when it last asked to board (#479: per keeper, splitscreen)
var aboard: Array = []           # #479: playerIds held aboard, waiting for the team (escape only)
var _aboard_fade: Array = []     # [{"k", "at", "t"}]
var _wait_cd: float = 0.0
var _locked_cd: Dictionary = {}   # playerId -> seconds until the locked line may repeat
var _flash: float = 0.0           # the hatch's red flash
var _nudge: float = 0.0           # the prompt's "hold it" nudge
var _dust: Array = []             # [pos, vel, life, max, r]
var _rng := RandomNumberGenerator.new()
var _last_phase: String = ""
var _focus_local: bool = false
var _line: Node2D = null
var shudder: float = 0.0          # 0..1: it trembles on its legs (#406's window)
var wreck_t: float = -1.0         # seconds into the wreck (#403)
var _wreck_line: float = 0.0      # the lava's top under it (this node's space)
var _pieces: Array = []           # [back, front] once its back breaks
var _blasted: bool = false


static func find():
	if Level.map == null or not is_instance_valid(Level.map):
		return null
	return Level.map.get_node_or_null(NAME)


static func is_landed() -> bool:
	var n = find()
	return n != null and n.mode == "dome"


# Where the ship stands at the dome (global), or Vector2.INF before the dome is up.
static func dome_spot() -> Vector2:
	var n = find()
	if n == null or not n._dome_geo():
		return Vector2.INF
	return n.to_global(n.spot)


# The run's end-game state says the ship is out of the ocean: the last chain is
# broken (or the horror woke by an older route).
static func should_be_landed() -> bool:
	return _EndGame.is_free() or bool(Data.ofOr(AWAKE_KEY, false)) or str(Data.ofOr(Story.BOSS_STATE, "")) != ""


# away (not at the dome), escape (boarding plays the doom ending), locked,
# home (boarding plays the saved ending), gone (an ending plays or it flew).
static func phase() -> String:
	var n = find()
	if n == null:
		return "away"
	if n.mode == "lifting" or n.mode == "gone" or n.mode == "wreck":
		return "gone"
	if n.mode != "dome":
		return "away"
	if Level.mode != null and Level.mode.has_method("is_ending") and Level.mode.is_ending():
		return "gone"
	match str(Data.ofOr(Story.BOSS_STATE, "")):
		"chase", "finale":
			return "locked"
		"won":
			return "home"
		"lost":
			return "gone"
	return "escape"


# What boarding plays now: "doom", "saved", or "" (it can't be boarded).
static func board_kind() -> String:
	match phase():
		"escape":
			return "doom"
		"home":
			return "saved"
	return ""


# --- setup ------------------------------------------------------------------------

func setup(map) -> bool:
	var td = map.tileData
	var om: Dictionary = td.get_meta("story_ocean", {})
	if om.is_empty() or not td.has_meta("story_boss_chamber"):
		return false
	_map = map
	name = NAME
	z_index = 7          # over the lava (6) and its glow; the anchors and the climbable tentacles (7) come after us in the tree
	_rng.seed = hash([Level.levelSeed, "ship"])
	var ch: Rect2i = td.get_meta("story_boss_chamber")
	var top: int = int(om["top"])
	_lava_y = map.getTilePos(Vector2(0, top)).y - T * 0.5
	var x_mid: float = map.getTilePos(Vector2(ch.position.x, top)).x - T * 0.5 + float(ch.size.x) * T * 0.5
	ocean_home = Vector2(x_mid, _lava_y - ShipData.OCEAN_LIFT_PX)
	var band_top: float = map.getTilePos(Vector2(0, int(om["ceiling"]))).y + T * 0.5
	far_home = Vector2(x_mid, band_top + ShipData.FAR_Y)
	_horizon_y = band_top - BD.ART_BT + BD.ART_HZ
	_build_ocean()
	_build_carrier()
	_build_dome_parts()
	# Seen once the ocean's air band round it is in sight.
	var cx: int = int(floor(x_mid / T))
	for y in range(int(om["ceiling"]) + 1, top + 3):
		for x in range(cx - 7, cx + 8):
			_probe.append(Vector2(x, y))
	if should_be_landed():
		_go_ashore(false)
	else:
		_EndGame.when_free(_on_free)
	ModLoaderLog.info("Ship: %s (ocean at %s)" % [mode if _want_land == 0 else "to the dome", str(ocean_home.round())], _Story.LOG)
	return true


func _build_ocean() -> void:
	ocean = Node2D.new()
	ocean.name = "Ocean"
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	_mat.set_shader_parameter("lava_y", 0.0)
	ocean.material = _mat
	ocean.visible = false
	add_child(ocean)
	_holder = Node2D.new()
	_holder.name = "Holder"
	_holder.use_parent_material = true
	_holder.rotation = ShipData.OCEAN_TILT
	ocean.add_child(_holder)
	# The coil: tentacle skin, its runs behind the hull first, then the ship,
	# then the runs in front of it and the free tip.
	var pieces: Array = _ShipArt.coil_pieces(COIL_STEP)
	var s0: float = 0.0
	var starts: Array = []
	for p in pieces:
		starts.append(s0)
		var pts: PackedVector2Array = p["pts"]
		for i in range(1, pts.size()):
			s0 += pts[i].distance_to(pts[i - 1])
	_tip_s0 = s0
	# Each run carries its neighbours' joints next to the shared one as ghosts,
	# so the runs meet without a seam.
	_runs = []
	for i in pieces.size():
		var pts := PackedVector2Array(pieces[i]["pts"])
		var ws := PackedFloat32Array(pieces[i]["widths"])
		var st: float = starts[i]
		var g := Vector2i.ZERO
		if i > 0:
			var pp: PackedVector2Array = pieces[i - 1]["pts"]
			var pw: PackedFloat32Array = pieces[i - 1]["widths"]
			st -= pp[pp.size() - 2].distance_to(pts[0])
			pts.insert(0, pp[pp.size() - 2])
			ws.insert(0, pw[pw.size() - 2])
			g.x = 1
		var nxt: Vector2 = pieces[i + 1]["pts"][1] if i + 1 < pieces.size() else ShipArt.TIP[1]
		var nw: float = float(pieces[i + 1]["widths"][1]) if i + 1 < pieces.size() else _ShipArt.width_at(float(ShipArt.TIP_SHARE[1]))
		pts.append(nxt)
		ws.append(nw)
		g.y = 1
		var hws := PackedFloat32Array()
		for w in ws:
			hws.append(float(w) * 0.5)
		_runs.append({"pts": pts, "hws": hws, "front": pieces[i]["front"], "s0": st, "ghosts": g})
	_tip_ghost = pieces.back()["pts"][pieces.back()["pts"].size() - 2]
	_tip_ghost_w = float(pieces.back()["widths"][pieces.back()["widths"].size() - 2]) * 0.5
	for i in _runs.size():
		if not _runs[i]["front"]:
			_holder.add_child(_coil_skin(i))
	# The ship it holds never changes shape: baked into a texture the first
	# time it is seen (_bake_ocean), its own small drawing (crisp at that size).
	_far_sprite = Sprite2D.new()
	_far_sprite.name = "BakedFar"
	_far_sprite.centered = false
	_far_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_far_sprite.use_parent_material = true
	_far_sprite.rotation = -ShipData.OCEAN_TILT
	_holder.add_child(_far_sprite)
	# Where the held ship is, scaled to its size (ship space inside).
	_ocean_ship = Node2D.new()
	_ocean_ship.name = "HeldShip"
	_ocean_ship.use_parent_material = true
	_holder.add_child(_ocean_ship)
	for i in _runs.size():
		if _runs[i]["front"]:
			_holder.add_child(_coil_skin(i))
	# The free tip, curling: its points move every frame.
	_tip = _coil_skin(-1)
	_holder.add_child(_tip)
	# Far back (#391): drawn between the backdrop's layers, behind the lava.
	ocean.z_as_relative = false
	ocean.z_index = BD.Z_SHIP
	_apply_k(ShipData.FAR_SCALE)
	# The far sea's splash where it goes under (#415): over the far ship, under
	# the backdrop's front layer.
	_splash = _FarSplash.new()
	_splash.name = "FarSplash"
	_splash.z_as_relative = false
	_splash.z_index = BD.Z_SHIP
	_splash.visible = false
	add_child(_splash)


# The coil drawn `k` of its size: its joints and widths scaled (its skin
# stays 1 px crisp at any size); the held ship's place scaled with it.
func _apply_k(k: float) -> void:
	_k = k
	var tr := Transform2D().scaled(Vector2(k, k))
	for sk in _coil:
		var i: int = int(sk.get_meta("run", -1))
		if i < 0:
			continue
		var r: Dictionary = _runs[i]
		var hws := PackedFloat32Array(r["hws"])
		for j in hws.size():
			hws[j] *= k
		sk.set_path(tr * PackedVector2Array(r["pts"]), hws, float(r["s0"]) * k, r["ghosts"])
		sk.set_param("swell_len", COIL_SWELL_LEN * k)
		sk.set_param("swell_px", COIL_SWELL_PX * maxf(k, 0.5))
	_tip.set_param("swell_len", COIL_SWELL_LEN * k)
	_ocean_ship.scale = Vector2(k, k)
	_curl_tip()


# The look by depth, 0 far back (hazed, sinking into the far sea at the
# horizon) .. 1 brought forward (the #368 look over the near lava).
func _apply_depth(f: float) -> void:
	_depth_k = f
	var ly: float = to_global(Vector2(0, lerpf(_horizon_y, _lava_y, f))).y
	var fade_from: float = lerpf(0.0, ShipData.FADE_FROM, f)
	var fade_to: float = lerpf(ShipData.FAR_FADE_PX, ShipData.FADE_TO, f)
	var soak: float = lerpf(ShipData.FAR_FADE_PX * 0.6, ShipData.SOAK_PX, f)
	_mat.set_shader_parameter("lava_y", ly)
	_mat.set_shader_parameter("soak_px", soak)
	_mat.set_shader_parameter("fade_from", fade_from)
	_mat.set_shader_parameter("fade_to", fade_to)
	_mat.set_shader_parameter("depth_tint", ShipData.FAR_TINT.lerp(ShipData.DEPTH_TINT, f))
	_mat.set_shader_parameter("depth_mix", lerpf(ShipData.FAR_MIX, ShipData.DEPTH_MIX, f))
	_coil_lava_y = ly
	for sk in _coil:
		sk.set_param("lava_y", ly)
		sk.set_param("soak_px", soak)
		sk.set_param("fade_from", fade_from)
		sk.set_param("fade_to", fade_to)
		sk.set_param("depth", lerpf(ShipData.FAR_SKIN_DEPTH, COIL_DEPTH, f))
		sk.set_param("depth_tint", ShipData.FAR_SKIN_TINT.lerp(ShipData.DEPTH_TINT, f))
		sk.set_param("tone", lerpf(ShipData.FAR_SKIN_TONE, 0.0, f))


# One run of the coil (its index in _runs; -1 the free tip). Its path is set
# by _apply_k / _curl_tip.
func _coil_skin(i: int):
	var sk = _TentSkin.new()
	sk.name = "Coil%d" % (i if i >= 0 else _runs.size())
	sk.set_meta("run", i)
	sk.set_cull(Rect2(-260, -160, 520, 600))
	sk.set_param("swell_len", COIL_SWELL_LEN)
	sk.set_param("swell_px", COIL_SWELL_PX)
	sk.set_param("swell_speed", 0.7)
	sk.set_param("seed", 4.2)
	sk.set_param("sucker_side", -1.0)
	sk.set_param("clock", COIL_CLOCK + _mt)
	_coil.append(sk)
	return sk


# The free tip's points now: it curls on the coil's motion clock (still far back).
func _curl_tip() -> void:
	var ctrl: Array = []
	for i in ShipArt.TIP.size():
		var p: Vector2 = ShipArt.TIP[i]
		var k: float = float(i) / float(ShipArt.TIP.size() - 1)
		p += Vector2(sin(_mt * 0.8 + float(i) * 0.9), cos(_mt * 0.6 + float(i) * 1.1)) * (k * k * 6.0)
		ctrl.append(p)
	var sp: Array = _ShipArt.spline(ctrl, 5.0)
	var pts: PackedVector2Array = sp[0]
	var ts: PackedFloat32Array = sp[1]
	var hws := PackedFloat32Array()
	for t in ts:
		var ci: int = clampi(int(floor(t)), 0, ShipArt.TIP_SHARE.size() - 1)
		var cj: int = mini(ci + 1, ShipArt.TIP_SHARE.size() - 1)
		hws.append(_ShipArt.width_at(lerpf(float(ShipArt.TIP_SHARE[ci]), float(ShipArt.TIP_SHARE[cj]), t - float(ci))) * 0.5)
	var c: Array = _TentSkin.capped(pts, hws)
	var tp: PackedVector2Array = c[0]
	var tw: PackedFloat32Array = c[1]
	var s0: float = _tip_s0 - _tip_ghost.distance_to(pts[0])
	tp.insert(0, _tip_ghost)
	tw.insert(0, _tip_ghost_w)
	for j in tw.size():
		tw[j] *= _k
	_tip.set_path(Transform2D().scaled(Vector2(_k, _k)) * tp, tw, s0 * _k, Vector2i(1, 0))


# Bakes the held ship (with the hot-rim marker the ocean's shader uses) into a
# texture at its far size (#391). The coil round it is live skin.
func _bake_ocean() -> void:
	if _baking or _far_sprite.texture != null:
		return
	_baking = true
	var k: float = ShipData.FAR_SCALE
	# Drawn already tilted (and the sprite turned back), so far back it shows
	# pixel for pixel, never resampled.
	var fbox := Rect2(ShipArt.BODY_RECT.position * k, ShipArt.BODY_RECT.size * k).grow(8.0)
	fbox = Rect2(fbox.position.floor(), fbox.size.ceil() + Vector2.ONE)
	var far := Node2D.new()
	far.draw.connect(func():
		far.draw_set_transform(Vector2.ZERO, ShipData.OCEAN_TILT, Vector2.ONE)
		_ShipArt.draw_far(far, k, true))
	var ftex: ImageTexture = await _bake(fbox, [far])
	_baking = false
	if ftex == null or not is_instance_valid(_far_sprite):
		return
	_far_sprite.texture = ftex
	_far_sprite.offset = fbox.position
	events.append({"what": "baked", "ship": true, "far": [ftex.get_width(), ftex.get_height()]})


# Draws `nodes` (ship space) into a texture of `box` once, off screen.
func _bake(box: Rect2, nodes: Array) -> ImageTexture:
	var vp := SubViewport.new()
	vp.name = "Bake"
	vp.size = Vector2i(int(box.size.x), int(box.size.y))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var root := Node2D.new()
	root.position = -box.position
	vp.add_child(root)
	for n in nodes:
		root.add_child(n)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return null
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func _body_texture(scorched: bool) -> void:
	var key: String = "scorched" if scorched else "clean"
	if _body_tex.has(key) or _body_baking.has(key):
		return
	_body_baking[key] = true
	var n := Node2D.new()
	n.draw.connect(func(): _ShipArt.draw_body(n, true, scorched))
	var tex: ImageTexture = await _bake(ShipArt.BODY_RECT, [n])
	_body_baking.erase(key)
	if tex != null:
		_body_tex[key] = tex
		if _hull != null and _hull.scorched == scorched:
			_hull.body_tex = tex
			_hull.queue_redraw()


func _build_carrier() -> void:
	# A clip that hides the ship's part under the ground while it rises out of
	# it (the placeholder); off otherwise, so #367 can carry it anywhere.
	_clip = Control.new()
	_clip.name = "Clip"
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents = false
	_clip.z_as_relative = false
	_clip.z_index = 0
	add_child(_clip)
	carrier = Node2D.new()
	carrier.name = "Carrier"
	carrier.visible = false
	_clip.add_child(carrier)
	_hull = _ShipBody.new()
	_hull.name = "Hull"
	_hull.modulate = ShipData.DOME_TINT
	carrier.add_child(_hull)
	_lights = _Lights.new()
	_lights.name = "Lights"
	_lights.ship = self
	carrier.add_child(_lights)
	_plume = _Plume.new()
	_plume.name = "Plume"
	_plume.ship = self
	carrier.add_child(_plume)
	carrier.move_child(_plume, 0)


func _build_dome_parts() -> void:
	_tube = _Tube.new()
	_tube.name = "Tube"
	_tube.modulate = ShipData.DOME_TINT
	_tube.ship = self
	_tube.z_as_relative = false
	_tube.z_index = 1
	_tube.visible = false
	add_child(_tube)
	_hatch = _Hatch.new()
	_hatch.name = "Hatch"
	_hatch.ship = self
	_hatch.z_as_relative = false
	_hatch.z_index = 61
	_hatch.visible = false
	add_child(_hatch)
	_usable = load("res://content/shared/Usable.tscn").instantiate()
	_usable.name = "Usable"
	_hatch.add_child(_usable)
	_usable.monitorable = false
	_prompt = _Prompt.new()
	_prompt.name = "Prompt"
	_prompt.ship = self
	_prompt.z_as_relative = false
	_prompt.z_index = 62
	_prompt.visible = false
	add_child(_prompt)
	_fx = _Fx.new()
	_fx.name = "Fx"
	_fx.ship = self
	_fx.z_as_relative = false
	_fx.z_index = 2
	add_child(_fx)


# The dome's geometry, once it is up: the ground, the glass on our side at
# hatch height, the hatch and where the ship stands.
func _dome_geo() -> bool:
	var d = Level.getDome("team1")
	if d == null or not is_instance_valid(d) or not d.is_inside_tree() or not is_inside_tree():
		return false
	if d == _dome:
		return true
	_dome = d
	var dp: Vector2 = to_local(d.global_position)
	var y: float = -ShipData.HATCH_UP_PX
	var wall: float = -66.0
	var shape = d.get_node_or_null("DomeBorder/DomeShape")
	if shape is CollisionPolygon2D:
		var poly: PackedVector2Array = shape.polygon
		var best: float = -INF
		for i in poly.size():
			var a: Vector2 = poly[i] + shape.position
			var b: Vector2 = poly[(i + 1) % poly.size()] + shape.position
			if a.y == b.y or (a.y - y) * (b.y - y) > 0.0:
				continue
			var x: float = lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
			if x < 0.0 and x > best:
				best = x
		if best > -INF:
			wall = best
	_ground_y = dp.y + 2.0
	_wall_x = dp.x + wall
	hatch_at = Vector2(_wall_x, _ground_y - ShipData.HATCH_UP_PX)
	spot = Vector2(_wall_x - ShipData.TUBE_GAP_PX - ShipArt.DOOR.x, _ground_y - ShipArt.FOOT_Y)
	_hatch.position = hatch_at
	_usable.position = Vector2(8.0, 0.0)
	_prompt.position = hatch_at + Vector2(14.0, -30.0)
	ModLoaderLog.info("Ship: the dome's glass at x %.0f, the ship stands at %s" % [wall, str(spot.round())], _Story.LOG)
	return true


# --- the last chain ----------------------------------------------------------------

func _on_free(live: bool) -> void:
	if mode != "ocean":
		return
	if not live:
		_go_ashore(false)
		return
	events.append({"what": "free_live", "t": _t})
	# One frame for #367 to take_over() from its own callback.
	_start_placeholder.call_deferred()


func _start_placeholder() -> void:
	if _taken or mode != "ocean":
		return
	ModLoaderLog.info("Ship: the last chain: the placeholder move", _Story.LOG)
	release_ocean(true)
	_want_land = 2
	_check_acc = -ShipData.PULL_S


# #367: the cutscene moves the ship itself. Call it in the same frame as the
# last chain (from an EndGame.when_free(live) callback). The ship stays in the
# far coil, still (#415): pull_under() once the cameras are on it.
func take_over() -> void:
	if mode == "dome" or mode == "lifting" or mode == "gone" or mode == "wreck" or mode == "wrecked":
		return
	_taken = true
	_want_land = 0
	mode = "carried"
	# The cutscene shows it, seen or not.
	seen = true
	_clip.clip_contents = false
	carrier.visible = false
	set_legs(0.15)
	set_scorched(true)
	_lights_on = false
	_hull.lights = false
	_hull.queue_redraw()
	events.append({"what": "taken"})


# The far ship's centre (global), where it hangs in the backdrop.
func far_at() -> Vector2:
	return to_global(far_home)


# The far coil pulls the ship under the far sea (#415): ShipData.PULL_S, then
# the splash settles (SPLASH_S) and the coil is gone for good (is_pulled()).
func pull_under() -> void:
	if _pull_t >= 0.0 or _pulled or ocean == null:
		return
	_pull_t = 0.0
	if mode == "ocean":
		mode = "sinking"
	_splash.start(Vector2(far_home.x, _horizon_y))
	events.append({"what": "pull_under", "t": _t})


# Under (or put away): the far coil is hidden for good.
func is_pulled() -> bool:
	return _pulled


# The coil lets go: the far coil pulls the ship under (animated, pull_under)
# or it is simply gone.
func release_ocean(animated: bool) -> void:
	if animated:
		pull_under()
		return
	if not _pulled:
		_pulled = true
		events.append({"what": "pulled", "t": _t, "live": _pull_t >= 0.0})
	_pull_t = -1.0
	if ocean != null:
		ocean.visible = false
	if _splash != null:
		_splash.stop()
	if mode == "ocean" or mode == "sinking":
		mode = "away"


# The ship stands at the dome. Animated: the placeholder rise out of the ground
# beside the dome; else at once (a load, a late join, after #367's cutscene).
func place_at_dome(animated: bool) -> void:
	if mode == "dome" or mode == "lifting" or mode == "gone" or mode == "wreck" or mode == "wrecked":
		return
	if not _dome_geo():
		_want_land = 2 if animated else 1
		return
	_want_land = 0
	release_ocean(false)
	carrier.visible = true
	carrier.position = spot
	carrier.rotation = 0.0
	carrier.scale = Vector2.ONE
	set_scorched(false)
	_lights_on = true
	_hull.lights = true
	_hull.queue_redraw()
	if animated:
		mode = "rising"
		_rise_t = 0.0
		_rise_live = true
		_clip.clip_contents = true
		_clip.position = Vector2(spot.x - 400.0, _ground_y - 2400.0)
		_clip.size = Vector2(800.0, 2400.0 + 1.0)
		carrier.position = spot - _clip.position + Vector2(0, ShipData.DOME_RISE_FROM_PX)
		set_legs(0.0)
		_Sfx.play("grow", -2.0, 0.7)
		_Sfx.play("boom", -6.0, 0.6)
		_shake_near(10.0, 0.8)
		_burst(Vector2(spot.x, _ground_y), 26, 1.4)
		events.append({"what": "rise", "t": _t})
	else:
		_land(false)


# #367: the cutscene has set the ship down at the dome itself; it stands there
# from now on (`live`: the landed signal says it was live).
func land_now(live: bool) -> void:
	if mode == "dome" or mode == "lifting" or mode == "gone" or mode == "wreck" or mode == "wrecked" or not _dome_geo():
		return
	_want_land = 0
	release_ocean(false)
	carrier.visible = true
	set_scorched(false)
	set_lights(true)
	_land(live)


# #367: hides what of the carrier is under the ground beside the dome (the
# ship and anything the cutscene hangs on it), or stops hiding it.
func clip_to_ground(on: bool) -> void:
	if not _dome_geo():
		return
	var at: Vector2 = carrier.global_position
	_clip.clip_contents = on
	if on:
		_clip.position = Vector2(spot.x - 1400.0, _ground_y - 3200.0)
		_clip.size = Vector2(2800.0, 3200.0)
	else:
		_clip.position = Vector2.ZERO
		_clip.size = Vector2.ZERO
	carrier.global_position = at


# The ground's height beside the dome (global y), INF before the dome is up.
func ground_y() -> float:
	if not _dome_geo():
		return INF
	return to_global(Vector2(0, _ground_y)).y


func set_lights(on: bool) -> void:
	_lights_on = on
	if _hull != null and _hull.lights != on:
		_hull.lights = on
		_hull.queue_redraw()
	if _lights != null:
		_lights.queue_redraw()


func _land(live: bool) -> void:
	_clip.clip_contents = false
	_clip.position = Vector2.ZERO
	carrier.position = spot
	carrier.rotation = 0.0
	carrier.scale = Vector2.ONE
	set_legs(1.0)
	mode = "dome"
	_rise_t = -1.0
	tube_ext = 0.0
	_visor = 0.0
	_hull.visor = 0.0
	_hull.queue_redraw()
	_tube.visible = true
	_hatch.visible = true
	events.append({"what": "landed", "live": live, "t": _t})
	ModLoaderLog.info("Ship: at the dome (%s)" % ("live" if live else "placed"), _Story.LOG)
	landed.emit(live)


func _go_ashore(live: bool) -> void:
	if ocean != null:
		ocean.visible = false
	_want_land = 2 if live else 1
	mode = "away"
	place_at_dome(live)


func set_legs(f: float) -> void:
	_legs = clampf(f, 0.0, 1.0)
	if _hull != null and not is_equal_approx(_hull.legs, _legs):
		_hull.legs = _legs
		_hull.queue_redraw()


func set_visor(f: float) -> void:
	_visor = clampf(f, 0.0, 1.0)
	if _hull != null and not is_equal_approx(_hull.visor, _visor):
		_hull.visor = _visor
		_hull.queue_redraw()


func set_scorched(on: bool) -> void:
	_scorched = on
	if _hull != null and _hull.scorched != on:
		_hull.scorched = on
		_hull.body_tex = _body_tex.get("scorched" if on else "clean", null)
		_hull.queue_redraw()
	if is_inside_tree():
		_body_texture(on)


# --- every frame --------------------------------------------------------------------

func _process(delta: float) -> void:
	var t0: int = Time.get_ticks_usec()
	_process_all(delta)
	proc_us += Time.get_ticks_usec() - t0


func _process_all(delta: float) -> void:
	_t += delta
	_check_acc += delta
	if _check_acc >= 0.5:
		_check_acc = 0.0
		if _want_land != 0:
			place_at_dome(_want_land == 2)
		elif (mode == "ocean") and not _taken and should_be_landed():
			# The state moved on without a live moment here (a dev route).
			_go_ashore(false)
	if ocean != null and not _pulled and (mode == "ocean" or mode == "sinking" or mode == "carried"):
		_process_ocean(delta)
	if mode == "rising":
		_process_rise(delta)
	if mode == "dome":
		_process_dome(delta)
	if mode == "lifting":
		_process_lift(delta)
	if not _aboard_fade.is_empty() or not aboard.is_empty():
		_process_aboard(delta)
	if mode == "wreck":
		_process_wreck(delta)
	_process_dust(delta)


func _process_ocean(delta: float) -> void:
	if not seen:
		_seen_acc += delta
		if _seen_acc >= SEEN_EVERY:
			_seen_acc = 0.0
			var vis: Dictionary = Level.map.visibleTileCoords
			for c in _probe:
				if vis.has(c):
					seen = true
					break
	_view_acc += delta
	if _view_acc >= VIEW_EVERY:
		_view_acc = 0.0
		var r := Rect2(to_global(ocean_home) - Vector2(220, 200), Vector2(440, 580))
		on_view = false
		for v: Rect2 in _Story.view_rects(T):
			if v.intersects(r):
				on_view = true
				break
	if seen and on_view and _far_sprite.texture == null:
		_bake_ocean()
	var show: bool = seen and on_view and _far_sprite.texture != null
	if ocean.visible != show:
		ocean.visible = show
	# The far pull under (#415) runs on whether it is on a view or not.
	var pose: Array = [Vector2.ZERO, 0.0]
	if _pull_t >= 0.0:
		_pull_t += delta
		if _pull_t >= ShipData.PULL_S + ShipData.SPLASH_S:
			release_ocean(false)
			return
		pose = _pull_pose(_pull_t)
		var under: float = far_home.y + pose[0].y + ShipData.PULL_BELLY_PX * _k - _horizon_y
		_splash.tick(delta, under, _pull_t)
	if not ocean.visible:
		return
	if _depth_k != 0.0:
		_apply_depth(0.0)
	# It holds still (#400) until the pull: the motion clock runs only then,
	# faster (the coil working), and the coil's skin runs on it too.
	var still: bool = _pull_t < 0.0
	if not still:
		_mt += delta * ShipData.PULL_CLOCK
	if _skin_clock != COIL_CLOCK + _mt:
		_skin_clock = COIL_CLOCK + _mt
		for sk in _coil:
			sk.set_param("clock", _skin_clock)
	# Where the sway and the bob stand, in whole pixels, never turned but by
	# the pull, so the small bake stays pixel for pixel (#391).
	var sway: float = sin(_mt * ShipData.SWAY_SPEED) * ShipData.SWAY_ANGLE + sin(_mt * ShipData.SWAY_SPEED * 2.3 + 1.1) * ShipData.SWAY_ANGLE * 0.3
	var bob: float = sin(_mt * ShipData.BOB_SPEED) * ShipData.BOB_PX
	var pivot: Vector2 = ShipData.SWAY_PIVOT * _k
	ocean.rotation = 0.0
	ocean.position = far_home + Vector2(round(sway * pivot.y), round(bob * _k)) + Vector2(pose[0]).round()
	_holder.position = Vector2.ZERO
	_holder.scale = Vector2.ONE
	_holder.rotation = ShipData.OCEAN_TILT + float(pose[1])
	# The tip curls once it moves (far back it holds still, #400).
	if not still:
		_curl_tip()


# The far pull's pose `t` s in (#415): [offset (world px), extra tilt]. It
# shudders, the coil tugs it down and it rocks back, then the coil hauls it
# under, a little faster as it goes, its nose tipping up.
func _pull_pose(t: float) -> Array:
	var s: float = ShipData.PULL_SHUDDER_S
	var g: float = ShipData.PULL_TUG_S
	if t < s:
		var on: float = smoothstep(0.0, 0.25, t / s)
		var x: float = (1.0 if int(t * ShipData.SHUDDER_HZ) % 2 == 0 else -1.0) * on
		return [Vector2(x, 0.0), 0.0]
	if t < s + g:
		var u: float = (t - s) / g
		var y: float = ShipData.PULL_TUG_PX * (1.0 - pow(1.0 - u / 0.3, 3.0) if u < 0.3 else lerpf(1.0, 0.4, smoothstep(0.3, 1.0, u)))
		return [Vector2(0.0, y), ShipData.PULL_TILT * 0.25 * sin(u * PI)]
	var d: float = clampf((t - s - g) / ShipData.PULL_DRAG_S, 0.0, 1.0)
	var y0: float = ShipData.PULL_TUG_PX * 0.4
	# Steady, a little faster as it goes: the hull meets the sea about a
	# quarter in and is under by three quarters.
	var y2: float = y0 + (ShipData.PULL_DEPTH_PX - y0) * pow(d, 1.3)
	var wob: float = (1.0 if int(t * ShipData.SHUDDER_HZ * 0.5) % 2 == 0 else 0.0) * (1.0 - d)
	return [Vector2(wob, y2), ShipData.PULL_TILT * smoothstep(0.0, 0.6, d)]


func _process_rise(delta: float) -> void:
	_rise_t += delta
	var u: float = clampf(_rise_t / ShipData.DOME_RISE_S, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - u, 3.0)
	var wobble: float = sin(_rise_t * 14.0) * 1.5 * (1.0 - u)
	carrier.position = spot - _clip.position + Vector2(wobble, ShipData.DOME_RISE_FROM_PX * (1.0 - e))
	carrier.rotation = sin(_rise_t * 5.0) * 0.03 * (1.0 - u)
	if _rng.randf() < delta * 30.0 * (1.0 - u):
		_burst(Vector2(spot.x + _rng.randf_range(-140, 140), _ground_y), 1, 0.9)
	set_legs(smoothstep(0.75, 1.0, u))
	if u >= 1.0:
		_Sfx.play("ship_land", -4.0, 0.8)
		_shake_near(8.0, 0.5)
		_burst(Vector2(spot.x - 94.0, _ground_y), 8, 0.8)
		_burst(Vector2(spot.x + 66.0, _ground_y), 8, 0.8)
		_land(true)


# At the dome: the tube, the hatch and the prompt follow the phase; a local
# keeper at the hatch gets its focus; holds count up to boarding.
func _process_dome(delta: float) -> void:
	_dome_geo()
	var ph: String = phase()
	if ph != _last_phase:
		if _last_phase != "" and ph == "home":
			_Sfx.play("ship_ready", -4.0, 0.9)
			_Sfx.play("ship_door_open", -6.0, 1.0)
		elif _last_phase == "escape" and ph == "locked":
			_Sfx.play("ship_door_close", -6.0, 0.9)
		events.append({"what": "phase", "phase": ph, "t": _t})
		_last_phase = ph
	var open: bool = ph == "escape" or ph == "home"
	tube_ext = move_toward(tube_ext, 1.0 if open else 0.0, delta / 0.6)
	set_visor(tube_ext)
	_flash = maxf(0.0, _flash - delta * 2.0)
	_nudge = maxf(0.0, _nudge - delta * 2.5)
	for pid in _locked_cd.keys():
		_locked_cd[pid] = float(_locked_cd[pid]) - delta
	_usable.monitorable = ph == "escape" or ph == "home" or ph == "locked"
	_steal_focus()
	_tick_holds(delta)
	_tube.queue_redraw()
	_hatch.queue_redraw()
	_prompt.visible = _focus_local
	if _prompt.visible:
		_prompt.queue_redraw()
	_lights.tick(delta)
	# #406: the ground under it is going; it trembles on its legs.
	if shudder > 0.0 and not GameWorld.paused:
		var j: float = 1.6 * shudder
		carrier.position = spot + Vector2(round(_rng.randf_range(-j, j)), round(_rng.randf_range(-j * 0.5, 0.0)))
		carrier.rotation = _rng.randf_range(-0.006, 0.006) * shudder
		if _rng.randf() < delta * 6.0 * shudder:
			_burst(Vector2(spot.x + ShipArt.LEGS[_rng.randi() % 2], _ground_y), 2, 0.6)
	elif carrier.position != spot:
		carrier.position = spot
		carrier.rotation = 0.0


# The hatch wins the use key over anything else a keeper at the glass could
# use (a dome gadget's station, say): vanilla gives focus to whichever usable
# came into reach first and keeps it.
func _steal_focus() -> void:
	_focus_local = false
	for k in _Story.local_keepers():
		if k == null or not is_instance_valid(k):
			continue
		if not can_focus(k):
			continue
		_focus_local = true
		if k.focussedUsable == _usable or not k.usables.has(_usable):
			continue
		if k.focussedUsable != null and is_instance_valid(k.focussedUsable):
			k.focussedUsable.unfocusUse(k)
		k.focussedUsable = _usable
		_usable.focusUse(k)


func can_focus(k) -> bool:
	if mode != "dome" or k == null or not is_instance_valid(k) or k.disabled or k.isInsideStation:
		return false
	var ph: String = phase()
	if ph != "escape" and ph != "home" and ph != "locked":
		return false
	if not k.isInsideDome:
		return false
	var p: Vector2 = to_local(k.global_position)
	return absf(p.x - hatch_at.x) <= ShipData.HATCH_REACH_PX and absf(p.y - hatch_at.y) <= 20.0


func _tick_holds(delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	hold_share = 0.0
	for pid in _holds.keys():
		var h: Dictionary = _holds[pid]
		if now - int(h["last"]) > 350:
			_holds.erase(pid)
			continue
		h["p"] = float(h["p"]) + delta
		hold_share = maxf(hold_share, clampf(float(h["p"]) / ShipData.BOARD_HOLD_S, 0.0, 1.0))
		if float(h["p"]) >= ShipData.BOARD_HOLD_S:
			_holds.erase(pid)
			request_board(pid)


# The hatch's use (from its Usable): a tap nudges the prompt, a hold boards.
func use_hit(k) -> bool:
	if not can_focus(k):
		return false
	if phase() == "locked":
		_locked(k)
	else:
		_nudge = 1.0
	return true


func use_hold(k) -> bool:
	if not can_focus(k):
		return false
	if phase() == "locked":
		_locked(k)
		return true
	var h: Dictionary = _holds.get(k.playerId, {})
	var now: int = Time.get_ticks_msec()
	if h.is_empty() or now - int(h["last"]) > 350:
		h = {"p": 0.3, "last": now}     # vanilla's hold starts after 0.3 s
	h["last"] = now
	_holds[k.playerId] = h
	return true


func _locked(k) -> void:
	_flash = 1.0
	if float(_locked_cd.get(k.playerId, 0.0)) > 0.0:
		return
	_locked_cd[k.playerId] = ShipData.LOCKED_LINE_EVERY
	_Sfx.play("ship_denied", -4.0, 0.8)
	events.append({"what": "locked", "player": k.playerId, "t": _t})
	_say(k, Endings.SHIP_LOCKED)


# A keeper of this instance boards: the host decides (Storymode.board_ship).
func request_board(pid: String) -> void:
	if _t - float(_asked.get(pid, -100.0)) < 2.0:
		return
	_asked[pid] = _t
	events.append({"what": "board_asked", "player": pid, "t": _t})
	ModLoaderLog.info("Ship: %s boards" % pid, _Story.LOG)
	if Network.is_client():
		_StoryNet.ship_board(pid)
	elif Level.mode != null and Level.mode.has_method("board_ship"):
		Level.mode.board_ship(pid)


# --- held aboard (#479) ----------------------------------------------------------------

# Every peer (the host's Storymode.board_ship sends it): keeper `pid` boarded
# the escape before the rest of the team. It goes into the tube and stays
# there, out of play: no input, hidden, kept at the hatch (so its camera stays
# on the dome and the ship) until the last keeper boards and the ship lifts off.
func hold_aboard(pid: String) -> void:
	if aboard.has(pid):
		return
	aboard.append(pid)
	events.append({"what": "aboard", "player": pid, "t": _t})
	ModLoaderLog.info("Ship: %s is aboard, waiting for the team" % pid, _Story.LOG)
	_wait_cd = 0.0
	var k = Keepers.getKeeper(pid) if Keepers.hasKeeper(pid) else null
	if k == null or not is_instance_valid(k):
		return
	if k.focussedUsable != null and is_instance_valid(k.focussedUsable):
		k.focussedUsable.unfocusUse(k)
	k.focussedUsable = null
	k.disabled = true
	_aboard_fade.append({"k": k, "at": k.global_position, "t": 0.0})


# Every peer: the escape is off (the ship is locked or gone without lifting
# off): whoever was held aboard steps back out.
func release_aboard() -> void:
	for b: Dictionary in _aboard_fade:
		var k = b["k"]
		if is_instance_valid(k):
			k.disabled = false
			k.visible = true
			k.modulate.a = 1.0
	if not aboard.is_empty():
		events.append({"what": "aboard_released", "players": aboard.duplicate(), "t": _t})
	aboard.clear()
	_aboard_fade.clear()


func _process_aboard(delta: float) -> void:
	for b: Dictionary in _aboard_fade:
		var k = b["k"]
		if not is_instance_valid(k):
			continue
		b["t"] = float(b["t"]) + delta
		k.global_position = b["at"]
		if "velocity" in k:
			k.velocity = Vector2.ZERO
		k.modulate.a = 1.0 - clampf(float(b["t"]) / (ShipData.WALK_S * 0.6), 0.0, 1.0)
		if k.modulate.a <= 0.0:
			k.visible = false
	if aboard.is_empty() or mode != "dome":
		return
	# Who it waits for, over the hatch now and then (every keeper on this instance sees it).
	_wait_cd -= delta
	if _wait_cd > 0.0:
		return
	_wait_cd = ShipData.WAIT_LINE_EVERY
	# The living only (#479: a keeper who died in the rise isn't waited for).
	var n: int = Level.mode._living().size() if Level.mode != null and Level.mode.has_method("_living") else Keepers.getAll().size()
	_say_at(to_global(hatch_at), Endings.SHIP_WAITING % [aboard.size(), maxi(n, aboard.size())])


# --- lift-off ------------------------------------------------------------------------

# Every peer (the host's Storymode calls it, and sends it to the clients).
# Awaitable: returns once the ship has climbed out of sight.
func lift_off(pid: String) -> void:
	if mode == "lifting" or mode == "gone" or mode == "wreck" or mode == "wrecked":
		return
	if mode != "dome":
		place_at_dome(false)
		if mode != "dome":
			return
	mode = "lifting"
	_lift_t = 0.0
	_boarder = pid
	_prompt.visible = false
	_holds.clear()
	tube_ext = 1.0
	set_visor(1.0)
	events.append({"what": "lift_off", "player": pid, "t": _t})
	ModLoaderLog.info("Ship: lift-off (%s aboard)" % ("every keeper" if pid == ALL_ABOARD else pid), _Story.LOG)
	_boarder_fade = []
	_walk_s = ShipData.WALK_S
	if pid == ALL_ABOARD:
		# #435: the way home on its own takes every keeper. Those in the dome
		# walk to the hatch along its floor, nearest first; the rest fade
		# where they are.
		var ks: Array = Keepers.getAll().filter(func(k): return k != null and is_instance_valid(k))
		var hatch: Vector2 = to_global(hatch_at)
		ks.sort_custom(func(a, b): return a.global_position.distance_to(hatch) < b.global_position.distance_to(hatch))
		for i in ks.size():
			var k = ks[i]
			# Out of the dome's weapon first (vanilla's game over does the
			# same, Prestige.gd): the station's view goes and the keeper shows.
			if k.get("isInsideStation"):
				var st = k.get("_station")
				k.exitStation()
				if st != null and is_instance_valid(st) and st.has_method("exitStation") and multiplayer.is_server():
					st.exitStation()
			_boarder_fade.append({"k": k, "from": k.global_position, "walk": bool(k.get("isInsideDome")), "delay": i * ShipData.ALL_STAGGER_S})
		# The nose shuts once the last keeper's shadow is up the tube.
		_walk_s = ShipData.ALL_WALK_S * 0.75 + ShipData.WALK_S + maxf(0, ks.size() - 1) * ShipData.ALL_STAGGER_S
	else:
		var k = Keepers.getKeeper(pid) if Keepers.hasKeeper(pid) else null
		if k != null and is_instance_valid(k):
			_boarder_fade.append({"k": k, "from": k.global_position, "walk": false, "delay": 0.0})
	await _lift_done


# Where each boarding keeper is, and how much of it shows (#435: every
# keeper; one who boarded by hand is at the hatch already and only fades).
func _board_keepers(t: float) -> void:
	var hatch: Vector2 = to_global(hatch_at)
	for b: Dictionary in _boarder_fade:
		var k = b["k"]
		if not is_instance_valid(k):
			continue
		var u: float = t - float(b["delay"])
		if not b["walk"]:
			k.modulate.a = 1.0 - clampf(u / (ShipData.WALK_S * 0.6), 0.0, 1.0)
			continue
		var from: Vector2 = b["from"]
		var to := Vector2(hatch.x, lerpf(from.y, hatch.y, 0.5))
		var d: float = clampf(u / ShipData.ALL_WALK_S, 0.0, 1.0)
		if d > 0.0:
			k.global_position = from.lerp(to, smoothstep(0.0, 1.0, d))
			if "velocity" in k:
				k.velocity = Vector2.ZERO
		k.modulate.a = 1.0 - smoothstep(0.55, 1.0, d)


# How far up the tube each boarding keeper's shadow is (0..1), for those in it now.
func tube_shadows() -> Array:
	var out: Array = []
	for b: Dictionary in _boarder_fade:
		var start: float = float(b["delay"]) + (ShipData.ALL_WALK_S * 0.75 if b["walk"] else 0.0)
		var u: float = (_lift_t - start) / ShipData.WALK_S
		if u >= 0.0 and u <= 1.0:
			out.append(u)
	if _boarder_fade.is_empty() and _lift_t <= ShipData.WALK_S:
		out.append(clampf(_lift_t / ShipData.WALK_S, 0.0, 1.0))
	return out


func _process_lift(delta: float) -> void:
	_lift_t += delta
	var t0: float = _walk_s
	var t1: float = t0 + ShipData.SHUT_S
	var t2: float = t1 + ShipData.SPOOL_S
	var t3: float = t2 + ShipData.CLIMB_S
	var t: float = _lift_t
	# The keepers step into the hatch and fade.
	_board_keepers(t)
	# The nose shuts and the tube folds away.
	if t >= t0 and t - delta < t0:
		_Sfx.play("ship_door_close", -3.0, 0.9)
	tube_ext = 1.0 - clampf((t - t0) / ShipData.SHUT_S, 0.0, 1.0)
	set_visor(tube_ext)
	# The engines light.
	if t >= t1 and t - delta < t1:
		_Sfx.play("ship_liftoff", 0.0, 1.0)
	_engine = clampf((t - t1) / ShipData.SPOOL_S, 0.0, 1.0)
	# The climb: slow off the ground, nose up, then away.
	var u: float = clampf((t - t2) / ShipData.CLIMB_S, 0.0, 1.0)
	var h: float = ShipData.CLIMB_PX * pow(u, 2.2)
	var drift: float = -160.0 * pow(u, 2.5)
	carrier.position = spot + Vector2(drift, -h)
	carrier.rotation = -0.42 * smoothstep(0.15, 0.7, u)
	set_legs(1.0 - clampf((t - t2) / 0.6, 0.0, 1.0))
	# Dust under it while it is low; a shake that grows and fades.
	var low: float = 1.0 - clampf(h / 160.0, 0.0, 1.0)
	if t >= t1 and _rng.randf() < delta * 40.0 * low * _engine:
		_burst(Vector2(spot.x + _rng.randf_range(-130, 110), _ground_y), 1, 1.2)
	if t >= t1 and int(t * 10.0) != int((t - delta) * 10.0):
		_shake_near(ShipData.SHAKE * _engine * maxf(low, 0.25), 0.25)
	_lean_cams(t, t3)
	_lights.tick(delta)
	_plume.queue_redraw()
	_tube.queue_redraw()
	_hatch.queue_redraw()
	if t >= t3:
		mode = "gone"
		carrier.visible = false
		_engine = 0.0
		_tube.visible = false
		_hatch.visible = false
		_lean_cams(t3 + 10.0, t3)
		events.append({"what": "gone", "t": _t})
		lifted_off.emit(_boarder)
		_lift_done.emit()


# --- the wreck (#403) --------------------------------------------------------------

# The burnt hull, baked ahead so the wreck never waits for it.
func prepare_wreck() -> void:
	if is_inside_tree():
		_body_texture(true)


# Every peer (endgame/surface_breach.gd): the lava takes the ship at the dome.
# `line_y` (global) is the lava's top under it: what sinks below it is hidden.
func wreck(line_y: float) -> void:
	if mode == "wreck" or mode == "wrecked" or mode == "lifting" or mode == "gone":
		return
	if mode != "dome":
		place_at_dome(false)
		if mode != "dome":
			return
	mode = "wreck"
	wreck_t = 0.0
	shudder = 0.0
	_blasted = false
	_holds.clear()
	hold_share = 0.0
	_prompt.visible = false
	_usable.monitorable = false
	_focus_local = false
	tube_ext = 0.0
	set_visor(0.0)
	_tube.visible = false
	_hatch.queue_redraw()
	_wreck_line = to_local(Vector2(0, line_y)).y
	# What goes under the lava's top is hidden; the lava pool is drawn over the cut.
	var at: Vector2 = carrier.global_position
	_clip.clip_contents = true
	_clip.position = Vector2(spot.x - 1400.0, _wreck_line - 3200.0)
	_clip.size = Vector2(2800.0, 3200.0)
	carrier.global_position = at
	# The tube tears away from the hatch.
	_burst(hatch_at + Vector2(-6, 0), 10, 0.8)
	_burst(Vector2(spot.x, _ground_y), 18, 1.3)
	_Sfx.play("ship_land", -2.0, 0.55)
	_Sfx.play("drop", -3.0, 0.6)
	events.append({"what": "wreck", "t": _t})
	ModLoaderLog.info("Ship: the lava takes it", _Story.LOG)


func _process_wreck(delta: float) -> void:
	var t0: float = wreck_t
	wreck_t += delta
	var t: float = wreck_t
	var base: Vector2 = spot - _clip.position
	# The ground gives way: a lurch down, then it settles tail first.
	var lurch: float = Breach.WRECK_LURCH_PX * minf(1.0, t / 0.18)
	var pre: float = smoothstep(0.0, Breach.WRECK_BLAST_T, t)
	var sink: float = lurch + (Breach.WRECK_SINK_PX - Breach.WRECK_LURCH_PX) * pre * pre
	var rot: float = Breach.WRECK_TILT * smoothstep(0.0, 1.0, minf(1.0, t / (Breach.WRECK_BLAST_T * 0.8)))
	var shake: float = (1.0 - minf(1.0, t / 0.5)) * 2.0 + 0.6
	var jitter := Vector2(_rng.randf_range(-shake, shake), _rng.randf_range(-shake, shake) * 0.5)
	set_legs(maxf(0.0, 1.0 - t / 0.6))
	if t0 < Breach.WRECK_SCORCH_T and t >= Breach.WRECK_SCORCH_T:
		set_scorched(true)
	# Its lights flicker and die.
	if t < Breach.WRECK_LIGHTS_OUT_T:
		var on: bool = _rng.randf() > t / Breach.WRECK_LIGHTS_OUT_T
		if on != _lights_on:
			set_lights(on)
	elif _lights_on:
		set_lights(false)
	# The break: an explosion; the halves turn away from it and go down.
	if t >= Breach.WRECK_BLAST_T and not _blasted:
		_blasted = true
		_split()
		_shake_near(14.0, 0.9)
		_Sfx.play("boom", 0.0, 0.42)
		_Sfx.play("boom", -2.0, 0.65)
		_Sfx.play("seal_shatter", -4.0, 0.7)
		_burst(to_local(carrier.to_global(Vector2(Breach.WRECK_SPLIT_X, 0))), 14, 1.6)
		events.append({"what": "wreck_blast", "t": _t})
		wreck_blast.emit()
	var after: float = maxf(0.0, t - Breach.WRECK_BLAST_T)
	var span: float = Breach.WRECK_S - Breach.WRECK_BLAST_T
	var down: float = 0.0
	if _blasted:
		var u: float = clampf(after / span, 0.0, 1.0)
		down = Breach.WRECK_DOWN_PX * u * u
		var kick: float = 1.0 - pow(1.0 - minf(1.0, after / 0.5), 3.0)
		var settle: float = smoothstep(0.0, 1.0, u)
		var back = _pieces[0] if _pieces.size() > 0 else null
		var front = _pieces[1] if _pieces.size() > 1 else null
		if back != null:
			back.rotation = Breach.WRECK_BACK_TURN * (0.55 * kick + 0.45 * settle)
			back.position = Vector2(Breach.WRECK_SPLIT_X - 4.0 * kick, -6.0 * kick + down * 0.35)
		if front != null:
			front.rotation = Breach.WRECK_FRONT_TURN * (0.5 * kick + 0.5 * settle)
			front.position = Vector2(Breach.WRECK_SPLIT_X + 5.0 * kick, -9.0 * kick + down * 0.2)
	carrier.position = base + Vector2(0, sink + down) + jitter.round()
	carrier.rotation = rot
	if t >= Breach.WRECK_S:
		mode = "wrecked"
		carrier.visible = false
		wreck_t = Breach.WRECK_S
		events.append({"what": "wrecked", "t": _t})
		ModLoaderLog.info("Ship: wrecked, under the lava", _Story.LOG)
		wrecked.emit()


# Its back breaks at WRECK_SPLIT_X: the hull becomes two halves, each drawn
# from the burnt bake (or, before the bake is in, left whole).
func _split() -> void:
	var tex: Texture2D = _body_tex.get("scorched", _body_tex.get("clean", null))
	if tex == null:
		return
	var sx: float = Breach.WRECK_SPLIT_X
	var r: Rect2 = ShipArt.BODY_RECT
	var seam: Array = [Vector2(sx + 2, r.position.y), Vector2(sx - 6, -44), Vector2(sx + 5, -31), Vector2(sx - 8, -14), Vector2(sx + 4, 0), Vector2(sx - 5, 12), Vector2(sx + 6, 22), Vector2(sx - 2, r.end.y)]
	var back_poly := PackedVector2Array([r.position])
	for p in seam:
		back_poly.append(p)
	back_poly.append(Vector2(r.position.x, r.end.y))
	var front_poly := PackedVector2Array()
	for i in range(seam.size() - 1, -1, -1):
		front_poly.append(seam[i])
	front_poly.append(Vector2(r.end.x, r.position.y))
	front_poly.append(Vector2(r.end.x, r.end.y))
	var pivot := Vector2(sx, 0)
	_pieces = []
	for poly in [back_poly, front_poly]:
		var pc := _Piece.new()
		pc.name = "Piece"
		pc.tex = tex
		pc.poly = poly
		pc.pivot = pivot
		pc.front = poly == front_poly
		pc.position = pivot
		pc.modulate = _hull.modulate
		carrier.add_child(pc)
		_pieces.append(pc)
	_hull.visible = false
	_lights.visible = false
	events.append({"what": "split", "t": _t})


# A global point on what is left of the hull over the lava, for the breach's
# flames (INF when nothing shows).
func hull_point(rng: RandomNumberGenerator) -> Vector2:
	if not carrier.visible or (mode != "wreck" and mode != "dome"):
		return Vector2.INF
	var p := Vector2(rng.randf_range(-138.0, 110.0), rng.randf_range(-30.0, 16.0))
	var g: Vector2
	if _pieces.size() == 2:
		var pc = _pieces[0] if p.x < Breach.WRECK_SPLIT_X else _pieces[1]
		g = pc.to_global(p - pc.pivot)
	else:
		g = carrier.to_global(p)
	if to_local(g).y > _wreck_line - 1.0 and mode == "wreck":
		return Vector2.INF
	return g


# Every local keeper near the dome watches it go: its camera leans toward the
# ship and comes back for the ending. In the dome vanilla's camera rests on a
# point of its own (cameraRestPositionInDome), which leans; out of it, the
# keeper's camera offset does.
func _lean_cams(t: float, t_end: float) -> void:
	if Level.viewports == null:
		return
	var lean: float = ShipData.CAM_LEAN * clampf(t / 1.2, 0.0, 1.0) * (1.0 - clampf((t - t_end + 0.9) / 0.9, 0.0, 1.0))
	var at: Vector2 = carrier.global_position + Vector2(0, -20)
	for k in _Story.local_keepers():
		var cam = Level.viewports.getPlayerCam(k.playerId)
		if cam == null or not ("targetOffset" in cam):
			continue
		if not _cams.has(k.playerId):
			if k.global_position.distance_to(to_global(spot)) > 1000.0:
				continue
			_cams[k.playerId] = cam.cameraRestPositionInDome if "cameraRestPositionInDome" in cam else Vector2.ZERO
		var base: Vector2 = _cams[k.playerId]
		if k.isInsideDome and "cameraRestPositionInDome" in cam:
			cam.cameraRestPositionInDome = base + (cam.get_parent().to_local(at) - base) * lean if cam.get_parent() is Node2D else base + (at - base) * lean
			cam.targetOffset = Vector2.ZERO
		else:
			cam.targetOffset = (at - k.global_position) * lean
		if lean <= 0.0 and t > t_end:
			cam.cameraRestPositionInDome = base


# --- feedback --------------------------------------------------------------------------

func _shake_near(amount: float, sec: float) -> void:
	if amount <= 0.0:
		return
	var p: Vector2 = to_global(spot)
	for k in _Story.local_keepers():
		if k.global_position.distance_to(p) < 900.0:
			InputSystem.shake(amount, sec, amount)
			return


func _burst(at: Vector2, n: int, size: float) -> void:
	for i in n:
		var v := Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-50, -10)) * size
		var life: float = _rng.randf_range(0.7, 1.4)
		_dust.append([at + Vector2(_rng.randf_range(-8, 8), 0), v, life, life, _rng.randf_range(2.5, 5.5) * size])


func _process_dust(delta: float) -> void:
	if _dust.is_empty():
		return
	for d in _dust:
		d[0] += d[1] * delta
		d[1] *= 1.0 - delta * 1.8
		d[2] -= delta
	_dust = _dust.filter(func(d): return d[2] > 0.0)
	_fx.queue_redraw()


# A short line over the keeper's head, like its heat lines (hud/heat_talk.gd).
func _say(k, text: String) -> void:
	_say_at(k.global_position, text)


func _say_at(at: Vector2, text: String) -> void:
	if _line != null and is_instance_valid(_line):
		_line.queue_free()
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _ShipArt._font_small())
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", Color("ffb0a8"))
	label.add_theme_color_override("font_outline_color", Color("1a0606"))
	label.add_theme_constant_override("outline_size", 3)
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var holder := Node2D.new()
	holder.name = "ShipLine"
	holder.add_to_group("story-ship-line")
	holder.set_meta("text", text)
	holder.z_as_relative = false
	holder.z_index = 63
	add_child(holder)
	holder.add_child(label)
	label.reset_size()
	label.position = Vector2(-label.size.x * 0.5, -label.size.y)
	holder.position = (to_local(at) + Vector2(0, -30)).round()
	var tw: Tween = holder.create_tween()
	holder.modulate.a = 0.0
	tw.tween_property(holder, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.2)
	tw.tween_property(holder, "modulate:a", 0.0, 0.5)
	tw.tween_callback(holder.queue_free)
	_line = holder


# --- the pieces ----------------------------------------------------------------------

# The ship's drawing (endgame/ship_art.gd): the legs, the body (baked once,
# drawn live until the bake is in) and the nose; redrawn only when a part moves.
class _ShipBody extends Node2D:
	static var _A = ShipArt
	var legs: float = 1.0
	var visor: float = 0.0
	var lights: bool = true
	var scorched: bool = false
	var body_tex: Texture2D = null

	func _draw() -> void:
		_A.draw_legs(self, legs)
		if body_tex != null:
			draw_texture(body_tex, ShipArt.BODY_RECT.position)
		else:
			_A.draw_body(self, lights, scorched)
		_A.draw_nose(self, visor, lights)


# One half of the broken hull (#403): its part of the body's bake, turned about
# the break (`pivot`, ship space; the node sits there). The front half keeps
# the shut nose.
class _Piece extends Node2D:
	static var _A = ShipArt
	var tex: Texture2D
	var poly: PackedVector2Array
	var pivot: Vector2
	var front: bool = false

	func _draw() -> void:
		draw_set_transform(-pivot)
		var r: Rect2 = ShipArt.BODY_RECT
		var uvs := PackedVector2Array()
		for p in poly:
			uvs.append((p - r.position) / r.size)
		draw_polygon(poly, PackedColorArray([Color.WHITE]), uvs, tex)
		if front:
			_A.draw_nose(self, 0.0, false)
		# The torn edge, glowing.
		var seam := PackedVector2Array()
		for p in poly:
			if absf(p.x - pivot.x) < 12.0 and p.y >= -32.0 and p.y <= 28.0:
				seam.append(p)
		if seam.size() >= 2:
			draw_polyline(seam, Color("3a0d0a"), 3.0)
			draw_polyline(seam, Color("ff8a1c"), 1.0)


# The running lights: blinking nav lights and the beacon (a few redraws a second).
class _Lights extends Node2D:
	static var _A = ShipArt
	var ship
	var _acc: float = 0.0
	var _blink: bool = false

	func tick(delta: float) -> void:
		_acc += delta
		var b: bool = fmod(_acc, 1.2) < 0.6
		if b != _blink or ship.mode == "lifting":
			_blink = b
			queue_redraw()

	func _draw() -> void:
		if not ship._lights_on:
			return
		var beacon: float = 1.0 if fmod(_acc, 1.6) < 0.18 else 0.0
		_A.draw_lights(self, _blink, beacon)


# The engine plumes out of the bells and the lift jets under the belly.
class _Plume extends Node2D:
	var ship

	func _draw() -> void:
		var e: float = ship._engine
		if e <= 0.0:
			return
		var f: float = 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.05)
		for m: Vector2 in ShipArt.PLUMES:
			var len: float = (18.0 + 46.0 * e) * f
			var w: float = 6.0 * e
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -w), m + Vector2(-len, 0), m + Vector2(0, w)]), Color(ShipData.PLUME, 0.85 * e))
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -w * 0.45), m + Vector2(-len * 0.55, 0), m + Vector2(0, w * 0.45)]), Color(ShipData.PLUME_CORE, e))
		for x in [-60.0, 40.0]:
			var len2: float = (10.0 + 30.0 * e) * f
			var top := Vector2(x, 30.0)
			draw_colored_polygon(PackedVector2Array([top + Vector2(-5, 0), top + Vector2(5, 0), top + Vector2(0, len2)]), Color(ShipData.PLUME, 0.7 * e))
			draw_colored_polygon(PackedVector2Array([top + Vector2(-2, 0), top + Vector2(2, 0), top + Vector2(0, len2 * 0.6)]), Color(ShipData.PLUME_CORE, e))


# The boarding tube: a ribbed jet-bridge from the nose door down to the hatch,
# folding back into the nose.
class _Tube extends Node2D:
	var ship

	func _draw() -> void:
		var e: float = ship.tube_ext
		if e <= 0.01 or not ship.carrier.visible:
			return
		var door: Vector2 = to_local(ship.carrier.to_global(ShipArt.DOOR))
		var hatch: Vector2 = ship.hatch_at
		var end: Vector2 = door.lerp(hatch, e)
		var h0: float = ShipArt.DOOR_HALF_H - 2.0
		var h1: float = lerpf(h0, 11.0, e)
		var top := [door + Vector2(0, -h0), end + Vector2(0, -h1)]
		var bot := [door + Vector2(0, h0), end + Vector2(0, h1)]
		var poly := PackedVector2Array([top[0], top[1], bot[1], bot[0]])
		draw_colored_polygon(Geometry2D.offset_polygon(poly, 1.0)[0], ShipData.OUTLINE)
		draw_colored_polygon(poly, ShipData.HULL_DARK)
		# Its top lit, its floor dark, ribs every few px.
		draw_line(top[0] + Vector2(0, 1), top[1] + Vector2(0, 1), ShipData.HULL, 2.0)
		draw_line(bot[0] + Vector2(0, -1), bot[1] + Vector2(0, -1), ShipData.OUTLINE, 2.0)
		var n: int = int(door.distance_to(end) / 5.0)
		for i in range(1, n):
			var u: float = float(i) / float(n)
			var a: Vector2 = top[0].lerp(top[1], u)
			var b: Vector2 = bot[0].lerp(bot[1], u)
			draw_line(a, b, ShipData.HULL_MID if i % 2 == 0 else ShipData.OUTLINE, 1.0)
		# A stripe of Halcyon yellow at its mouth.
		draw_line(top[1], bot[1], ShipData.BRAND, 2.0)


# The hatch in the dome's glass: a door frame and a light (green open, red
# locked, gold while a keeper holds to board). Its Usable gives the focus.
class _Hatch extends Node2D:
	var ship

	func canFocusUse(keeper) -> bool:
		return ship.can_focus(keeper)

	func useHit(keeper) -> bool:
		return ship.use_hit(keeper)

	func useHold(keeper) -> bool:
		return ship.use_hold(keeper)

	func _draw() -> void:
		var ph: String = ship.phase()
		var col: Color = ShipData.HATCH_LOCKED if ph == "locked" or ship.mode == "wreck" or ship.mode == "wrecked" else ShipData.HATCH_OPEN
		if ship.hold_share > 0.0:
			col = ShipData.HATCH_FOCUS
		if ship._flash > 0.0:
			col = col.lerp(Color.WHITE, ship._flash * 0.6)
		var r := Rect2(-3, -12, 6, 24)
		draw_rect(r.grow(1.0), ShipData.OUTLINE)
		draw_rect(r, ShipData.HULL_DARK if ship.tube_ext < 0.5 else Color("0e1218"))
		draw_rect(Rect2(-3, -12, 6, 2), ShipData.BRAND)
		draw_rect(Rect2(-1, -16, 3, 3), col)
		draw_circle(Vector2(0.5, -14.5), 4.0, Color(col, 0.25))


# The prompt over the hatch for a keeper there: the use key (a key cap with
# its name, as bound for the keyboard; the pad's A), the words, and a bar
# under them that fills while the key is held. Locked: a red padlock alone
# (trying the hatch then says the locked line over the keeper).
class _Prompt extends Node2D:
	static var _A = ShipArt
	static var _S = Story
	var ship
	var _label: Label = null
	var _key: String = ""

	func _ready() -> void:
		_label = Label.new()
		_label.add_theme_font_override("font", _A._font_small())
		_label.add_theme_font_size_override("font_size", 8)
		_label.add_theme_color_override("font_color", Color("f4ecd8"))
		_label.add_theme_color_override("font_outline_color", Color("0b0d12"))
		_label.add_theme_constant_override("outline_size", 3)
		_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_label.position = Vector2(14, -7)
		add_child(_label)

	# The use key's name for the keeper at the hatch.
	func _key_name() -> String:
		var pad: bool = false
		for k in _S.local_keepers():
			if ship.can_focus(k):
				pad = k.deviceId > 0
		if pad:
			return "A"
		for ev in InputMap.action_get_events("ui_select"):
			if ev is InputEventKey:
				var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
				var n: String = OS.get_keycode_string(code)
				if n != "":
					return n.to_upper().substr(0, 5)
		return "E"

	func _draw() -> void:
		var ph: String = ship.phase()
		var locked: bool = ph == "locked"
		_label.text = Endings.SHIP_LOCKED if locked else Endings.SHIP_BOARD
		_label.add_theme_color_override("font_color", Color("ffb0a8") if locked else Color("f4ecd8"))
		var nudge: float = ship._nudge
		position.x = ship.hatch_at.x + 14.0 + sin(nudge * 20.0) * 2.0 * nudge
		var f: FontFile = _A._font_small()
		if locked:
			# Just a padlock: trying the hatch says why (the keeper's line).
			_label.text = ""
			draw_arc(Vector2(4, -4), 3.0, PI, TAU, 8, ShipData.HATCH_LOCKED, 1.5)
			draw_rect(Rect2(0, -3, 8, 6), ShipData.HATCH_LOCKED)
			return
		# The key cap, the words, and under them the hold filling up.
		_key = _key_name()
		var w: float = maxf(9.0, f.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 4.0)
		var cap := Rect2(Vector2(0, -5), Vector2(w, 10))
		draw_rect(cap.grow(1.0), Color("0b0d12"))
		draw_rect(cap, Color("e8e0cc") if nudge <= 0.0 else Color("ffe9a8"))
		draw_rect(Rect2(cap.position + Vector2(0, cap.size.y - 2), Vector2(cap.size.x, 2)), Color("9a927e"))
		draw_string(f, Vector2(2.0, 3.0), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("1a1612"))
		_label.position = Vector2(w + 5.0, -7)
		var lw: float = f.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var bar := Rect2(Vector2(w + 5.0, 6.0), Vector2(lw, 2.0))
		draw_rect(bar.grow(1.0), Color(0, 0, 0, 0.55))
		if ship.hold_share > 0.0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * ship.hold_share, bar.size.y)), ShipData.HATCH_FOCUS)


# Dust on the ground (landing, lift-off) and the boarding keeper's shadow
# running up the tube.
class _Fx extends Node2D:
	var ship

	func _draw() -> void:
		for d in ship._dust:
			var a: float = clampf(d[2] / d[3], 0.0, 1.0)
			var r: float = d[4] * (1.6 - 0.6 * a)
			draw_circle(d[0].round(), round(r), Color(0.36, 0.30, 0.36, 0.5 * a))
			draw_circle((d[0] + Vector2(-r * 0.3, -r * 0.3)).round(), round(r * 0.6), Color(0.58, 0.50, 0.56, 0.4 * a))
		if ship.mode == "lifting" and ship._lift_t < ship._walk_s:
			var door: Vector2 = to_local(ship.carrier.to_global(ShipArt.DOOR))
			for u: float in ship.tube_shadows():
				var p: Vector2 = ship.hatch_at.lerp(door, u) + Vector2(0, 3)
				draw_rect(Rect2(p + Vector2(-3, -9), Vector2(6, 12)), Color(0.05, 0.06, 0.09, 0.9))


# The far sea where the far coil pulls the ship under (#415), in this node's
# space at the far ship's size: lava thrown up off the hull as it goes in, a
# glow on the horizon round it, then a few bubbles. Drawn over the far ship,
# under the backdrop's front layer. Ticked by the ship while it pulls.
class _FarSplash extends Node2D:
	const COLS: Array = [Color("ffe27a"), Color("ffb43a"), Color("ff7a22"), Color("e0461a")]
	var at := Vector2.ZERO           # the horizon under the far ship
	var drops: Array = []            # [pos, vel, life, max, size, col]
	var pops: Array = []             # [pos, life, max]
	var glow: float = 0.0
	var last_under: float = -INF
	var emit_acc: float = 0.0
	var pop_acc: float = 0.0
	var rng := RandomNumberGenerator.new()

	func start(p: Vector2) -> void:
		at = p
		rng.seed = hash([Level.levelSeed, "farsplash"])
		drops.clear()
		pops.clear()
		glow = 0.0
		last_under = -INF
		visible = true

	func stop() -> void:
		visible = false
		drops.clear()
		pops.clear()

	# `under`: how far the hull's belly is under the horizon (px, < 0 above).
	func tick(delta: float, under: float, t: float) -> void:
		var speed: float = 0.0 if last_under == -INF else (under - last_under) / maxf(delta, 0.001)
		last_under = under
		var hull: float = ShipData.PULL_HULL_PX
		# The hull going in: lava thrown up, as much as it goes in fast.
		if under > -1.0 and under < hull and speed > 0.0:
			emit_acc += delta * ShipData.SPLASH_RATE * clampf(speed / 30.0, 0.4, 1.6)
			glow = minf(1.0, glow + delta * 4.0)
		else:
			glow = maxf(0.0, glow - delta * 1.1)
		while emit_acc >= 1.0:
			emit_acc -= 1.0
			var big: bool = rng.randf() < 0.2
			var life: float = rng.randf_range(0.45, 0.9)
			var x: float = rng.randf_range(-ShipData.SPLASH_HALF_W, ShipData.SPLASH_HALF_W * 0.9)
			# Higher in the middle, where the hull goes in deepest.
			var up: float = rng.randf_range(18.0, 46.0) * (1.25 - 0.6 * absf(x) / ShipData.SPLASH_HALF_W)
			drops.append([at + Vector2(x, 0.0), Vector2(rng.randf_range(-10.0, 10.0) + x * 0.25, -up), life, life, 2.0 if big else 1.0, COLS[rng.randi() % COLS.size()]])
		# Under: a few bubbles where it went in.
		if under >= hull:
			pop_acc += delta * 7.0 * maxf(0.0, 1.0 - (under - hull) / 40.0)
			while pop_acc >= 1.0:
				pop_acc -= 1.0
				pops.append([at + Vector2(rng.randf_range(-ShipData.SPLASH_HALF_W * 0.7, ShipData.SPLASH_HALF_W * 0.7), 0.0), 0.5, 0.5])
		for i in range(drops.size() - 1, -1, -1):
			var d: Array = drops[i]
			d[2] -= delta
			d[1].y += 130.0 * delta
			d[0] += d[1] * delta
			if d[2] <= 0.0 or (d[0].y > at.y and d[1].y > 0.0):
				drops.remove_at(i)
		for i in range(pops.size() - 1, -1, -1):
			pops[i][1] -= delta
			if pops[i][1] <= 0.0:
				pops.remove_at(i)
		queue_redraw()

	func _draw() -> void:
		if glow > 0.0:
			# The sea lit where it goes in: a warm glow on the horizon, hot in the middle.
			for l in [[ShipData.SPLASH_HALF_W * 1.25, 0.14, Color(1.0, 0.42, 0.10)], [ShipData.SPLASH_HALF_W * 0.85, 0.2, Color(1.0, 0.58, 0.16)], [ShipData.SPLASH_HALF_W * 0.45, 0.3, Color(1.0, 0.78, 0.3)]]:
				draw_set_transform(at, 0.0, Vector2(1.0, 0.2))
				draw_circle(Vector2.ZERO, l[0], Color(l[2], l[1] * glow))
			draw_set_transform(Vector2.ZERO)
			var w: float = ShipData.SPLASH_HALF_W * 0.7 * glow
			draw_rect(Rect2((at + Vector2(-w, -1.0)).round(), Vector2(round(w * 2.0), 1.0)), Color(1.0, 0.82, 0.4, 0.55 * glow))
		for d in drops:
			var a: float = clampf(d[2] / d[3] * 2.0, 0.0, 1.0)
			draw_rect(Rect2(Vector2(d[0]).round(), Vector2(d[4], d[4])), Color(d[5], a))
		for p in pops:
			var u: float = 1.0 - p[1] / p[2]
			draw_arc(Vector2(p[0]).round() + Vector2(0, -1), 1.0 + 2.0 * u, PI, TAU, 8, Color(1.0, 0.75, 0.3, 0.8 * (1.0 - u)), 1.0)
