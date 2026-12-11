extends RefCounted

# Plays the pact's ending (#478) by real input, for the t478_* scenarios: walks
# and sings where the scenes want it, holds to skip them when `skip` lists
# them, shoots every `every` seconds of a scene. Returns the steps seen.

const PactDirector = preload("res://mods-unpacked/flantor-StoryMode/pact/pact_director.gd")


static func play(h, every: float = 4.0, skip: Array = [], timeout: float = 900.0) -> Dictionary:
	var out: Dictionary = {"scenes": [], "marks": {}, "hints": [], "worst_ms": {}}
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
			if held:
				h.up("ui_select")
				held = false
		if jn.hint != "" and jn.hint not in out["hints"]:
			out["hints"].append(jn.hint)
		if sc == null or not is_instance_valid(sc):
			continue
		var want_hold: bool = (name_ in skip and sc.t > 1.0) or (name_ == "parley" and sc.step == "ask" and sc.st > 1.2)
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
		if is_instance_valid(sc) and sc.t >= next:
			next = sc.t + every
			await h.shot("%s_%05.1f" % [name_, sc.t])
	if held:
		h.up("ui_select")
	if right:
		h.up("ui_right")
	out["shown"] = jn.shown.map(func(l): return l[2]) if is_instance_valid(jn) else []
	return out
