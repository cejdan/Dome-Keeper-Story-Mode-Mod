extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t369_rise.gd"

# #404: the rising lava's warning shake, measured. Huge map, seed 12345, the
# Engineer; the chains broken quietly. The keeper stands in a small dug room
# (row 60); the rise starts far below it (the start shake), then the level is
# held (speed 0) at set distances below the keeper and the camera's shake
# offset (world px, and screen px through the zoom) is sampled every frame for
# a few seconds at each: rms (the steady tremor) and max (jolts included).
# Far (60 rows: past FAR_ROWS, closeness 0), mid (30 and 17 rows) and near
# (6 rows, closeness 1). Then the near one again with the game's screen-shake
# option at 0 (must not move) and at 0.5 (about half). Bursts at far and near.

const ROOM_A := Vector2i(10, 58)
const ROOM_B := Vector2i(15, 60)
const STAND := Vector2i(12, 60)
const WINDOW_S := 4.0


func boot() -> Dictionary:
	return {"seed": 12345, "free": true}


func run(h) -> void:
	if not await setup(h):
		return
	var k = h.keeper()
	await dig_clean(h, ROOM_A, ROOM_B)
	await place(h, k, STAND)
	h.snap_camera(k)
	await h.wait(1.0)
	var cam = Level.viewports.getPlayerCam(k.playerId)
	h.note("options", {"shakeIntensity": Options.shakeIntensity, "zoom": cam.zoom.x})
	var ky: float = (k.global_position.y - row_y(0.0)) / 24.0  # the keeper's row
	# The start: the lava 75 rows below, rising (the live start shake).
	rise.dev_start(ky + 75.0)
	var st: Dictionary = await sample(h, cam, 1.5)
	h.note("start (75 rows below, first 1.5 s)", st)
	rise.speed_px = 0.0
	var out: Dictionary = {"start": st}
	for d in [60.0, 30.0, 17.0, 6.0]:
		rise.dev_set_row(ky + d)
		await h.wait(0.6)
		cool(h)
		var s: Dictionary = await sample(h, cam, WINDOW_S)
		s["closeness"] = rise.closeness.get(k.playerId, 0.0)
		s["rows_below"] = snappedf(rows_below(k), 0.1)
		h.note("held %d rows below" % int(d), s)
		out[str(int(d))] = s
		if d == 60.0:
			await h.burst("far_shake", 12, 2)
		if d == 6.0:
			await h.burst("near_shake", 16, 2)
			await h.shot("near")
	h.check("far (past FAR_ROWS) still shakes a little", float(out["60"]["rms_screen"]) > 0.0, out["60"])
	h.check("the shake grows as the lava comes closer", float(out["60"]["rms_screen"]) < float(out["30"]["rms_screen"]) and float(out["30"]["rms_screen"]) < float(out["6"]["rms_screen"]), out)
	# The game's screen-shake option.
	var keep: float = Options.shakeIntensity
	Options.shakeIntensity = 0.0
	await h.wait(0.5)
	var off: Dictionary = await sample(h, cam, 2.5)
	h.note("near, shake option 0", off)
	Options.shakeIntensity = 0.5
	await h.wait(0.5)
	var half: Dictionary = await sample(h, cam, WINDOW_S)
	h.note("near, shake option 0.5", half)
	Options.shakeIntensity = keep
	h.check("screen shake 0: the camera doesn't move", float(off["max_world"]) < 0.01, off)
	h.check("screen shake 0.5: less than at 1", float(half["rms_screen"]) < float(out["6"]["rms_screen"]), [half, out["6"]])
	h.note("summary", out)


func sample(h, cam, secs: float) -> Dictionary:
	var n: int = 0
	var sum2: float = 0.0
	var mx: float = 0.0
	var t0: float = h.now()
	while h.now() - t0 < secs:
		await h.frames(1)
		cool(h)
		var a: float = (cam.offset - cam.baseOffset).length()
		sum2 += a * a
		mx = maxf(mx, a)
		n += 1
	var rms: float = sqrt(sum2 / maxf(1.0, float(n)))
	var z: float = cam.zoom.x
	return {"frames": n, "rms_world": snappedf(rms, 0.01), "max_world": snappedf(mx, 0.01),
		"rms_screen": snappedf(rms * z, 0.01), "max_screen": snappedf(mx * z, 0.01), "zoom": snappedf(z, 0.01)}
