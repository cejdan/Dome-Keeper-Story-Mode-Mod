extends "res://mods-unpacked/flantor-StoryMode/pact/journey.gd"

# Fill Quota's ending (#482, v2 #486) on the pact's journey (#478): the same
# small viewport drawn up in whole pixels, words at full size, keys, fades and
# leader/follower, with its own scenes:
#
#   ascent   up the beam, each keeper holding one of the last minerals,
#            into the hauler's bay
#   dock     the hauler goes home to Deployment Satellite HS-01
#   station  receiving, the cloning hall, the bridge and its logs, the
#            force field and the cleanup robot
#   launch   the pact's orbit shot (#478): the relay drops the next pod
#   fall     the game's own fall (pact/scene_fall.gd)
#
# The collection at the dome (quota/collect.gd) plays before these and the
# landing (pact/landing.gd) after, both in the level (play_world).

const Quota = preload("res://mods-unpacked/flantor-StoryMode/data/quota.gd")

const QSCENES := ["ascent", "dock", "station", "launch", "fall"]
const QSTAGES := ["collect", "ascent", "dock", "station", "launch", "fall", "landing"]


func _ready() -> void:
	super()
	name = "StoryQuotaJourney"
	arrow_hints = [Quota.WALK_HINT]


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
	scene = load(Story.MOD_DIR + ("pact/scene_fall.gd" if n == "fall" else "quota/scene_%s.gd" % n)).new()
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
	await _leader_goes(n)
	if not is_inside_tree():
		return
	var old = scene
	scene = null
	old.queue_free()


# The collection cut short (skipped, or the leader moved on): it tidies up
# the way a scene does (the pact's play_world doesn't ask).
func play_world(p, n: String = "parley") -> void:
	await super(p, n)
	if is_inside_tree() and is_instance_valid(p) and not p.over and p.has_method("skipped"):
		p.skipped()


func follow(what: String, data: Array) -> void:
	match what:
		"scene":
			led_at = maxi(led_at, QSTAGES.find(data[0]))
		_:
			super(what, data)


func _past(n: String) -> bool:
	return not leader and led_at > QSTAGES.find(n)


# The keeper kind the station deploys next: a copy of player one's own
# (Quota.NEXT_IS_PLAYER), or the last tank's.
func next_kind() -> String:
	if Quota.NEXT_IS_PLAYER and not cast.is_empty():
		return str(cast[0]["kind"])
	return str(Quota.TANKS[-1][0])


# The team's words with two or more, and the keepers' numbers filled in.
func say(lines: Array, at: Callable, extra: float = 0.0) -> void:
	for l: Array in lines:
		var text: String = Quota.TEAM_LINES.get(l[1], l[1]) if cast.size() > 1 else l[1]
		_lines.append([l[0], Quota.fill(text, maxi(1, cast.size())), at, extra])
