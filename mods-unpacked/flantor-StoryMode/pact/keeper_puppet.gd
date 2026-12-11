extends Node2D

# The keeper in the pact's scenes (#478): the player's own keeper's sprite
# (skin and all), hovering, never drilling again. `older`: a shawl, flowers
# and a staff instead of the drill (years later).

const PALETTE_MAT := "res://systems/style/materials/sprite_palette.tres"

var spr: AnimatedSprite2D
var front: Node2D
var drill: bool = true
var older: bool = false
var hover: float = 1.0
var clock: float = 0.0
var vel: Vector2 = Vector2.ZERO
var _look: float = 1.0
var _anims: Dictionary = {}


static func of(keeper):
	var p = load("res://mods-unpacked/flantor-StoryMode/pact/keeper_puppet.gd").new()
	p._build(keeper)
	return p


func _build(keeper) -> void:
	spr = AnimatedSprite2D.new()
	var src = null
	if keeper != null and is_instance_valid(keeper):
		src = keeper.get_node_or_null("Visuals/Sprite2D")
		if src == null:
			src = keeper.get_node_or_null("Sprite2D")
	if src is AnimatedSprite2D and src.sprite_frames != null:
		spr.sprite_frames = src.sprite_frames
		spr.material = src.material
	if spr.sprite_frames == null:
		spr.sprite_frames = load("res://content/keeper/keeper1/spriteframes-skin0-color0.tres")
	if spr.material == null:
		spr.material = load(PALETTE_MAT)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(spr)
	front = _Front.new()
	front.p = self
	add_child(front)
	for want: Array in [["idle", ["default", "idle", "down"]], ["left", ["left", "move_left", "walk_left", "default"]], ["right", ["right", "move_right", "walk_right", "default"]], ["up", ["up", "default"]]]:
		for a: String in want[1]:
			if spr.sprite_frames.has_animation(a):
				_anims[want[0]] = a
				break
	if _anims.is_empty():
		_anims["idle"] = spr.sprite_frames.get_animation_names()[0]
	_play("idle")


func _play(what: String) -> void:
	var a: String = _anims.get(what, _anims.get("idle", ""))
	if a != "" and (spr.animation != a or not spr.is_playing()):
		spr.play(a)


func look(dir: float) -> void:
	if dir != 0.0:
		_look = signf(dir)


func tick(delta: float) -> void:
	clock += delta
	if absf(vel.x) > 6.0:
		look(vel.x)
		_play("right" if vel.x > 0.0 else "left")
	elif vel.y < -12.0:
		_play("up")
	else:
		_play("idle")
	spr.position = Vector2(0, -13 + round(sin(clock * 2.6) * 1.6 * hover))
	spr.rotation = clampf(vel.x * 0.0016, -0.16, 0.16)
	queue_redraw()
	front.queue_redraw()


func _draw() -> void:
	var c: Vector2 = spr.position
	if hover > 0.0:
		# the pack's two small flames
		for s in [-1, 1]:
			var f: float = 2.0 + 1.5 * absf(sin(clock * 17.0 + s)) + minf(3.0, vel.length() * 0.02)
			draw_rect(Rect2(Vector2(c.x + s * 4 - 1, c.y + 8).round(), Vector2(2, round(f))), Color(0.55, 0.85, 1.0, 0.85))
			draw_rect(Rect2(Vector2(c.x + s * 4 - 2, c.y + 8).round(), Vector2(4, 1)), Color(0.35, 0.6, 1.0, 0.35))
	if older:
		_draw_old(c)


# Years later: a shawl the creatures wove, a garland, a staff with a lantern
# (this draws behind the sprite; the shawl's front is _Front's).
func _draw_old(c: Vector2) -> void:
	for j in 12:
		var w: float = 6.0 + j * 0.55
		var o: float = sin(clock * 1.4 + j * 0.35) * j * 0.14
		var x: float = c.x - _look * (2.0 + j * 0.28) + o
		var col := Color("8a3f57") if j < 10 else Color("f0b070")
		if j in [3, 6]:
			col = Color("c9727a")
		draw_rect(Rect2(Vector2(x - w / 2.0, c.y - 3 + j).round(), Vector2(round(w), 1)), col)
	var sx: float = round(c.x + _look * 9.0)
	draw_rect(Rect2(sx, c.y - 12, 1, 25), Color("6b3a35"))
	draw_rect(Rect2(sx if _look > 0.0 else sx - 4, c.y - 12, 5, 1), Color("6b3a35"))
	var l := Vector2(sx + _look * 4.0 + (0.0 if _look > 0.0 else 0.0), c.y - 10 + round(sin(clock * 2.0) * 0.5))
	for r: Array in [[6, 0.10], [4, 0.16], [2, 0.3]]:
		draw_rect(Rect2(l - Vector2(r[0], r[0] - 1), Vector2(r[0] * 2 + 1, r[0] * 2 - 1)), Color(1.0, 0.75, 0.4, r[1]))
	draw_rect(Rect2(l - Vector2(1, 1), Vector2(3, 4)), Color("ffce80"))
	draw_rect(Rect2(l, Vector2(1, 2)), Color("fff4d8"))


class _Front extends Node2D:
	var p

	func _draw() -> void:
		if not p.older:
			return
		var c: Vector2 = p.spr.position
		# flowers round the helmet
		for i in 5:
			var a: float = -2.5 + i * 0.47
			var at: Vector2 = (c + Vector2(cos(a) * 5.0, -3.0 + sin(a) * 5.0)).round()
			draw_rect(Rect2(at, Vector2(1, 1)), [Color("f7dce2"), Color("ffcf87"), Color("f0a0b8")][i % 3])
		draw_rect(Rect2(Vector2(c.x - 3, c.y + 1).round(), Vector2(6, 1)), Color("c9727a"))
