extends RefCounted

# Plays Fill Quota's ending (#482) by real input, for the t482_* scenarios:
# the use key grabs the crate, right walks the hold and the boardroom, the
# dial by left and right and the use key; shoots every `every` seconds of a
# scene (every 0.2 s between `fine`'s seconds). `watch` is the same for a
# player who doesn't lead: no keys but `nag`'s. `nag` (other players' keys)
# is called every few seconds either way.
#
# args: until ("coda"), every (s), fine ([a, b]), set (the dial's goal; -1:
# three times the quota), idle (leave the dial alone), lead (true), nag.
# Returns what was seen: scenes, keepers in each, marks, lines, the quota set.

const QuotaDirector = preload("res://mods-unpacked/flantor-StoryMode/quota/quota_director.gd")


static func watch(h, every: float, nag: Callable = Callable()) -> Dictionary:
	return await play(h, {"every": every, "lead": false, "nag": nag})


static func play(h, args: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"scenes": [], "pups": {}, "marks": {}, "shown": [], "set": -1, "idle": false, "hints": [], "music": [], "steps": []}
	var until: String = args.get("until", "coda")
	var every: float = args.get("every", 4.0)
	var fine: Array = args.get("fine", [0.0, 0.0])
	var lead: bool = args.get("lead", true)
	var nag: Callable = args.get("nag", Callable())
	var ok: bool = await h.until(func(): return QuotaDirector.find() != null and QuotaDirector.find().journey != null and is_instance_valid(QuotaDirector.find().journey), 30.0)
	if not ok:
		return out
	var q = QuotaDirector.find()
	var jn = q.journey
	var stages: Array = jn.QSTAGES
	var stop_at: int = stages.find(until)
	var next: float = 0.4
	var right: bool = false
	var last: String = ""
	var nag_at: float = 4.0
	var begun: int = Time.get_ticks_msec()
	while is_instance_valid(jn) and not jn.done and stages.find(jn.scene_name) <= stop_at and q.state == "playing":
		await h.frames(2)
		var sc = jn.scene
		if sc == null or not is_instance_valid(sc):
			continue
		if jn.scene_name != last:
			last = jn.scene_name
			out["scenes"].append(last)
			out["marks"][last] = sc.marks
			next = 0.4
		var team = sc.get("pups") if last == "collect" else sc.get("team")
		if team is Array:
			out["pups"][last] = maxi(int(out["pups"].get(last, 0)), team.size())
		if jn.hint != "" and jn.hud.hint_a > 0.0 and jn.hint not in out["hints"]:
			out["hints"].append(jn.hint)
		if lead:
			var want: bool = sc.has_method("walking") and sc.walking()
			if want != right:
				right = want
				if right:
					h.down("ui_right")
				else:
					h.up("ui_right")
			if sc.has_method("wants_tap") and sc.wants_tap():
				await _act(h, jn, sc, args)
		if nag.is_valid() and sc.t > nag_at:
			nag_at = sc.t + 5.0
			await nag.call()
			if not is_instance_valid(sc) or not is_instance_valid(jn):
				continue
		if every > 0.0 and sc.t >= next:
			next = sc.t + (0.2 if sc.t >= float(fine[0]) and sc.t < float(fine[1]) else every)
			await h.shot("%s_%05.1f" % [jn.scene_name, sc.t])
		if (Time.get_ticks_msec() - begun) > 840000:
			break
	if right:
		h.up("ui_right")
	if is_instance_valid(jn):
		if jn.scene != null and is_instance_valid(jn.scene):
			out["marks"][jn.scene_name] = jn.scene.marks
		out["shown"] = jn.shown
		out["set"] = jn.quota_set
		out["idle"] = jn.idle_set
		out["done"] = jn.done or stages.find(jn.scene_name) > stop_at
		out["last"] = jn.scene_name
	out["steps"] = q.steps
	out["music"] = q.music.log_ if q.music != null else []
	return out


# What the scene wants the keys for now.
static func _act(h, jn, sc, args: Dictionary) -> void:
	match jn.scene_name:
		"collect":
			if sc.st > 2.0:
				await h.press("ui_select")
		"board":
			if sc.has_method("dial_goal"):
				if args.get("idle", false):
					return
				var goal: int = int(args.get("set", -1))
				if goal < 0:
					goal = jn.quota * 3
				var d: int = sc.dial_goal(goal)
				if d != 0:
					await h.hold("ui_right" if d > 0 else "ui_left", 0.25)
				else:
					await h.press("ui_select")
			else:
				await h.press("ui_select")
		_:
			await h.press("ui_select")
