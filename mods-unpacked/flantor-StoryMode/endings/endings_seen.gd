extends RefCounted

# The Story Mode endings this profile has reached (#484), shown on the loadout
# as "Endings Achieved". Kept in a file of the mod's own in the user folder,
# beside vanilla's meta save (savegame4_*.json) and not in it: vanilla writes
# that file whole from a fixed list of GameWorld fields (SaveGame
# persistMetaState), so a key of ours would be lost on its next save. Not in
# the run save either: an ending outlives the run. Dev runs write to the dev
# profile (override.cfg: %APPDATA%\StoryModeDev).
#
# Every win of Story Mode (the flee, the saved ending, the pact, the quota, v1
# and v2 alike) ends in gamemode/Storymode.gd _end_won(), on every instance
# (online the host calls it on each peer), so that is where an ending is
# recorded, at its start: each player keeps their own. The failures end in
# _end_fallen / too_late and never come through it.

const FILE := "user://storymode_endings.json"

# In the loadout's order. Icons: art/endings/<id>.png (art/tools/make_ending_icons.py).
# Only the four wins count (the user, 2026-12-12): the escape after releasing
# the horror, the horror defeated, Fill Quota, Build Communicator. The Planet
# Is Lost and Too Late are failures and are never recorded.
const IDS: Array[String] = ["doom", "saved", "quota", "pact"]


# The ending an end screen's title is, or "" (a failure, or not Story Mode's).
static func id_for_title(title: String) -> String:
	var Endings = load("res://mods-unpacked/flantor-StoryMode/data/endings.gd")
	var Pact = load("res://mods-unpacked/flantor-StoryMode/data/pact.gd")
	var Quota = load("res://mods-unpacked/flantor-StoryMode/data/quota.gd")
	var by_title: Dictionary = {
		Endings.DOOM_TITLE: "doom",
		Endings.SAVED_TITLE: "saved",
		Pact.TITLE: "pact",
		Quota.TITLE: "quota",
	}
	return str(by_title.get(title, ""))


# The endings reached, id -> unix time first reached.
static func all() -> Dictionary:
	if not FileAccess.file_exists(FILE):
		return {}
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null:
		return {}
	var got = JSON.parse_string(f.get_as_text())
	f.close()
	if not got is Dictionary:
		return {}
	var seen: Dictionary = got.get("endings", {}) if got.get("endings") is Dictionary else {}
	return seen


static func has(id: String) -> bool:
	return all().has(id)


# Records an ending reached. Returns true when it is new to this profile.
static func record(id: String) -> bool:
	if not IDS.has(id):
		return false
	var seen: Dictionary = all()
	if seen.has(id):
		return false
	seen[id] = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f == null:
		ModLoaderLog.error("Could not save the endings reached: %s" % error_string(FileAccess.get_open_error()), "flantor-StoryMode")
		return false
	f.store_string(JSON.stringify({"version": 1, "endings": seen}, "\t"))
	f.close()
	ModLoaderLog.info("Ending reached for the first time: %s" % id, "flantor-StoryMode")
	return true


# Dev and playtests only: forget every ending.
static func dev_clear() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
