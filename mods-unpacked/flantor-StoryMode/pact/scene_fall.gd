extends "res://mods-unpacked/flantor-StoryMode/pact/pact_scene.gd"

# The next digger comes down (#478): the game's own fall, as every run begins
# (stages/landing/LandingStage.tscn: the world's sky, the clouds streaking by,
# the burning dome), cut short. The view's height steps in as vanilla's zoom
# does. The crash is in the level itself: pact/landing.gd.

const SHOTS: Array = [[0.0, 432.0], [1.7, 324.0], [2.8, 270.0], [3.6, 432.0]]   # [from, view height]
const DROP_S := 3.7                  # out of the picture, on its way down

var mid: Node2D
var sky: Sprite2D
var streaks: Sprite2D
var pod
var roar: AudioStreamPlayer
var _shot: int = -1
var _off: Vector2
var _goal: Vector2
var _n: float = 0.0


func start() -> void:
	j.veil.color = Color.BLACK
	j.fade(0.0, 0.25)
	j.music.play("", 0.0, 0.0, 1.5)
	mid = Node2D.new()
	add_child(mid)
	sky = _pic("bg")
	pod = load("res://stages/landing/FlyingDome.tscn").instantiate()
	mid.add_child(pod)
	streaks = _pic("clouds")
	streaks.region_enabled = true
	streaks.region_rect = Rect2(0, 0, 960, 1250)
	roar = AudioStreamPlayer.new()
	roar.stream = load("res://content/sounds/landing/flying_in.wav")
	roar.bus = "Sounds"
	roar.volume_db = -5.0
	add_child(roar)
	roar.play()
	_cut_to(0)


# The run's own world, where it has one.
func _pic(n: String) -> Sprite2D:
	var p: String = "res://content/worlds/%s/%s.png" % [str(Level.loadout.worldId), n]
	var s := Sprite2D.new()
	s.texture = load(p if ResourceLoader.exists(p) else "res://stages/landing/%s.png" % n)
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	mid.add_child(s)
	Style.init(s)
	return s


func _cut_to(i: int) -> void:
	_shot = i
	j.set_view(SHOTS[i][1])
	V = j.view()
	mark("shot%d" % i)


func tick(delta: float) -> void:
	_advance(delta, "")
	if _shot + 1 < SHOTS.size() and t >= SHOTS[_shot + 1][0]:
		_cut_to(_shot + 1)
	_n -= delta
	if _n <= 0.0:
		_n = 0.08
		_goal = Vector2(randf_range(-14, 14), randf_range(-14, 14))
		streaks.region_rect.position.x = randi() % 1000
		streaks.scale.x = randi() % 3 + 1
	_off = _off.lerp(_goal, 1.0 - exp(-delta * 6.5))
	streaks.region_rect.position.y = fposmod(streaks.region_rect.position.y + 3000.0 * delta, 1250.0)
	sky.position.y = lerpf(60.0, -170.0, t / Pact.FALL_S)
	mid.position = (V / 2.0 + _off).round()
	var d: float = maxf(0.0, t - DROP_S)
	pod.position = Vector2(0, 40.0 + d * d * 900.0)
	if t > Pact.FALL_S - 0.28:
		j.fade(1.0, 0.22, Color.BLACK)
	if t >= Pact.FALL_S:
		over = true
