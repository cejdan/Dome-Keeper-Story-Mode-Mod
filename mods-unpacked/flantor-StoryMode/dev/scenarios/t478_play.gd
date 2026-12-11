extends RefCounted

# Plays the pact's ending (#478) by real input, for the t478_* scenarios: walks
# and sings where the scenes want it, holds to skip them when `skip` lists
# them (a Dictionary: so many seconds in), shoots every `every` seconds of a
# scene. `nag` is called every few seconds (other players' keys). Returns the
# steps seen. `watch` is the same for a player who doesn't lead. The
# landing (at the mine again) can't be skipped.

const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")


static func watch(h, every: float, nag: Callable = Callable()) -> Dictionary:
	return await play(h, every, [], 900.0, false, nag)


static func play(h, every: float = 4.0, skip = [], timeout: float = 900.0, lead: bool = true, nag: Callable = Callable()) -> Dictionary:
	var out: Dictionary = {"scenes": [], "marks": {}, "hints": [], "worst_ms": {}, "sung": [], "pups": 0, "riders": 0, "walkers": 0, "settlers": 0, "music": [], "well_x": 0.0}
	var ok: bool = await h.until(func(): return PactDirector.find() != null and PactDirector.find().journey != null, 15.0)
	if not ok:
		return out
	var d = PactDirector.find()
	var jn = d.journey
	var right: bool = false
	var held: bool = false
	var next: float = 0.0
	var name_: String = ""
	var sc = null
	var nag_at: float = 5.0
	var begun: int = Time.get_ticks_msec()
	while is_instance_valid(jn) and d.state != "done" and Time.get_ticks_msec() - begun < timeout * 1000.0:
		await h.frames(1)
		if jn.scene == null or not is_instance_valid(jn.scene):
			continue
		if jn.scene_name != name_:
			name_ = jn.scene_name
			sc = jn.scene
			next = 0.6
			out["scenes"].append(name_)
			out["marks"][name_] = sc.marks
			if name_ == "city":
				out["sung"] = sc.sung
			if name_ == "landing":
				next = 1.9
			if held:
				h.up("ui_select")
				held = false
		if name_ == "parley" and is_instance_valid(sc):
			out["pups"] = sc.pups.size()
		if jn.hint != "" and jn.hint not in out["hints"]:
			out["hints"].append(jn.hint)
		if sc == null or not is_instance_valid(sc):
			continue
		match name_:
			"flight":
				out["riders"] = sc.riders.size()
			"city":
				out["walkers"] = sc.team.size()
				out["well_x"] = sc.kx
			"home":
				out["settlers"] = sc.team.size()
		if nag.is_valid() and (Time.get_ticks_msec() - begun) / 1000.0 > nag_at:
			nag_at += 5.0
			await nag.call()
			if sc == null or not is_instance_valid(sc):
				continue
		if is_instance_valid(sc) and sc.t >= next:
			next = sc.t + (minf(every, 0.5) if name_ in ["landing", "fall"] else every)
			await h.shot("%s_%05.1f" % [name_, sc.t])
		if not lead or not is_instance_valid(sc):
			continue
		var want_hold: bool = name_ in skip and sc.t > (float(skip[name_]) if skip is Dictionary else 1.0)
		if want_hold != held:
			held = want_hold
			if held:
				h.down("ui_select")
			else:
				h.up("ui_select")
		var want: bool = name_ == "city" and sc.walking()
		if want != right:
			right = want
			if right:
				h.down("ui_right")
			else:
				h.up("ui_right")
		if name_ == "city" and sc.wants_tap() and sc.answer_t < 0.0 and sc.since_note > 0.55 and not held:
			await h.press("ui_select")
	if held:
		h.up("ui_select")
	if right:
		h.up("ui_right")
	if is_instance_valid(d) and d.music != null:
		out["music"] = d.music.log_.duplicate()
	out["shown"] = jn.shown.map(func(l): return l[2]) if is_instance_valid(jn) else []
	return out
