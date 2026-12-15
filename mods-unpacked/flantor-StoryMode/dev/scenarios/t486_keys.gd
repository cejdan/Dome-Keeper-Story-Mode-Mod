extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# #486: Up and Down never skip an ending's scene (they filled the skip ring);
# another key held still does. The pact's input (pact/pact_input.gd), which
# Fill Quota uses too, on the pact's first walking scene.

const TIMEOUT := 300


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.wait(1.0)
	h.disable_waves()
	var Story = load("res://mods-unpacked/flantor-StoryMode/story.gd")
	var music = load(Story.MOD_DIR + "pact/pact_music.gd").new()
	Level.stage.add_child(music)
	var jn = load(Story.MOD_DIR + "pact/journey.gd").new()
	jn.music = music
	jn.cast = Level.mode.get_node("StoryPact").cast_now()
	Level.stage.add_child(jn)
	var inp = load(Story.MOD_DIR + "pact/pact_input.gd").new()
	inp.deviceId = Story.local_keeper().deviceId
	inp.globalInput = true
	inp.integrate(Level.stage)
	inp.tapped.connect(jn.tapped)
	jn.input = inp
	Audio.stopMusic(0.0, 0.2)
	jn.play("flight")
	await h.until(func(): return jn.scene != null and jn.scene_name == "flight", 20.0)
	await h.wait(1.0)
	var sc = jn.scene
	var first: Dictionary = {"w": weakref(sc)}
	for k: String in ["ui_up", "ui_down"]:
		await h.hold(k, 2.5)
		await h.wait(0.3)
		h.check("holding %s does not skip the scene" % k, not _skipped(jn, first), [jn.scene_name, inp.held])
	await h.shot("after_up_down")
	await h.hold("ui_select", 2.5)
	await h.wait(0.3)
	h.check("holding another key still skips it", _skipped(jn, first), jn.scene_name)


# Skipped: the first scene marked so, gone or another on.
func _skipped(jn, first: Dictionary) -> bool:
	var sc = first["w"].get_ref()
	return sc == null or jn.scene != sc or sc.marks.any(func(m): return m[0] == "skipped")
