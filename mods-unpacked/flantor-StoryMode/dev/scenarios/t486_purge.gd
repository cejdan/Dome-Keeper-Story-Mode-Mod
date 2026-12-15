extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 486 (notes 2, 3): the cleanup robot and the reset, alone. Starts the quota ending at
# the station, stands the team at the console, opens and closes the logs,
# then shoots the robot's sequence on its own clock (the music's): every
# `--every=<s>` (0.5) of it, every 0.1 s between `--fine=<a>-<b>` seconds.
# `--quotacast=keeper1,keeper3,...` for more keepers in the cage. Checks the
# beats came in order, every keeper was unmade, the room was put back as it
# was (no ash, no smoke, the field and the robot gone, the flap shut), and
# the last lines came.

const TIMEOUT := 300
const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")

var Story


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	Story = load("res://mods-unpacked/flantor-StoryMode/story.gd")
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.wait(1.0)
	h.disable_waves()
	var q = Level.mode.get_node("StoryQuota")
	q.begin("", "station")
	await h.until(func(): return q.journey != null and is_instance_valid(q.journey) and q.journey.scene_name == "station" and q.journey.scene != null and q.journey.scene.step == "walk", 40.0)
	var jn = q.journey
	var sc = jn.scene
	sc.kx = sc.STAND_X
	for i in sc.tx.size():
		sc.tx[i] = sc.STAND_X - i * sc.apart
	await h.wait(1.0)
	sc._open_logs()
	await h.wait(0.5)
	sc._close_logs()
	h.check("the purge starts", sc.step == "purge", sc.step)
	var every: float = float(Story.user_arg("every", "0.5"))
	var fine: PackedStringArray = Story.user_arg("fine", "0-0").split("-")
	var next: float = 0.0
	# haze: the smoke and dust (long lived); the tanks' build sparks (0.5 s at
	# most) go on all the time
	var room: Dictionary = {}
	while is_instance_valid(sc) and sc.step == "purge":
		if sc.reset_t >= 0.0 and room.is_empty():
			room = {"ash": sc.scorch_a.filter(func(a): return a > 0.0).size(), "haze": sc.air.ps.filter(func(q): return float(q[3]) > 0.6).size(), "remains": sc.dead.filter(func(d): return d["g"].visible).size(),
				"robot": sc.robot.body, "lid": sc.robot.lid, "emit": sc.emit, "flap": sc.flap, "red": sc.red, "scorched": sc.scorch.size()}
		await h.frames(1)
		if sc.purge_t >= next:
			var f: bool = sc.purge_t >= float(fine[0]) and sc.purge_t < float(fine[1])
			next = sc.purge_t + (0.1 if f else every)
			await h.shot("purge_%05.2f" % sc.purge_t)
	var got: Array = sc.marks.map(func(m): return m[0])
	got = got.slice(maxi(0, got.find("purge")))
	h.note("marks", sc.marks)
	h.note("shown", jn.shown)
	var order: Array = ["purge", "field", "land", "eye", "walk", "aim", "fire", "leave", "clean", "reset", "black"]
	var at: Array = order.map(func(m): return got.find(m))
	h.check("the beats in order", not at.has(-1) and _sorted(at), at)
	h.check("the room put back as it was", room.get("ash", 1) == 0 and room.get("haze", 1) == 0 and room.get("remains", 1) == 0 and not room.get("robot", true) and room.get("lid", 1.0) <= 0.0 and room.get("emit", 1.0) <= 0.0 and room.get("flap", 1.0) <= 0.0 and room.get("scorched", 0) > 0, room)
	var zaps: int = got.filter(func(m): return str(m).begins_with("zap")).size()
	h.check("every keeper unmade", zaps == sc.team.size(), [zaps, sc.team.size()])
	h.check("the music's cue played", q.music.log_.has("purge"), q.music.log_)
	h.check("the keeper's words came", jn.shown.filter(func(l): return l[1] == "you").size() >= 3, jn.shown)
	var w: WeakRef = weakref(sc)
	sc = null
	await h.until(func(): return w.get_ref() == null or w.get_ref().over or jn.scene_name != "station", 30.0)
	h.check("the last lines, then on", w.get_ref() == null or w.get_ref().over or jn.scene_name != "station", jn.scene_name)


func _sorted(a: Array) -> bool:
	for i in range(1, a.size()):
		if a[i] < a[i - 1]:
			return false
	return true
