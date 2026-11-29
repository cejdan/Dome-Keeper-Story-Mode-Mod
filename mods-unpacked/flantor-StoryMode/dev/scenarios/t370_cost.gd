extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t347_meter.gd"

# #370: the frame cost of the tentacle maze, with the #347 frame meter (vsync
# off; frame / process / physics / render per step). Huge map, seed 12345, the
# maze stood up at once (maze.dev_up(): built, the ocean drained):
#   - at the surface (the maze far away: no rig poses);
#   - in the maze's middle, the keeper among the tentacles (the rigs near it
#     and on screen pose), then the same spot with the maze switched off and
#     hidden (the reference), twice each;
#   - zoomed out over the whole maze (every rig on screen poses: the worst case).
# Also: how many rigs pose at each spot, their pose time, the maze node's own.
# Checks: far away no rig poses; in the maze they add under 1 ms a frame over
# the switched-off reference.

const Maze = preload("res://mods-unpacked/flantor-StoryMode/endgame/maze.gd")
static var _Maze = Maze  # calls go through this: lazy_preload makes const-preload calls slow
const TIMEOUT := 300
const MAX_ADDED_MS := 1.0

var maze
var _pose_prev: int = 0
var _pose: Dictionary = {}
var _active: Dictionary = {}


func boot() -> Dictionary:
	return {"seed": 12345, "free": true}


func _pose_us() -> int:
	var t: int = 0
	if maze != null and is_instance_valid(maze):
		for r in maze.rigs:
			t += r.pose_us
	return t


func _on_pose_frame() -> void:
	var now: int = _pose_us()
	if step != "" and not GameWorld.paused:
		if not _pose.has(step):
			_pose[step] = []
			_active[step] = maze.active_count()
		_pose[step].append((now - _pose_prev) / 1000.0)
	_pose_prev = now


func run(h) -> void:
	h.disable_waves()
	await h.wait(1.0)
	maze = _Maze.find()
	if not h.check("the maze node is there", maze != null):
		return
	load("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd").give_gear()
	maze.dev_up()
	if not h.check("the maze stands", _Maze.is_up() and maze.rigs.size() > 4, maze.rigs.size()):
		return
	var bodies: int = maze.rigs.reduce(func(a, r): return a + r.count + 1, 0)
	h.note("maze", {"rigs": maze.rigs.size(), "bodies": bodies})
	meter_start(h)
	h.get_tree().process_frame.connect(_on_pose_frame)
	await h.wait(1.0)
	var poses0: int = maze.rigs.reduce(func(a, r): return a + r.poses, 0)
	await measure(h, "surface (maze far)", 4.0)
	h.check("far from the ocean no maze rig poses", maze.rigs.reduce(func(a, r): return a + r.poses, 0) == poses0, maze.active_count())
	# In the maze's middle, on its route.
	var route: Array = maze.layout["route"]
	var mid: Vector2i = route[route.size() / 2]
	var f: Rect2i = maze.layout["region"]
	var cells: Array = []
	for y in range(f.position.y, f.end.y):
		for x in range(f.position.x, f.end.x):
			cells.append(Vector2i(x, y))
	await h.reveal(cells)
	var k = h.keeper()
	k.teleport(Level.map.getTilePos(Vector2(mid)))
	maze._refresh_near()
	h.snap_camera(k)
	await h.wait(1.5)
	await h.shot("in_the_maze")
	for i in 2:
		maze.process_mode = Node.PROCESS_MODE_DISABLED
		maze.visible = false
		await h.wait(1.0)
		await measure(h, "maze off %d" % (i + 1), 4.0)
		maze.process_mode = Node.PROCESS_MODE_INHERIT
		maze.visible = true
		await h.wait(1.0)
		await measure(h, "in the maze %d" % (i + 1), 4.0)
	# The whole maze on screen.
	var cam = Level.viewports.getPlayerCam(k.playerId)
	var hold := _Hold.new()
	hold.cam = cam
	hold.at = Level.map.getTilePos(Vector2(float(f.position.x + f.end.x) * 0.5, float(f.position.y + f.end.y) * 0.5))
	h.add_child(hold)
	await h.wait(1.0)
	maze._refresh_near()
	await measure(h, "whole maze on screen", 4.0)
	await h.shot("whole_maze")
	hold.queue_free()
	meter_stop()
	h.get_tree().process_frame.disconnect(_on_pose_frame)
	var rep: Dictionary = report(h)
	var pose: Dictionary = {}
	for st in _pose:
		pose[st] = stats(_pose[st])
	h.note("pose ms per frame (every maze rig)", pose)
	h.note("rigs posing per step", _active)
	var on: float = (avg(rep, "in the maze 1") + avg(rep, "in the maze 2")) * 0.5
	var off: float = (avg(rep, "maze off 1") + avg(rep, "maze off 2")) * 0.5
	var phys_on: float = (avg(rep, "in the maze 1", "physics ms") + avg(rep, "in the maze 2", "physics ms")) * 0.5
	var phys_off: float = (avg(rep, "maze off 1", "physics ms") + avg(rep, "maze off 2", "physics ms")) * 0.5
	h.note("in the maze: frame %.3f ms vs %.3f off (+%.3f); physics step %.3f vs %.3f (+%.3f); whole maze on screen: frame %.3f, physics %.3f" % [on, off, on - off, phys_on, phys_off, phys_on - phys_off, avg(rep, "whole maze on screen"), avg(rep, "whole maze on screen", "physics ms")])
	h.check("in the maze it adds under %.1f ms a frame (average)" % MAX_ADDED_MS, on > 0.0 and off > 0.0 and on - off < MAX_ADDED_MS, [on, off])


class _Hold extends Node:
	var cam
	var at: Vector2

	func _ready() -> void:
		process_priority = 200

	func _process(_d: float) -> void:
		if is_instance_valid(cam):
			cam.global_position = at
			cam.zoom = Vector2(0.55, 0.55)
