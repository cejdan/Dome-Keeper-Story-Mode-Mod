extends Node2D

# One climbable tentacle made of moving bodies (#364, from the #359 test room).
# Used by the lava ocean's two tentacles (map/ocean_tentacles.gd) and the dev
# test room (dev/dev_tentacle_test.gd).
#
# A chain of AnimatableBody2D segments on the tile layer (layer 1): keepers
# stand on it and wall-slide on its sides, the Beastmaster's claws and the
# Infiltrator's hook and kunai hit it. No "destructable" meta, so nothing mines
# it. Each segment tapers joint to joint (a rect per piece left a ledge at
# every joint that stopped a walking keeper) with a round knuckle on its lower
# joint; the tip is a rounded knuckle (Pad), for wall jumps and claws.
# Grips on a moving body follow it through script extensions:
# extensions/content/keeper/keeper4/Tentacle.gd, Keeper4.gd and
# extensions/content/keeper/keeper3/Hook.gd look for the GRIP_META meta.
#
# The pose is a pure function of the wave clock `t` and the swing `share`
# (0..1 of `sweep` px at the tip), so every peer that has the same clock draws
# and collides with the same tentacle (map/ocean_tentacles.gd syncs it).
#
# The look (#371) is not the bodies': they draw nothing. One skin
# (map/tentacle_skin.gd) draws the whole tentacle as a continuous tube through
# the joints the bodies are posed on, its rounded tip included; pose() hands it
# the joints' new positions (one uniform upload), and the shader animates it.
#
# Each segment's angle off the rest line (`base_angle`) is
#   amp * share * ((0.25 + 0.75 f) sin(2t + phase - k i) + LEAN f sin(t/2 + 0.7 phase))
# for segment i at f = i / (n - 1) of the way up: a wave running from the base
# to the tip plus a slow lean. `amp` is fitted once (unit_amp) so the tip
# swings `sweep` px each way at share 1; envelope() gives every joint's reach,
# which the map generator keeps clear of rock.

const GRIP_META := "story_moving_grip"   # on every body here: grips follow it
const TentSkin = preload("res://mods-unpacked/flantor-StoryMode/map/tentacle_skin.gd")
const LEAN := 0.6
const SAMPLES := 96          # clock samples over one full cycle (4 pi) for the fit
const T := 24.0

var base: Vector2            # global: the root joint
var base_angle: float = -PI / 2.0
var count: int = 10          # segments under the pad
var seg_len: float = 24.0
var width0: float = 30.0
var width1: float = 16.0
var phase: float = 0.0
var wave_k: float = 0.55
var sweep: float = 96.0      # px the tip swings each way at share 1
var tempo: float = 1.0       # clock speed multiplier
var pad_width: float = 36.0
var pad_height: float = 12.0
var tip_level: float = 0.0   # 0: the pad follows the tip; 1: it stays level
var level_up := Vector2.UP   # "level" for the pad: its top faces this way
var ease_share: float = 0.12
var ease_speed: float = 0.5
# Global y of the lava's surface: the skin scorches under it.
var lava_y: float = INF:
	set(v):
		lava_y = v
		if skin != null:
			skin.set_param("lava_y", v if v != INF else 1e9)
# How far the tentacle is out of its root (#370): 1 all of it; less pushes the
# whole chain back along the root's direction into the wall or floor it grows
# from, and hides (and stops colliding) every segment still inside. The maze
# bursts out with it; the ocean's two great tentacles slump with it.
var extend: float = 1.0
var _hidden: int = 0         # segments hidden (pad last), as last posed
# Collision only where it is needed (#370, the maze's long tentacles): with
# `collide_rects` set (global Rect2s round the keepers this instance moves),
# a body outside all of them still moves and draws but its shapes are off,
# which keeps it out of the physics broadphase. Empty: every body collides.
var collide_rects: Array = []
var collide_filter: bool = false

var share: float = 0.0       # swing now, 0..1 of `sweep`
var speed: float = 1.0       # wave speed now (clock units a second, before tempo)
var target_share: float = 0.0
var target_speed: float = 1.0
var t: float = 0.0           # the wave clock
var active: bool = true      # false: the pose holds (nobody near, nothing on screen)
var amp: float = 0.0         # radians at share 1 (fitted)
var segments: Array = []
var pad = null
var skin = null              # map/tentacle_skin.gd: the look
var poses: int = 0           # poses done (cost accounting)
var pose_us: int = 0         # microseconds spent posing, in all

var _ang := PackedFloat32Array()
var _pad_x := PackedFloat32Array()   # the skin's joints past the tip, px along the tip
var _jp := PackedVector2Array()      # the skin's joints, this node's space
var _back: float = -1.0


func _ready() -> void:
	process_physics_priority = -10   # before the keepers and their grips
	amp = unit_amp(count, seg_len, sweep, wave_k)
	_ang.resize(count)
	for i in count:
		var s := Segment.new()
		var f0: float = float(i) / float(count)
		var f1: float = float(i + 1) / float(count)
		s.w_root = lerpf(width0, width1, f0)
		s.w_tip = lerpf(width0, width1, f1)
		s.width = (s.w_root + s.w_tip) * 0.5
		s.length = seg_len
		s.index = i
		s.name = "Seg%d" % i
		add_child(s)
		segments.append(s)
	pad = Pad.new()
	pad.name = "Pad"
	pad.w_root = width1
	pad.width = pad_width
	pad.height = pad_height
	add_child(pad)
	_make_skin()
	pose()


# The skin: a joint at every segment joint, then a few round the tip's dome.
# The dome is as wide as the body at the tip (#430): it used to swell out to
# pad_width past a neck, a flared head that read as phallic. The pad's
# collision keeps pad_width; the end is still pad_height past the last joint.
func _make_skin() -> void:
	skin = TentSkin.new()
	skin.name = "Skin"
	add_child(skin)
	move_child(skin, 0)
	var r: float = minf(width1, pad_width) * 0.5
	var cx: float = maxf(0.0, pad_height - r)
	var hws := PackedFloat32Array()
	var ss := PackedFloat32Array()
	for i in count + 1:
		hws.append(lerpf(width0, width1, float(i) / float(count)) * 0.5)
		ss.append(float(i) * seg_len)
	_pad_x.clear()
	var tip_s: float = float(count) * seg_len
	if cx >= 1.0:
		_pad_x.append(cx)
		hws.append(r)
		ss.append(tip_s + cx)
	for deg in [24.0, 44.0, 60.0, 72.0, 81.0, 87.0, 90.0]:
		var th: float = deg_to_rad(deg)
		_pad_x.append(cx + r * sin(th))
		hws.append(r * cos(th) if deg < 90.0 else 0.0)
		ss.append(tip_s + cx + r * sin(th))
	skin.set_profile(hws, ss)
	_jp.resize(count + 1 + _pad_x.size())
	skin.set_param("seed", phase)
	skin.set_param("swell_px", clampf(width0 * 0.05, 1.0, 2.5))
	skin.set_param("swell_len", clampf(seg_len * float(count) * 0.35, 90.0, 260.0))
	# No swell on the dome or just before it (#430): a bulge there reads as a head.
	skin.set_param("swell_tip", (pad_height + seg_len) if count > 0 else 0.0)
	skin.set_param("soak_px", T * 1.5)
	skin.set_param("lava_y", lava_y if lava_y != INF else 1e9)
	# Suckers on the underside of a tentacle out of a wall; on a standing one,
	# the side facing the map's middle.
	var dir := Vector2.from_angle(base_angle)
	var side: float = 1.0
	if absf(dir.x) > 0.6:
		side = signf(dir.x)
	else:
		side = 1.0 if base.x < 0.0 else -1.0
	skin.set_param("sucker_side", side)
	# Off every view (its whole reach), it isn't drawn.
	var length: float = seg_len * float(count) + pad_height
	var reach := Rect2(base, Vector2.ZERO).expand(base + dir * length).expand(base - dir * length).grow(sweep * 1.3 + width0 + pad_width + 16.0)
	skin.set_cull(global_transform.affine_inverse() * reach)


func _physics_process(delta: float) -> void:
	# A story beat or the pause menu holds the keepers: hold still with them.
	if GameWorld.paused:
		return
	share = move_toward(share, target_share, delta * ease_share)
	speed = move_toward(speed, target_speed, delta * ease_speed)
	t += delta * speed * tempo
	if active:
		pose()


# Sets the swing at once (a run's start or a load: no easing in).
func snap_to_target() -> void:
	share = target_share
	speed = target_speed


func pose() -> void:
	var n: int = segments.size()
	if n == 0:
		return
	var us0: int = Time.get_ticks_usec()
	poses += 1
	angles(n, t, phase, amp * share, wave_k, _ang)
	var back: float = (1.0 - clampf(extend, 0.0, 1.0)) * (seg_len * float(n) + pad_height)
	var pos: Vector2 = base - Vector2.from_angle(base_angle) * back
	var inv: Transform2D = global_transform.affine_inverse()
	_jp[0] = inv * pos
	var a: float = base_angle
	var hidden: int = 0
	for i in n:
		a = base_angle + _ang[i]
		var dir := Vector2.from_angle(a)
		var s = segments[i]
		s.global_transform = Transform2D(a, pos + dir * seg_len * 0.5)
		pos += dir * seg_len
		_jp[i + 1] = inv * pos
		if back > 0.0 and float(i + 1) * seg_len < back + 4.0:
			hidden = i + 1
	# The pad: on the tip joint, turned back toward level by tip_level.
	var up_a: float = level_up.angle()
	var pa: float = lerp_angle(a, up_a, tip_level)
	pad.global_transform = Transform2D(pa, pos)
	var pdir := Vector2.from_angle(pa)
	for k in _pad_x.size():
		_jp[n + 1 + k] = inv * (pos + pdir * _pad_x[k])
	skin.set_points(_jp)
	if back != _back:
		_back = back
		skin.set_param("back", back - 0.5 if back > 0.0 else -1.0)
	if back > 0.0 and float(n) * seg_len + pad_height < back + 4.0:
		hidden = n + 1
	if hidden != _hidden:
		_hidden = hidden
		for i in n + 1:
			var b = segments[i] if i < n else pad
			var show: bool = i >= hidden
			b.visible = show
			b.collision_layer = 1 if show else 0
	if collide_filter:
		for i in n + 1:
			var b = segments[i] if i < n else pad
			var want: bool = false
			for r: Rect2 in collide_rects:
				if r.has_point(b.global_position):
					want = true
					break
			b.set_colliding(want)
	pose_us += Time.get_ticks_usec() - us0


# Every body collides again (the filter off).
func collide_all() -> void:
	collide_filter = false
	for b in bodies():
		b.set_colliding(true)


# Where every body (segments, then the pad) would be for clock `tt` and swing
# `sh`, global, without moving anything (checks and the map generator's
# tests; pose() itself moves the bodies, and only takes in a physics frame:
# they sync to physics).
func transforms_at(tt: float, sh: float) -> Array:
	var n: int = segments.size()
	var ang := PackedFloat32Array()
	ang.resize(n)
	angles(n, tt, phase, amp * sh, wave_k, ang)
	var out: Array = []
	var back: float = (1.0 - clampf(extend, 0.0, 1.0)) * (seg_len * float(n) + pad_height)
	var pos: Vector2 = base - Vector2.from_angle(base_angle) * back
	var a: float = base_angle
	for i in n:
		a = base_angle + ang[i]
		var dir := Vector2.from_angle(a)
		out.append(Transform2D(a, pos + dir * seg_len * 0.5))
		pos += dir * seg_len
	out.append(Transform2D(lerp_angle(a, level_up.angle(), tip_level), pos))
	return out


# The tip joint (under the pad) and the pad's top middle, global.
func tip() -> Vector2:
	return pad.global_position if pad != null else base


func pad_top() -> Vector2:
	return pad.global_transform * Vector2(pad_height, 0.0)


# The pad's top middle by the rig's clock now, whether or not it has posed
# (it holds still while nobody is near).
func pad_top_now() -> Vector2:
	return transforms_at(t, share).back() * Vector2(pad_height, 0.0)


# The pad top's tilt off level, radians (0 = flat).
func pad_tilt() -> float:
	return absf(angle_difference(pad.global_rotation, level_up.angle()))


# Every body of this tentacle (segments and pad).
func bodies() -> Array:
	var out: Array = segments.duplicate()
	if pad != null:
		out.append(pad)
	return out


# ---------------------------------------------------------------- the math

# Each segment's angle off the rest line for clock `t` (radians).
static func angles(n: int, t: float, phase: float, a: float, k: float, out: PackedFloat32Array) -> void:
	var lean: float = a * LEAN * sin(0.5 * t + 0.7 * phase)
	var d: float = maxf(1.0, float(n - 1))
	for i in n:
		var f: float = float(i) / d
		out[i] = a * (0.25 + 0.75 * f) * sin(2.0 * t + phase - k * float(i)) + lean * f


# Each joint's offset across the rest line (px) for angles `ang`; joint 0 is
# the base, joint n the tip.
static func _offsets(ang: PackedFloat32Array, seg_len: float, out: PackedFloat32Array) -> void:
	var x: float = 0.0
	out[0] = 0.0
	for i in ang.size():
		x += sin(ang[i]) * seg_len
		out[i + 1] = x


static var _unit_cache: Dictionary = {}

# The `amp` that swings the tip `sweep` px each way at share 1, fitted in the
# small-angle range (where the swing is linear in amp) over a full cycle.
# Real swings at share 1 come out a little under `sweep` (sin < angle).
static func unit_amp(n: int, seg_len: float, sweep: float, k: float) -> float:
	var key := [n, snappedf(seg_len, 0.01), k]
	var per_px: float
	if _unit_cache.has(key):
		per_px = _unit_cache[key]
	else:
		var a_ref: float = 0.01
		var env: PackedFloat32Array = _envelope_raw(n, seg_len, k, a_ref)
		per_px = a_ref / maxf(0.001, env[n])
		_unit_cache[key] = per_px
	return per_px * sweep


# Each joint's farthest reach across the rest line (px) over a full cycle at
# share 1, joint 0 (base) to n (tip): the map generator keeps it clear of rock.
static func envelope(n: int, seg_len: float, sweep: float, k: float) -> PackedFloat32Array:
	return _envelope_raw(n, seg_len, k, unit_amp(n, seg_len, sweep, k))


static func _envelope_raw(n: int, seg_len: float, k: float, a: float) -> PackedFloat32Array:
	var env := PackedFloat32Array()
	env.resize(n + 1)
	var ang := PackedFloat32Array()
	ang.resize(n)
	var off := PackedFloat32Array()
	off.resize(n + 1)
	# Two phases (the rigs use their own): the lean and the wave line up
	# differently with each, and the reach takes the worse.
	for ph in [0.0, 1.7]:
		for s in SAMPLES:
			var tt: float = TAU * 2.0 * float(s) / float(SAMPLES)
			angles(n, tt, ph, a, k, ang)
			_offsets(ang, seg_len, off)
			for j in n + 1:
				env[j] = maxf(env[j], absf(off[j]))
	return env


# ---------------------------------------------------------------- the bodies

# The bodies draw nothing (the skin is the look, #371); they only collide.
class _Body extends AnimatableBody2D:
	var colliding: bool = true

	func set_colliding(on: bool) -> void:
		if on == colliding:
			return
		colliding = on
		# Off: no shapes in the broadphase; it still moves and draws. (Taking
		# the body out of the space, or off sync_to_physics, makes it snap to a
		# stale physics transform, the world's origin, when it comes back.)
		for c in get_children():
			if c is CollisionShape2D:
				c.set_deferred("disabled", not on)


class Segment extends _Body:
	var width: float = 24.0     # mean width, for callers
	var w_root: float = 24.0    # at the joint toward the base
	var w_tip: float = 24.0     # at the joint toward the tip
	var length: float = 24.0    # joint to joint: neighbours meet exactly
	var index: int = 0

	func _ready() -> void:
		sync_to_physics = true
		set_meta(GRIP_META, true)
		collision_layer = 1
		collision_mask = 0
		var shape := CollisionShape2D.new()
		var poly := ConvexPolygonShape2D.new()
		poly.points = _outline(0.0)
		shape.shape = poly
		add_child(shape)
		var knuckle := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = w_root * 0.5
		knuckle.shape = c
		knuckle.position = Vector2(-length * 0.5, 0)
		add_child(knuckle)

	func _outline(inset: float) -> PackedVector2Array:
		var hl: float = length * 0.5
		var a: float = w_root * 0.5 - inset
		var b: float = w_tip * 0.5 - inset
		return PackedVector2Array([Vector2(-hl, -a), Vector2(hl, -b), Vector2(hl, b), Vector2(-hl, a)])


# The tip: a rounded knuckle, a little wider than the last segment, that ends
# the tentacle in a blunt dome (#364 review: the flat club was an
# overcorrection; the tentacles are for wall jumps and the Beastmaster's
# claws, not for standing on). Local +x points out of the tentacle; the dome's
# end is at x = height, `width` across at its widest. Kept as `Pad` (and
# pad_top() etc.) so callers keep working: "pad top" is the dome's end.
class Pad extends _Body:
	var w_root: float = 16.0
	var width: float = 28.0
	var height: float = 18.0

	func _ready() -> void:
		sync_to_physics = true
		set_meta(GRIP_META, true)
		collision_layer = 1
		collision_mask = 0
		var shape := CollisionShape2D.new()
		var poly := ConvexPolygonShape2D.new()
		poly.points = outline(0.0)
		shape.shape = poly
		add_child(shape)
		# A knuckle on the joint under it, like every segment.
		var knuckle := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = w_root * 0.5
		knuckle.shape = c
		add_child(knuckle)

	# Neck at the joint (x 0, as wide as the last segment's tip), swelling to
	# `width` and closing in a half circle whose end is at x = height.
	func outline(inset: float) -> PackedVector2Array:
		var r: float = maxf(2.0, width * 0.5 - inset)
		var hn: float = minf(r, w_root * 0.5 - inset)
		var cx: float = maxf(0.0, height - inset - r)
		var out := PackedVector2Array([Vector2(-2.0 + inset, -hn)])
		var steps: int = 10
		for i in steps + 1:
			var a: float = -PI / 2.0 + PI * float(i) / float(steps)
			out.append(Vector2(cx + cos(a) * r, sin(a) * r))
		out.append(Vector2(-2.0 + inset, hn))
		return out
