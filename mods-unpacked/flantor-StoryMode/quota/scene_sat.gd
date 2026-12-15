extends "res://mods-unpacked/flantor-StoryMode/quota/quota_scene.gd"

# Deployment Satellite HS-01 from outside (#486), for the dock (quota/
# scene_dock.gd; the launch is the pact's orbit shot, quota/scene_launch.gd).
# The stars, the planet below
# with its lamps out (only the pact's ending, #478, lights them), the
# satellite (art/quota/st_sat.png) and the hauler (st_haul.png).

const Assets = preload("res://mods-unpacked/flantor-StoryMode/util/assets.gd")
static var _Assets = Assets  # calls go through this: lazy_preload makes const-preload calls slow
const PACT_ART := "res://mods-unpacked/flantor-StoryMode/art/pact/"
const GLOBE := 680.0
const PORT := Vector2(92, 84)          # the hauler's dock on the drum's left, in st_sat
const HAUL_NOSE := Vector2(46, 8)      # the hauler's nose, in st_haul

var sky: Stars
var globe: ColorRect
var gm: ShaderMaterial
var sat
var haul
var trail: Motes                     # the hauler's exhaust
var blink: float = 0.0


func set_up() -> void:
	var bg := ColorRect.new()
	bg.color = Color("04040c")
	bg.size = V
	add_child(bg)
	sky = Stars.new()
	sky.size = V
	sky.seed_ = 23112
	add_child(sky)
	globe = ColorRect.new()
	globe.size = Vector2(GLOBE, GLOBE)
	gm = ShaderMaterial.new()
	gm.shader = load(SH + "globe.gdshader")
	gm.set_shader_parameter("land", _Assets.tex(PACT_ART + "globe.png"))
	gm.set_shader_parameter("lamps", _Assets.tex(PACT_ART + "globe_l.png"))
	gm.set_shader_parameter("size", GLOBE)
	gm.set_shader_parameter("wave", 0.0)
	gm.set_shader_parameter("gold", 0.0)
	globe.material = gm
	add_child(globe)
	trail = motes(null, 400)
	haul = layer("st_haul")
	haul.lights("wave", 2.0)
	sat = layer("st_sat")
	sat.lights("wave", 2.0)
	sat.lights("blink", 1.0)
	place(0.0)


func place(delta: float) -> void:
	globe.position = Vector2(round(V.x * 0.58 - GLOBE * 0.5), round(V.y * 0.68 - GLOBE * 0.04))
	gm.set_shader_parameter("turn", 0.30 + clock * 0.002)
	gm.set_shader_parameter("clock", clock)
	sat.position = Vector2(round(V.x * 0.40 - 120.0 + sin(clock * 0.15) * 3.0), round(V.y * 0.08 + sin(clock * 0.4) * 2.0))
	# the red lamp under the tube, slow
	blink += delta
	var on: bool = fposmod(blink, 1.6) < 0.2
	sat.lights("gain", 1.3 if on else 0.55)
	trail.tick(delta)


func port() -> Vector2:
	return sat.position + PORT


# Docked: the hauler's nose in the port.
func haul_docked() -> Vector2:
	return port() - HAUL_NOSE + Vector2(1, 0)

