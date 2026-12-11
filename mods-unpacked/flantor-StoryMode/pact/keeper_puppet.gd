extends Node2D

# A keeper in the pact's scenes (#478): a player's own keeper's sprite (skin
# and all), never drilling again. The node sits at its feet. The flying
# keepers (Engineer, Assessor, Beastmaster) hover a little over the ground,
# the Infiltrator stands and runs on it.

const PALETTE_MAT := "res://systems/style/materials/sprite_palette.tres"
const KINDS: Array = ["keeper1", "keeper2", "keeper3", "keeper4"]

static var _feet: Dictionary = {}        # sprite frames' path -> the feet under the sprite's middle, px

var kind: String = "keeper1"
var spr: AnimatedSprite2D
var flies: bool = true
var hover: float = 1.0                   # 0: sitting or standing still
var clock: float = 0.0
var vel: Vector2 = Vector2.ZERO
var tall: float = 18.0                   # its top over the node, px
var _anims: Dictionary = {}


# What a puppet needs of a live keeper, read while the keeper is there.
static func spec_of(keeper) -> Dictionary:
	var src = keeper.get("keeper_sprite")
	if src is AnimatedSprite2D and src.sprite_frames != null:
		return {"kind": str(keeper.techId), "frames": src.sprite_frames, "mat": src.material, "pid": str(keeper.playerId)}
	return spec_named(str(keeper.techId))


static func spec_named(id: String, color: int = 0) -> Dictionary:
	var p: String = "res://content/keeper/%s/spriteframes-skin0-color%d.tres" % [id, color]
	if not ResourceLoader.exists(p):
		p = "res://content/keeper/keeper1/spriteframes-skin0-color0.tres"
	return {"kind": id, "frames": load(p), "mat": null, "pid": ""}


static func of(spec: Dictionary):
	var p = load("res://mods-unpacked/flantor-StoryMode/pact/keeper_puppet.gd").new()
	p._build(spec)
	return p


func _build(spec: Dictionary) -> void:
	kind = spec["kind"]
	clock = randf() * 5.0
	spr = AnimatedSprite2D.new()
	spr.sprite_frames = spec["frames"]
	spr.material = spec["mat"] if spec["mat"] != null else load(PALETTE_MAT)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(spr)
	flies = not spr.sprite_frames.has_animation("run_left")
	for want: Array in [["idle", ["default", "idle", "down"]], ["left", ["left", "run_left", "default"]], ["right", ["right", "run_right", "default"]], ["up", ["up", "default", "idle"]]]:
		for a: String in want[1]:
			if spr.sprite_frames.has_animation(a):
				_anims[want[0]] = a
				break
	if _anims.is_empty():
		_anims["idle"] = spr.sprite_frames.get_animation_names()[0]
	_play("idle")
	spr.frame = randi() % maxi(1, spr.sprite_frames.get_frame_count(spr.animation))
	var r: Rect2 = _drawn()
	tall = r.size.y + (3.0 if flies else 0.0)
	_pose()


# The drawn part of its first idle frame, from the sprite's middle.
func _drawn() -> Rect2:
	var key: String = spr.sprite_frames.resource_path
	if not _feet.has(key):
		var tex: Texture2D = spr.sprite_frames.get_frame_texture(_anims["idle"], 0)
		var img: Image = tex.get_image() if tex != null else null
		if img != null and img.is_compressed():
			img.decompress()
		var r := Rect2(-6, -8, 12, 16)
		if img != null and img.get_used_rect().size.y > 0:
			r = Rect2(img.get_used_rect())
			r.position -= Vector2(img.get_size()) / 2.0
		_feet[key] = r
	return _feet[key]


# Its suit's own light, for dark places: a soft round glow behind it.
func shine(glow: ColorRect) -> void:
	glow.position = Vector2(-glow.size.x / 2.0, -tall / 2.0 - glow.size.y / 2.0).round()
	add_child(glow)
	move_child(glow, 0)


func _play(what: String) -> void:
	var a: String = _anims.get(what, _anims.get("idle", ""))
	if a != "" and (spr.animation != a or not spr.is_playing()):
		spr.play(a)


func tick(delta: float) -> void:
	clock += delta
	if absf(vel.x) > 6.0:
		_play("right" if vel.x > 0.0 else "left")
	elif vel.y < -12.0 and flies:
		_play("up")
	else:
		_play("idle")
	_pose()


func _pose() -> void:
	var up: float = (3.0 + round(sin(clock * 2.6) * 1.6)) * hover if flies else 0.0
	spr.position = Vector2(0, -round(_drawn().end.y) - up)
	spr.rotation = clampf(vel.x * 0.0016, -0.16, 0.16) if flies else 0.0
