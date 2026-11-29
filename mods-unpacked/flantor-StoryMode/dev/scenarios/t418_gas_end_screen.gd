extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #418: the suit's hazards stop once the run is over. Gas in the dome (6
# pockets, the bar filling at ~4.4/s), the keeper inside; the saved ending
# starts (Level.mode.horror_defeated()): from then on the toxin and heat bars
# hold where they are, through the cards and on the end screen, and nobody is
# gassed (no gas death, no money lost). Before #418 the bar kept filling and
# gassed the keeper behind the end screen.

const GasData = preload("res://mods-unpacked/flantor-StoryMode/data/gas.gd")
const TIMEOUT := 180


func boot() -> Dictionary:
	return {"seed": 12345, "beats": true}


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	h.disable_waves()
	await h.until(func(): return Level.map.get_node_or_null("StoryGasField") != null, 10.0)
	var field = Level.map.get_node("StoryGasField")
	var lava = Level.map.get_node("StoryLavaField")
	var k = h.keeper()
	await h.wait(1.0)
	field.dome.amount = 6.0 * GasData.DOME_POCKET_MASS
	field.set_toxin_of(k, 20.0)
	await h.wait(2.0)
	var t_play: float = field.toxin_of(k)
	h.check("in play, the dome's gas fills the bar", k.isInsideDome and t_play > 25.0, t_play)
	await h.shot("gas_in_dome")
	lava.set_heat_of(k, 50.0)
	Level.mode.horror_defeated()
	await h.until(func(): return Level.mode.is_ending(), 5.0)
	await h.frames(2)
	var t0: float = field.toxin_of(k)
	var heat0: float = lava.heat_of(k)
	var money0: int = h.inv("money")
	var gassed0: int = field.gassed
	await h.wait(3.0)
	h.check("the ending plays: the toxin bar holds", absf(field.toxin_of(k) - t0) < 0.01, [t0, field.toxin_of(k)])
	h.check("and the heat bar holds (no cooling, no recall)", absf(lava.heat_of(k) - heat0) < 0.01, [heat0, lava.heat_of(k)])
	await h.until(func(): return Level.stage.endingPanel != null, 90.0)
	h.check("the end screen is up", Level.stage.endingPanel != null and GameWorld.won)
	await h.wait(1.0)
	var t_end: float = field.toxin_of(k)
	await h.shot("end_screen")
	await h.wait(5.0)
	await h.shot("end_screen_5s")
	h.check("on the end screen the toxin bar stays flat over 5 s", absf(field.toxin_of(k) - t_end) < 0.01 and absf(t_end - t0) < 0.01, [t0, t_end, field.toxin_of(k)])
	h.check("nobody gassed, no money lost", field.gassed == gassed0 and h.inv("money") == money0, [gassed0, field.gassed, money0, h.inv("money")])
	h.check("the heat bar is where the ending found it", absf(lava.heat_of(k) - heat0) < 0.01, [heat0, lava.heat_of(k)])
