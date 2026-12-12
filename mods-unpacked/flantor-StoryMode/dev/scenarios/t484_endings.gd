extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 484: Endings Achieved on the loadout. Forgets every ending reached,
# plays Fill Quota's ending from its coda (the quickest ending to reach), checks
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
	Level.mode.get_node("StoryQuota").begin("", "coda")
	var r: Dictionary = await Play.play(h, {"until": "coda", "every": 4.0})
	h.check("the coda played out", r.get("done", false), r.get("last", ""))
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
	await hover(h, box, seen)
	# Another mode hides it again.
	stage.gameModeSelected("relichunt")
	await h.wait(1.0)
	h.check("hidden in Relic Hunt", not box.visible, null)
	stage.gameModeSelected("storymode")
	await h.wait(1.0)
	h.check("back in Story Mode", box.visible, null)


# The keeper stands on each icon in turn (held there): a reached one shows its
# word under it, a dark one shows nothing.
const WORDS := {"doom": "Flee", "saved": "Defeat", "pact": "Communicate", "quota": "Fulfill Quota"}


static func hover(h, box: Control, seen: Dictionary) -> void:
	var k = h.keeper()
	var cols: Array = box.get_node("Icons").get_children()
	var any_lit := false
	for col in cols:
		var ix: Transform2D = col.icon.get_global_transform()
		var at: Vector2 = ix.origin + col.icon.size * ix.get_scale() * 0.5
		var t := 0.0
		while t < 1.2:
			k.teleport(at)
			if "velocity" in k:
				k.velocity = Vector2.ZERO
			await h.frames(1)
			t += k.get_process_delta_time()
		var walked: bool = is_instance_valid(k.focussedUsable)
		if not walked:
			# The keeper only looks for a usable in its physics step while it
			# moves (disabled/paused skip it); held still by teleports, ask it.
			k.updateUsables()
			await h.wait(0.6)
		h.note("focus on " + col.id, {"walked": walked, "disabled": k.disabled, "paused": GameWorld.paused, "focussed": str(k.focussedUsable.get_parent().name) if is_instance_valid(k.focussedUsable) else "", "usables": k.usables.map(func(u): return str(u.get_parent().name)), "area": col._usable.global_position, "shape": col._shape.size, "keeper": k.global_position})
		var words: Array = []
		for c in cols:
			if c.caption.modulate.a > 0.5:
				words.append(str(TranslationServer.translate(c.caption.text)))
		var lit: bool = seen.has(col.id)
		var want: Array = [WORDS[col.id]] if lit else []
		h.check("on %s: %s" % [col.id, want], words == want, {"shown": words, "reached": lit})
		if lit and not any_lit:
			any_lit = true
			await h.shot("hover_" + col.id)
			# By real input too: from just left of the icon, walk right onto it.
			k.updateUsables()
			k.teleport(at - Vector2(col.icon.size.x * ix.get_scale().x, 0))
			await h.wait(0.8)
			k.updateUsables()
			var gone: bool = col.caption.modulate.a < 0.05
			h.down("ui_right")
			var reached_it: bool = await h.until(func(): return is_instance_valid(k.focussedUsable) and k.focussedUsable.get_parent() == col, 3.0)
			h.up("ui_right")
			# The keeper coasts on over the icon; the word comes up while it is there.
			var peak := 0.0
			var shot_taken := false
			var tw := 0.0
			while tw < 1.0:
				await h.frames(1)
				tw += k.get_process_delta_time()
				peak = maxf(peak, col.caption.modulate.a)
				if peak > 0.9 and not shot_taken:
					shot_taken = true
					await h.shot("walked_" + col.id)
			h.check("walked onto %s by the arrow key: its word shows" % col.id, gone and reached_it and peak > 0.9, {"hidden before": gone, "focused": reached_it, "peak alpha": peak})
	# Off the row: every word gone.
	k.teleport(box.get_global_transform().origin + Vector2(0, -200))
	await h.wait(1.0)
	var left: Array = cols.filter(func(c): return c.caption.modulate.a > 0.05)
	h.check("off the row, no word shown", left.is_empty(), left.size())


# True when every visible pixel of the texture is black.
static func _is_silhouette(tex: Texture2D) -> bool:
	var img: Image = tex.get_image()
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0 and (c.r > 0.01 or c.g > 0.01 or c.b > 0.01):
				return false
	return true
