extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 399: the chase tentacles leave when the final dome battle starts.
# They used to stop where they were at the hand-off (chase "running" off) and
# stay drawn in the cave under the dome for the whole finale. Starts at the
# chase with the tentacle maze up (the dev command), lets the tips catch up
# right under the dome, puts the keeper home, and checks the tips pull back
# down the trail and are gone (hidden, stopped) within a couple of seconds,
# with shots of the cave under the dome before, during and after.
#
# Default: the hand-off is the director's own (_chase_done) with the keeper
# still in the shaft, so the tips are on screen and pull back. `-Extra
# "--home"`: the keeper flies into the dome as in play; the dome's view no
# longer shows the tips, so they are simply gone.

const Director = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_director.gd")
static var _Director = Director  # calls go through this: lazy_preload makes const-preload calls slow
const Dev = preload("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd")
static var _Dev = Dev  # calls go through this: lazy_preload makes const-preload calls slow
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const TIMEOUT := 300


func boot() -> Dictionary:
	return {"seed": 12345}


func _visible_chases(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is CanvasItem and c.get_script() != null and str(c.get_script().resource_path).ends_with("boss/chase.gd") and c.is_visible_in_tree():
			out.append(c.get_path())
		_visible_chases(c, out)


func _cave_shot(h, label: String, cell: Vector2i) -> void:
	# The keeper looks into the shaft where the tips were, then goes home.
	await h.teleport_tile(cell)
	h.snap_camera()
	await h.wait(0.6)
	await h.shot(label)
	await h.teleport_tile(Vector2i(0, -3))
	await h.wait(1.0)


func run(h) -> void:
	h.disable_waves()
	var boss = _Director.instance()
	var k = h.keeper()
	boss._dev_boss("chase")
	var started: bool = await h.until(func(): return _Director.current() == "chase" and boss.chase != null, 10.0)
	if not h.check("the chase starts (maze up)", started, _Director.current()):
		return
	var chase = boss.chase
	boss.health.set_safe(k, 99999.0)
	var path: Array = boss.dev_path
	await h.until(func(): return _Dev.blocked(path).is_empty(), 10.0)
	# Up the shaft in steps, the tips behind, then wait a few rows under the
	# dome for them to catch up.
	await h.until(func(): return chase.wait <= 0.0 and float(chase.heads[0]) > 30.0, 10.0)
	var i: int = 0
	while i < path.size() - 4:
		await h.teleport_tile(path[i])
		await h.wait(0.25)
		i += 6
	await h.teleport_tile(path[path.size() - 3])
	h.speed(3.0)
	var close: bool = await h.until(func(): return chase.gap < 75.0, 90.0)
	h.speed(1.0)
	h.note("before home", {"gap": snappedf(chase.gap, 1.0), "heads": chase.heads, "keeper": h.keeper_tile()})
	h.check("the tips are right behind the keeper under the dome", close, chase.gap)
	await h.shot("chase_under_dome")
	var hits0: int = chase.hits

	# ---- the hand-off
	if _Story.has_user_arg("home"):
		# The real way: the keeper flies into the dome. The dome's view snaps
		# there and the tips, a few tiles down the shaft, are off it: gone at once.
		await h.teleport_tile(Vector2i(0, -3))
		var finale: bool = await h.until(func(): return _Director.current() == "finale", 10.0)
		if not h.check("home: the final dome battle starts", finale, _Director.current()):
			return
		h.check("at the hand-off the tentacles stop hunting and leave", not chase.running and (chase.leaving >= 0.0 or chase.gone), [chase.running, chase.leaving, chase.gone])
		await h.burst("handoff", 4, 10)
	else:
		# The hand-off with the tips on screen (as a view that still shows the
		# shaft would see them): the director's own hand-off, the keeper still
		# in the shaft.
		boss._chase_done()
		h.check("the final dome battle starts", _Director.current() == "finale", _Director.current())
		h.check("at the hand-off the tentacles stop hunting and pull back (on view, so not gone at once)", not chase.running and chase.leaving >= 0.0 and not chase.gone, [chase.running, chase.leaving, chase.gone])
		await h.burst("retreat", 8, 8)
	var gone: bool = await h.until(func(): return chase.gone, 4.0)
	h.check("the tentacles are gone within the retreat (%.1f s)" % chase.LEAVE_S, gone and not chase.visible and not chase.is_physics_processing(), [chase.gone, chase.visible, chase.leaving])
	await h.wait(3.0)
	var seen: Array = []
	_visible_chases(Level.map, seen)
	h.check("no chase tentacle drawn anywhere in the finale", seen.is_empty(), seen)
	h.check("they hurt nobody after the hand-off", chase.hits == hits0, [hits0, chase.hits])
	await _cave_shot(h, "finale_cave_under_dome", path[path.size() - 3])
	await h.shot("finale_dome")
