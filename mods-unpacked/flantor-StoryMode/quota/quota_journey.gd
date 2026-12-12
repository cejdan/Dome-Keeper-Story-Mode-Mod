extends "res://mods-unpacked/flantor-StoryMode/pact/journey.gd"

# Fill Quota's ending (#482) on the pact's journey (#478): the same small
# viewport drawn up in whole pixels, words at full size, keys, fades and
# leader/follower, with its own scenes:
#
#   ascent  up the beam into the hauler's hold; the scanner prices the keeper
#   hold    the walk through the hold: the furnace, the pods, the wall
#   board   the boardroom: the core, the promotion, the next quota
#   coda    the next keeper goes down, or the company closes
#
# The collection at the dome (quota/collect.gd) plays before these, in the
# level (play_world).

const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")

const QSCENES := ["ascent", "hold", "reclaim", "board", "coda"]
const QSTAGES := ["collect", "ascent", "hold", "reclaim", "board", "coda"]

var quota: int = 75000                # the quota just filled
var next_quota: int = 150000          # the one the company assigns at the dome
var quota_set: int = -1               # the one the keeper sets in the boardroom (-1 not yet)
var idle_set: bool = false            # nobody set it: the last quota stood


func _ready() -> void:
	super()
	name = "StoryQuotaJourney"
	arrow_hints = [Quota.WALK_HINT, Quota.DIAL_HINT]


func play(from: String = "ascent") -> void:
	var i0: int = maxi(0, QSCENES.find(from))
	for i in range(i0, QSCENES.size()):
		await _play_scene(QSCENES[i])
		if not is_inside_tree() or done:
			return
	done = true
	finished.emit()


func _play_scene(n: String) -> void:
	scene_name = n
	_skip = false
	_held = 0.0
	clear_lines()
	hint = ""
	set_view(360.0)
	hud.title = ""
	hud.title_t = 0.0
	scene = load(Story.MOD_DIR + "quota/scene_%s.gd" % n).new()
	scene.j = self
	scene.V = view()
	vp.add_child(scene)
	scene.start()
	lead("scene", [n])
	ModLoaderLog.info("Quota: %s" % n, Story.LOG)
	scene_started.emit(n)
	while not scene.over and not _skip and not done and not _past(n):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if done:
		return
	if not scene.over:
		if scene.has_method("skipped"):
			scene.skipped()
		clear_lines()
		fade(1.0, 0.5)
		await wait(0.55)
	if n == QSCENES[-1]:
		# Nothing follows the coda to wait for: a follower is done when its
		# own coda is (the host waits for it). Its last picture stays
		# behind the end screen.
		if scene.over:
			return
	else:
		await _leader_goes(n)
	if not is_inside_tree():
		return
	var old = scene
	scene = null
	old.queue_free()


func follow(what: String, data: Array) -> void:
	match what:
		"scene":
			led_at = maxi(led_at, QSTAGES.find(data[0]))
		"quota":
			quota_set = int(data[0])
			idle_set = bool(data[1]) if data.size() > 1 else false
			if scene != null and scene.has_method("follow"):
				scene.follow(what, data)
		_:
			super(what, data)


func _past(n: String) -> bool:
	return not leader and led_at > QSTAGES.find(n)


# The team's words with two or more, and the numbers filled in.
func say(lines: Array, at: Callable, extra: float = 0.0) -> void:
	for l: Array in lines:
		var text: String = Quota.TEAM_LINES.get(l[1], l[1]) if cast.size() > 1 else l[1]
		_lines.append([l[0], fill(text), at, extra])


func fill(text: String) -> String:
	# not set yet (a dev start at the coda): the one the company assigned
	return Quota.fill(text, quota, next_quota, quota_set if quota_set >= 0 else next_quota, cast.size())
