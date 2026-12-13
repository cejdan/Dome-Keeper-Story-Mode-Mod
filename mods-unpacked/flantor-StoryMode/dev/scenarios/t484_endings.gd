extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 484: Endings Achieved on the loadout. Forgets every ending reached,
# plays Fill Quota's ending from its last scene (the quickest ending to reach), checks
# the end screen recorded "quota" in the profile's endings file, presses the end
# screen's Another Run, and shoots Story Mode's loadout block: the quota icon
# lit, the other three dark. t484_relaunch checks it after a relaunch.
# `-Extra "--keep"` keeps the endings already reached.

const TIMEOUT := 400
const Play = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t482_play.gd")
const Seen = preload("res://mods-unpacked/flantor-StoryMode/endings/endings_seen.gd")

var Story


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	Story = load("res://mods-unpacked/flantor-StoryMode/story.gd")
	if not Story.has_user_arg("keep"):
		Seen.dev_clear()
	h.check("no ending reached at the start", Story.has_user_arg("keep") or Seen.all().is_empty(), Seen.all())
	var E = load("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
	var B = load("res://mods-unpacked/flantor-StoryMode/data/boss_text.gd")
	h.check("the failures never count", Seen.id_for_title(E.TOO_LATE_TITLE) == "" and Seen.id_for_title(B.FALLEN_TITLE) == "" and not Seen.record("too_late"), null)
	h.check("the four wins do", [E.DOOM_TITLE, E.SAVED_TITLE].map(Seen.id_for_title) == ["doom", "saved"], null)
	await h.until(func(): return not StageManager.isSwitchingStage(), 20.0)
	await h.wait(1.0)
	h.disable_waves()
	# From the journey's last scene: "coda" in v1 (#482), "fall" in v2 (#486).
	var last_scene: String = load("res://mods-unpacked/flantor-StoryMode/quota/quota_journey.gd").QSCENES[-1]
	Level.mode.get_node("StoryQuota").begin("", last_scene)
	var r: Dictionary = await Play.play(h, {"every": 4.0})
	h.check("the last scene played out", r.get("done", false), [last_scene, r.get("last", "")])
	# Recorded as the run is won, not 6.5 s later at the end screen.
	await h.until(func(): return GameWorld.won, 120.0)
	await h.frames(1)
	h.check("quota recorded as the run is won", Seen.has("quota") and Level.stage.endingPanel == null, Seen.all())
	await h.until(func(): return Level.stage.endingPanel != null, 60.0)
	await h.wait(1.0)
	h.check("quota recorded at the end screen", Seen.has("quota"), Seen.all())
	h.check("only quota recorded", Seen.all().keys() == ["quota"] or Story.has_user_arg("keep"), Seen.all())
	h.note("endings file", FileAccess.get_file_as_string(Seen.FILE))
	h.note("endings file path", ProjectSettings.globalize_path(Seen.FILE))
	await h.wait(4.0)
	await h.shot("end_screen")
	var panel = Level.stage.endingPanel
	# A first win offers "Unlock a new element" in Another Run's place (vanilla); the
	# loadout is the same either way.
	h.note("end screen buttons", {"another_run": panel.anotherRunButton.visible, "unlock": panel.unlockElementButton.visible})
	panel._on_AnotherRunButton_pressed()
	await h.until(func(): return Level.stage != null and Level.stage.get("initialized") == true and not StageManager.isSwitchingStage(), 30.0)
	await h.wait(2.0)
	await show_block(h)


# Picks Story Mode in the loadout, checks the icons and shoots the block.
static func show_block(h) -> void:
	var stage = Level.stage
	GameWorld.figuredOutMovementInLoadout = true
	h.note("mode on arrival", Level.loadout.modeId)
	if Level.loadout.modeId != "storymode":
		stage.gameModeSelected("storymode")
	stage.updateBlockVisibility(true)
	await h.wait(1.5)
	var block: Control = stage.find_child("BlockRelicHuntLoadout", true, false)
	var box: Control = block.find_child("StoryEndings", true, false) if block != null else null
	if not h.check("the endings row is there", box != null and box.visible, null):
		return
	var head: Label = box.get_node("Headline")
	h.check("headline reads Endings Achieved", TranslationServer.translate(head.text) == "Endings Achieved", TranslationServer.translate(head.text))
	var seen: Dictionary = Seen.all()
	var states: Dictionary = {}
	var ok := true
	for col in box.get_node("Icons").get_children():
		var lit: bool = col.get_meta("reached", false)
		states[col.id] = lit
		# the colour icon when reached, else its black silhouette
		var tex_ok: bool = col.icon.texture != null and _is_silhouette(col.icon.texture) != lit
		ok = ok and tex_ok and lit == seen.has(col.id)
	h.check("four icons, lit exactly for the endings reached", ok and states.size() == 4, states)
	var xf: Transform2D = block.get_global_transform()
	h.keeper().teleport(xf.origin + block.size * xf.get_scale() * Vector2(0.5, 0.7))
	await h.wait(2.0)
	await h.shot("story_block")
	var bx: Transform2D = box.get_global_transform()
	h.note("endings row rect", {"pos": bx.origin, "size": box.size * bx.get_scale()})
	h.keeper().teleport(bx.origin + box.size * bx.get_scale() * 0.5 + Vector2(0, 40))
	await h.wait(2.0)
	await h.shot("endings_row")
	captions(h, box, seen)
	# Another mode hides it again.
	stage.gameModeSelected("relichunt")
	await h.wait(1.0)
	h.check("hidden in Relic Hunt", not box.visible, null)
	stage.gameModeSelected("storymode")
	await h.wait(1.0)
	h.check("back in Story Mode", box.visible, null)


# Each reached icon shows its word under it for good; a dark one shows none.
const WORDS := {"doom": "Flee", "saved": "Defeat", "pact": "Communicate", "quota": "Fulfill Quota"}


static func captions(h, box: Control, seen: Dictionary) -> void:
	var shown: Dictionary = {}
	var ok := true
	for col in box.get_node("Icons").get_children():
		var word: String = str(TranslationServer.translate(col.caption.text))
		var on: bool = col.caption.modulate.a > 0.99 and col.caption.visible
		shown[col.id] = word if on else ""
		ok = ok and on == seen.has(col.id) and word == WORDS[col.id]
	h.check("a word under each reached icon only", ok, shown)


# True when every visible pixel of the texture is black.
static func _is_silhouette(tex: Texture2D) -> bool:
	var img: Image = tex.get_image()
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0 and (c.r > 0.01 or c.g > 0.01 or c.b > 0.01):
				return false
	return true
