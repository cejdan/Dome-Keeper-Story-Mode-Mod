extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 478: the pact's journey on its own, scene by scene, to look at:
# `-Extra "--from=flight|city|song|orbit|home|fall --until=<scene> --every=<s>"`,
# `--fine=<a>-<b>` for a shot every 0.2 s between those seconds of a scene.
# (`--pactcast=keeper1,keeper3,...`: with these keepers, up to eight).
# Walks and sings by real input where a scene wants it. No checks but that
# the scenes end and nothing errors; t478_pact plays the whole ending.

const TIMEOUT := 900


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.wait(1.0)
	h.disable_waves()
	var Story = load("res://mods-unpacked/flantor-StoryMode/story.gd")
	var from: String = Story.user_arg("from", "flight")
	var until: String = Story.user_arg("until", from)
	var every: float = float(Story.user_arg("every", "3.0"))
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
	jn.play(from)
	var stop_at: int = jn.SCENES.find(until)
	var next: float = 0.4
	var right: bool = false
	var last_scene: String = ""
	var begun: int = Time.get_ticks_msec()
	var city = null
	var city_marks: Array = []
	var keeper_rang: bool = false
	while not jn.done and jn.SCENES.find(jn.scene_name) <= stop_at:
		await h.frames(2)
		if jn.scene == null:
			continue
		if jn.scene_name != last_scene:
			last_scene = jn.scene_name
			next = 0.4
		var want: bool = jn.scene_name == "city" and jn.scene.walking()
		if want != right:
			right = want
			if right:
				h.down("ui_right")
			else:
				h.up("ui_right")
		if jn.scene_name == "city":
			city = jn.scene
			city_marks = city.marks.duplicate()
			# the bells ring as the stag's antlers pass them (#486), not the keeper
			for i in city.bells.size():
				var bx: float = city.bells[i]["x"]
				if absf(city.kx - bx) < 4.0 and absf(city.stag.position.x + city.ANTLER_X * city.stag.scale.x - bx) > 20.0 and absf(city.bells[i]["vel"]) > 4.0 and city.clock - city.bells[i]["last"] < 0.05:
					keeper_rang = true
		if jn.scene_name == "city" and jn.scene.wants_tap() and int(Time.get_ticks_msec() / 300) % 2 == 0:
			await h.press("ui_select")
		if jn.scene != null and jn.scene.t >= next:
			var fine: PackedStringArray = Story.user_arg("fine", "0-0").split("-")
			next = jn.scene.t + (0.2 if jn.scene.t >= float(fine[0]) and jn.scene.t < float(fine[1]) else every)
			await h.shot("%s_%05.1f" % [jn.scene_name, jn.scene.t])
		if (Time.get_ticks_msec() - begun) > 600000:
			break
	h.note("shown", jn.shown)
	if city != null:
		var rung: Array = city_marks.filter(func(m): return str(m[0]).begins_with("bell")).map(func(m): return m[0])
		h.check("the stag's antlers ring the seven bells, low to high", rung.slice(0, 7) == ["bell0", "bell1", "bell2", "bell3", "bell4", "bell5", "bell6"] and not keeper_rang, [rung, keeper_rang])
	h.check("the journey got there", jn.done or jn.SCENES.find(jn.scene_name) > stop_at, jn.scene_name)
