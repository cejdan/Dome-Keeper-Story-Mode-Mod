extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t406_breach.gd"

# #406: slot 106 (saved by `t406_breach -Extra "--save"` in the boarding
# window) in a fresh process. The lava is at the surface, the ground shows
# broken at once (nothing heaves), the beat doesn't play again, and a fresh
# window opens once play can go on; nobody boards: the wreck and the loss.


func boot() -> Dictionary:
	return {"load": SAVE_SLOT}


func run(h) -> void:
	if not await setup(h, false):
		return
	h.check("loaded in the window: state window, at the surface", str(Data.ofOr(_RisingLava.STATE_KEY, "")) == "window" and is_equal_approx(rise.row, float(Flood.SURFACE_ROW)), [Data.ofOr(_RisingLava.STATE_KEY, ""), rise.row])
	var ok: bool = await h.until(func(): return _SurfaceBreach.phase_now() == "window", 10.0)
	var br = _SurfaceBreach.find()
	h.check("a fresh window opens, the ground already broken (not live), no beat", ok and br != null and br.window_t < 3.0 and _SurfaceBreach.events.any(func(e): return e["what"] == "begin" and not e["live"]) and not _SurfaceBreach.events.any(func(e): return e["what"] == "beat"), [_SurfaceBreach.events, br.window_t if br != null else -1])
	await h.wait(1.0)
	await h.shot("reloaded_window")
	var ship = _Ship.find()
	h.check("the ship can be boarded", _Ship.phase() == "escape", _Ship.phase())
	var lost: bool = await h.until(func(): return _RisingLava.state() == "surfaced", BR.WINDOW_S + 2.0)
	await h.wait(3.0)
	await h.shot("reloaded_wreck")
	h.check("nobody boarded: too late, the lava takes the ship", lost and Level.mode.too_late_shown == ["surface"] and ship.mode in ["wreck", "wrecked"], [Level.mode.too_late_shown, ship.mode])
