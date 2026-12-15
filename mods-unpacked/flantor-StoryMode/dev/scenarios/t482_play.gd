extends RefCounted

# Plays Fill Quota's ending (#482, v2 #486) by real input, for the t482_* and
# t486_* scenarios: the use key grabs a mineral going up, right walks the station, the
# use key at the console replays the logs and, once they have all come, closes
# them; shoots every `every` seconds of a scene (every 0.2 s between `fine`'s
# seconds). `watch` is the same for a player who doesn't lead: no keys but
# `nag`'s. `nag` (other players' keys) is called every few seconds either way.
#
# args: until ("landing"), every (s), fine ([a, b]), idle (leave the console
# alone: the logs open and close by themselves), lead (true), nag.
# Returns what was seen: scenes, keepers in each, marks, lines.

const QuotaDirector = preload("res://mods-unpacked/flantor-StoryMode/quota/quota_director.gd")


static func watch(h, every: float, nag: Callable = Callable()) -> Dictionary:
	return await play(h, {"every": every, "lead": false, "nag": nag})


static func play(h, args: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"scenes": [], "pups": {}, "marks": {}, "shown": [], "hints": [], "music": [], "vmusic": [], "steps": [], "flips": 0, "dry": 0.0, "popped": 0}
	var until: String = args.get("until", "landing")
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
	while is_instance_valid(jn) and stages.find(jn.scene_name) <= stop_at and q.state == "playing":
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
		# the stream never runs dry before "Wait!", and the last minerals come up
		# out of the floor, never appearing in the air (#486)
		if last == "collect" and sc.get("step") in ["beam", "collected"] and sc.get("sent") > 0:
			if sc.gems.gs.is_empty():
				out["dry"] += 0.033
				if out.get("dry_at", []).size() < 6:
					out["dry_at"] = out.get("dry_at", []) + [[sc.step, snappedf(sc.t, 0.1), sc.sent, sc.to_send]]
			for r_: Dictionary in sc.rides:
				var g_: Dictionary = r_["g"]
				if not g_.has("_seen") and float(g_["a"]) > 0.02:
					g_["_seen"] = true
					if float(g_["a"]) > 0.6:
						out["popped"] += 1
		# the walk to the glass at the start: each keeper turns once at most (#486)
		if last == "collect" and team is Array and sc.t < 3.0:
			for i in team.size():
				var an: String = str(team[i]["p"].spr.animation)
				var was: String = str(out.get("anim%d" % i, an))
				if an != was and ((an.contains("left") and was.contains("right")) or (an.contains("right") and was.contains("left"))):
					out["flips"] += 1
				out["anim%d" % i] = an
		if jn.hint != "" and jn.hud.hint_a > 0.0 and jn.hint not in out["hints"]:
			out["hints"].append(jn.hint)
		if lead:
			var want: bool = sc.has_method("walking") and sc.walking() and not sc.get("at_console")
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
		out["done"] = jn.done or stages.find(jn.scene_name) > stop_at
		out["last"] = jn.scene_name
	out["steps"] = q.steps
	out["music"] = q.music.log_ if q.music != null else []
	out["vmusic"] = q.music.vlog if q.music != null else []
	return out


# What the scene wants the keys for now.
static func _act(h, jn, sc, args: Dictionary) -> void:
	match jn.scene_name:
		"collect":
			if sc.st > 2.0:
				await h.press("ui_select")
		"station":
			if args.get("idle", false):
				return
			# at the console a moment, then the logs; all of them read, then close
			if sc.step == "walk" and sc.at_console and sc.still > 1.0:
				await h.press("ui_select")
			elif sc.step == "logs" and sc.term != null and sc.term.finished() and sc.term.idle > 2.5:
				await h.press("ui_select")
		_:
			await h.press("ui_select")
