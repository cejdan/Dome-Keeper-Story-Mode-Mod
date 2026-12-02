extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t367_cutscene.gd"

# #401: the last-chain cutscene's set-down stays in view from any chain.
# Huge map, seed 12345, the Engineer. Nine chains break quietly; the last one
# is the deepest anchor (`-Extra "--last=shallow"`: the shallowest) and breaks
# by the real tile path with the keeper beside it. Every frame from the
# break-out to the coil's release the scenario measures the view each camera
# really shows (its screen centre and zoom) against where the ship and the
# hole are: the hole and the burst's peak in view from the crack on, the whole
# ship in view from the carry on, and the camera settled on the dome shot
# when the ground cracks. Bursts over the rise, the crack, the break-out, the
# carry and the set-down. No save. Closer than EDGE_PX to the view's edge, or
# the hole under the HUD's corner, counts as cut off. Run it at 16:9
# (`-Res 1600x900`; the harness window at 1920x1080 loses its title bar's
# height and comes out wider) and at other shapes (`-Res 1280x800`).
# `--wide` adds two zoomed-out shots of the surface round the dome shot.

const EDGE_PX := 8.0              # world px: closer to the view's edge counts as cut off
const HUD_W := 0.23               # the HUD's corner, a share of the view (bottom left)
const HUD_H := 0.1

var worst: Dictionary = {}        # step -> worst share of the ship out of view (or the hole under the HUD)
var cam_at_crack: Dictionary = {}
var max_dt: Dictionary = {}       # step -> the longest frame (s)
var ship_span := Rect2()          # the ship's box from the burst to the release, from the shot's middle
var _mon_on: bool = false
var _mon_k = null


func pick_last() -> String:
	return "shallow" if _Story.user_arg("last", "") == "shallow" else "deep"


# Every chain but the deepest (or the shallowest) quietly; returns that one.
func break_all_but_last(h) -> Dictionary:
	var list: Array = anchors.anchors.duplicate()
	var deep: bool = pick_last() == "deep"
	list.sort_custom(func(x, y): return x["centre"].y < y["centre"].y if deep else x["centre"].y > y["centre"].y)
	var last: Dictionary = list.pop_back()
	for a in list:
		anchors.dev_break(a["id"], false)
	await h.wait(1.0)
	h.note("the last chain", {"which": pick_last(), "id": last["id"], "centre": last["centre"], "all_y": anchors.anchors.map(func(a): return a["centre"].y)})
	return last


func _view_of(cam) -> Rect2:
	var vs: Vector2 = cam.get_viewport_rect().size / cam.zoom
	return Rect2(cam.get_screen_center_position() - vs * 0.5, vs)


func _ship_pts() -> Array:
	var r: Rect2 = ShipArt.BODY_RECT
	r = r.expand(Vector2(r.position.x, ShipArt.FOOT_Y))
	r = r.expand(Vector2(ShipArt.VISOR[3].x, 0))
	return [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)].map(func(p): return ship.carrier.to_global(p))


# The share of `pts`' box out of `view` (0 = all in).
static func _out_share(view: Rect2, pts: Array) -> float:
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var area: float = maxf(box.get_area(), 1.0)
	var inside: Rect2 = box.intersection(view)
	return 1.0 - (inside.get_area() / area if box.intersects(view) else 0.0)


func _monitor() -> void:
	if not _mon_on or cut == null or not is_instance_valid(cut):
		return
	var cam = Level.viewports.getPlayerCam(_mon_k.playerId) if Level.viewports != null else null
	if cam == null:
		return
	var full: Rect2 = _view_of(cam)
	var view: Rect2 = full.grow(-EDGE_PX)
	# The HUD's corner (bottom left): what is under it is hidden too.
	var hud := Rect2(full.position.x, full.end.y - full.size.y * HUD_H, full.size.x * HUD_W, full.size.y * HUD_H)
	var s: String = cut.step
	max_dt[s] = snappedf(maxf(float(max_dt.get(s, 0.0)), cut.get_process_delta_time()), 0.001)
	if s == "crack" and cam_at_crack.is_empty():
		cam_at_crack = {"centre_off": cam.get_screen_center_position() - cut.shot_of(cam),"zoom": cam.zoom.x, "shot_zoom": cut._shot_zoom(cam), "total": cut.total}
	var out: float = -1.0
	var hole_pts: Array = [cut._hole + Vector2(-50, -8), cut._hole + Vector2(50, 0)]
	match s:
		"crack", "burst":
			var peak: Vector2 = cut._hole + Cut.PEAK
			out = maxf(_out_share(view, hole_pts + [peak + Vector2(-90, -60), peak + Vector2(90, 40)]), 1.0 - _out_share(hud, hole_pts))
		"carry", "set", "mend", "release":
			out = maxf(_out_share(view, _ship_pts()), 1.0 - _out_share(hud, hole_pts))
	if s in ["burst", "carry", "set", "mend", "release"]:
		for p in _ship_pts():
			var rel: Vector2 = p - cut._shot_c
			ship_span = Rect2(rel, Vector2.ZERO) if ship_span.size == Vector2.ZERO and ship_span.position == Vector2.ZERO else ship_span.expand(rel)
	if out >= 0.0:
		worst[s] = maxf(float(worst.get(s, 0.0)), out)


func run(h) -> void:
	if not await setup(h):
		return
	ship = _Ship.find()
	cut = _LastChain.find()
	if not h.check("the run has a ship and the cutscene", ship != null and cut != null, [ship, cut]):
		return
	cut.step_changed.connect(func(s): steps_seen.append([s, snappedf(cut.total, 0.01)]))
	var k = h.keeper()
	_mon_k = k
	await reveal_ocean(h)
	var last: Dictionary = await break_all_but_last(h)
	var spot: Dictionary = stand_by(last)
	await h.teleport_tile(spot["cell"])
	cool(h)
	await h.wait(1.0)
	await h.shot("before_last_chain_%s" % pick_last())
	h.get_tree().process_frame.connect(_monitor)
	_mon_on = true
	anchors.dev_break(last["id"], true)
	var started: bool = await h.until(func(): return cut.step == "hold", 3.0)
	h.check("the last chain starts the cutscene", started, cut.step)
	await h.until(func(): return cut.step == "rise", 6.0)
	await h.burst("rise", 12, 10)
	await h.until(func(): return cut.step == "crack", 10.0)
	await h.burst("crack", 6, 8)
	await h.until(func(): return cut.step == "burst", 4.0)
	await h.burst("burst", 8, 3)
	await h.until(func(): return cut.step == "carry", 4.0)
	await h.burst("carry", 10, 6)
	await h.until(func(): return cut.step == "set", 4.0)
	await h.burst("set_down", 6, 4)
	await h.until(func(): return cut.step == "release", 4.0)
	await h.wait(0.8)
	await h.shot("release")
	await h.until(func(): return cut.step == "dock", 4.0)
	_mon_on = false
	var dist: float = 0.0
	for pid in cut._cams:
		dist = maxf(dist, cut._cams[pid]["hold_end"].distance_to(cut._shot_c))
	h.note("the camera", {"rise_s": cut._rise_s, "rise_px": dist, "at_crack": cam_at_crack, "worst_out": worst, "max_frame_s": max_dt,
		"view": _view_of(Level.viewports.getPlayerCam(k.playerId)).size, "hole_off": cut._hole - cut._shot_c, "spot_off": cut._spot - cut._shot_c, "ship_span": ship_span, "steps": steps_seen})
	var settled: bool = not cam_at_crack.is_empty() and cam_at_crack["centre_off"].length() < 24.0 and absf(cam_at_crack["zoom"] - cam_at_crack["shot_zoom"]) < 0.05 * cam_at_crack["shot_zoom"]
	h.check("the camera is on the dome shot when the ground cracks", settled, cam_at_crack)
	h.check("the hole and the break-out in view", float(worst.get("crack", 1.0)) < 0.02 and float(worst.get("burst", 1.0)) < 0.02, worst)
	h.check("the whole ship in view from the carry to the release", ["carry", "set", "mend", "release"].all(func(s): return worst.has(s) and float(worst[s]) < 0.02), worst)
	# The rest as usual: the beat (muted here) and back.
	var done: bool = await h.until(func(): return cut.step == "done", 15.0)
	h.check("the cutscene ends", done, cut.step)
	h.note("cutscene length (frozen seconds)", {"total": cut.total, "steps": steps_seen})
	# `--wide`: the dome shot's surroundings, zoomed out (where the surface's backdrop ends).
	if _Story.has_user_arg("wide"):
		var cam = Level.viewports.getPlayerCam(k.playerId)
		cam.set_process(false)
		for z in [1.0, 1.6]:
			cam.global_position = cut.shot_of(cam)
			cam.zoom = Vector2(z, z)
			await h.wait(0.3)
			h.note("wide view", {"zoom": z, "view": _view_of(cam), "shot_c": cut._shot_c, "dome_x": Level.getDome("team1").global_position.x})
			await h.shot("wide_z%s" % str(z))
		cam.set_process(true)
