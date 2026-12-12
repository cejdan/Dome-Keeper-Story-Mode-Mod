extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 484, after t484_endings: a fresh launch straight into the loadout.
# The quota ending reached last run is still lit, the other three dark.

const Seen = preload("res://mods-unpacked/flantor-StoryMode/endings/endings_seen.gd")
const Endings = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t484_endings.gd")


func boot() -> Dictionary:
	return {"loadout": true}


func run(h) -> void:
	await h.wait(3.0)
	h.check("quota still reached after the relaunch", Seen.has("quota"), Seen.all())
	await Endings.show_block(h)
