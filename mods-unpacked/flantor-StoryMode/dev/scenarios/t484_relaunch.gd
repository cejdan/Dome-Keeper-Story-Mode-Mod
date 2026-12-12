extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 484, after t484_endings: a fresh launch straight into the loadout.
# The quota ending reached last run is still lit, the other three dark.
# `-Extra "--all"` marks every ending reached first (dev profile), for a look at
# the full row; `--none` forgets them all, for the row all dark.

const Seen = preload("res://mods-unpacked/flantor-StoryMode/endings/endings_seen.gd")
const Story = preload("res://mods-unpacked/flantor-StoryMode/story.gd")
const Endings = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t484_endings.gd")


func boot() -> Dictionary:
	return {"loadout": true}


func run(h) -> void:
	await h.wait(3.0)
	if Story.has_user_arg("all"):
		for id: String in Seen.IDS:
			Seen.record(id)
	if Story.has_user_arg("none"):
		Seen.dev_clear()
	else:
		h.check("quota still reached after the relaunch", Seen.has("quota"), Seen.all())
	await Endings.show_block(h)
