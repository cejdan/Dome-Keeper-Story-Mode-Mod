extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 463: how fast a keeper really gets along by real input, with the
# boss gear: a walk (or flight) along a corridor and the climb up a shaft
# (the Infiltrator by wall jumps up one wall, no hook), against the chase's
# reference speed for it (#463: Engineer 132 walk / 129 climb against
# currentSpeed 140; Infiltrator 87 walk). -Extra "--keeper=keeper1|keeper3".

const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
static var _Story = Story  # calls go through this: lazy_preload makes const-preload calls slow
const Dev = preload("res://mods-unpacked/flantor-StoryMode/dev/boss_dev.gd")
const TIMEOUT := 150


func boot() -> Dictionary:
	return {"seed": 12345, "keeper": _Story.user_arg("keeper", "keeper1")}


func run(h) -> void:
	h.disable_waves()
	var k = h.keeper()
	Dev.give_gear()
	await h.wait(0.5)
	var kt: Vector2i = h.keeper_tile()
	var top: int = kt.y + 8
	# A corridor 2 high, 34 long; a shaft 3 wide, 30 deep up from it.
	await h.dig_room(Vector2i(kt.x - 20, top + 30), Vector2i(kt.x + 14, top + 31))
	await h.dig_room(Vector2i(kt.x - 2, top), Vector2i(kt.x, top + 31))
	var heat_cool := func():
		if Data.has(k.playerId + ".suit.heat"):
			Data.apply(k.playerId + ".suit.heat", 0.0)

	# The walk.
	await h.teleport_tile(Vector2i(kt.x - 19, top + 31))
	await h.wait(0.5)
	h.down("ui_right")
	await h.wait(1.0)
	var a: Vector2 = k.global_position
	var t0: float = h.now()
	await h.wait(2.0)
	var walk: float = absf(k.global_position.x - a.x) / (h.now() - t0)
	h.up("ui_right")
	await h.shot("walk")

	# The climb.
	await h.teleport_tile(Vector2i(kt.x - 1, top + 31))
	await h.wait(0.6)
	var y0: float = k.global_position.y
	var ceiling_y: float = Level.map.getTilePos(Vector2i(kt.x - 1, top + 3)).y
	t0 = h.now()
	var jumps: int = 0
	if k.techId == "keeper3":
		while h.now() - t0 < 8.0 and k.global_position.y > ceiling_y:
			heat_cool.call()
			h.down("ui_left")
			if k.is_on_floor():
				h.down("keeper3_jump")
				await h.frames(8)
				h.up("keeper3_jump")
			var sliding: bool = false
			for f in 30:
				await h.frames(1)
				if k.wallSlideActive:
					sliding = true
					break
			if not sliding:
				continue
			h.down("keeper3_jump")
			h.up("ui_left")
			h.down("ui_right")
			await h.frames(6)
			h.up("ui_right")
			h.down("ui_left")
			await h.frames(10)
			h.up("keeper3_jump")
			jumps += 1
		h.up("ui_left")
	else:
		h.down("ui_up")
		while h.now() - t0 < 8.0 and k.global_position.y > ceiling_y:
			heat_cool.call()
			await h.frames(1)
		h.up("ui_up")
	var climb: float = (y0 - k.global_position.y) / (h.now() - t0)
	await h.shot("climb")
	var ref = k.currentSpeed() if k.has_method("currentSpeed") else null
	h.note("pace", {"keeper": k.techId, "walk px/s": snappedf(walk, 1.0), "climb px/s": snappedf(climb, 1.0), "rose px": snappedf(y0 - k.global_position.y, 1.0),
		"seconds": snappedf(h.now() - t0, 0.1), "wall jumps": jumps, "currentSpeed()": ref})
	# The Infiltrator's climb here doesn't work yet (its start tile lands it in
	# another cave); the walk is the number #463 used.
	h.check("the keeper walked", walk > 10.0, walk)
